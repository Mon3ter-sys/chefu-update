#!/usr/bin/env bash
# 验证 ONNX Runtime 在 Apple Silicon 上：
#   1) 能下载并解压官方 xcframework
#   2) macOS slice 能编译、加载模型、跑一次真实推理并校验结果
#   3) iOS (arm64) slice 能被链接进 iOS 目标文件
set -euo pipefail

ORT_VERSION="${ORT_VERSION:-1.30.0}"
WORK="${RUNNER_TEMP:-/tmp}/ort_poc"
rm -rf "$WORK"
mkdir -p "$WORK"

echo "===== [1/5] 下载 ONNX Runtime ${ORT_VERSION} ====="
URL="https://download.onnxruntime.ai/pod-archive-onnxruntime-c-${ORT_VERSION}.zip"
curl -fL --retry 3 --retry-delay 2 -o "$WORK/ort.zip" "$URL"
echo "包大小: $(du -h "$WORK/ort.zip" | cut -f1)"
unzip -q "$WORK/ort.zip" -d "$WORK/pkg"

XCF="$(find "$WORK/pkg" -maxdepth 3 -type d -name '*.xcframework' | head -1)"
if [ -z "$XCF" ]; then
  echo "!! 没找到 xcframework，压缩包内结构如下："
  find "$WORK/pkg" -maxdepth 3 | head -40
  exit 1
fi
echo "xcframework: $XCF"
echo "--- 内部切片 ---"
find "$XCF" -maxdepth 1 -mindepth 1 -type d | sed 's/^/    /'

echo "===== [2/5] 定位 macOS / iOS framework ====="
MAC_FW="$(find "$XCF" -type d -name 'onnxruntime.framework' | grep -i 'macos' | head -1 || true)"
IOS_FW="$(find "$XCF" -type d -name 'onnxruntime.framework' | grep -i 'ios-arm64' | grep -v -i simulator | head -1 || true)"
echo "macOS: ${MAC_FW:-未找到}"
echo "iOS  : ${IOS_FW:-未找到}"

INC="$(dirname "$(find "${MAC_FW:-$XCF}" "$XCF" -name 'onnxruntime_c_api.h' 2>/dev/null | head -1)")"
echo "头文件目录: $INC"
ls "$INC" | head -10

echo "===== [3/5] 生成最小 ONNX 模型 ====="
python3 -m venv "$WORK/venv"
"$WORK/venv/bin/pip" install --quiet --upgrade pip
"$WORK/venv/bin/pip" install --quiet onnx
"$WORK/venv/bin/python" ios/tools/make_tiny_model.py "$WORK/tiny.onnx"

echo "===== [4/5] macOS 上跑一次真实推理 ====="
clang -O2 -I "$INC" -F "$(dirname "$MAC_FW")" -framework onnxruntime -lc++ \
  ios/tools/ort_smoke.c -o "$WORK/ort_smoke"
install_name_tool -add_rpath "$(dirname "$MAC_FW")" "$WORK/ort_smoke" 2>/dev/null || true
echo "--- 冒烟程序输出 ---"
"$WORK/ort_smoke" "$WORK/tiny.onnx"
echo "macOS 推理: 通过"

echo "===== [5/5] iOS arm64 链接验证 ====="
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
echo "iOS SDK: $SDK"
clang -target arm64-apple-ios15.0 -isysroot "$SDK" \
  -I "$INC" -F "$(dirname "$IOS_FW")" -framework onnxruntime -lc++ \
  ios/tools/ort_smoke.c -o "$WORK/ort_ios"
echo "--- 产物信息 ---"
file "$WORK/ort_ios"
lipo -info "$WORK/ort_ios"
echo "iOS 链接: 通过（产物为 arm64 iOS 可执行文件，未签名）"

echo "===== 全部验证通过 ====="