#!/usr/bin/env bash
# 验证 ONNX Runtime 在 Apple 平台上的可用性：
#   1) 下载 macOS / iOS 的 xcframework（来源：csukuangfj/onnxruntime-libs，官方 ORT 的 Apple 预编译产物镜像）
#   2) macOS slice：编译 -> 加载模型 -> 跑一次真实推理 -> 校验数值
#   3) iOS slice：编译链接成 arm64 iOS 可执行文件（不签名、不上真机）
set -euo pipefail

ORT_VERSION="${ORT_VERSION:-1.32.0}"
BASE="https://github.com/csukuangfj/onnxruntime-libs/releases/download/v${ORT_VERSION}"
WORK="${RUNNER_TEMP:-/tmp}/ort_poc"
rm -rf "$WORK"
mkdir -p "$WORK"

echo "===== [1/5] 下载 ONNX Runtime ${ORT_VERSION} 的 macOS / iOS xcframework ====="
curl -fL --retry 3 --retry-delay 2 -o "$WORK/macos.zip" \
  "${BASE}/onnxruntime-macos-shared-xcframework-${ORT_VERSION}.xcframework.zip"
curl -fL --retry 3 --retry-delay 2 -o "$WORK/ios.zip" \
  "${BASE}/onnxruntime-ios-shared-xcframework-${ORT_VERSION}.xcframework.zip"
echo "macOS 包: $(du -h "$WORK/macos.zip" | cut -f1)"
echo "iOS 包  : $(du -h "$WORK/ios.zip" | cut -f1)"
mkdir -p "$WORK/mac" "$WORK/ios"
unzip -q "$WORK/macos.zip" -d "$WORK/mac"
unzip -q "$WORK/ios.zip" -d "$WORK/ios"

MAC_FW="$(find "$WORK/mac" -type d -name 'onnxruntime.framework' | head -1)"
# 注意：必须取 arm64 真机切片，不能取到 ios-arm64_x86_64-simulator
IOS_FW="$(find "$WORK/ios" -type d -name 'onnxruntime.framework' -path '*/ios-arm64/*' | head -1)"
if [ -z "$IOS_FW" ]; then
  IOS_FW="$(find "$WORK/ios" -type d -name 'onnxruntime.framework' | grep -v simulator | head -1)"
fi
echo "macOS framework: ${MAC_FW:-未找到}"
echo "iOS framework  : ${IOS_FW:-未找到}"
echo "iOS 切片架构:"
lipo -info "$IOS_FW/onnxruntime" 2>/dev/null || file "$IOS_FW/onnxruntime"
if [ -z "$MAC_FW" ] || [ -z "$IOS_FW" ]; then
  echo "!! 没找到 framework，压缩包内部结构："
  find "$WORK/mac" "$WORK/ios" -maxdepth 4 | head -60
  exit 1
fi

INC="$MAC_FW/Headers"
if [ ! -f "$INC/onnxruntime_c_api.h" ]; then
  INC="$(dirname "$(find "$WORK" -name 'onnxruntime_c_api.h' | head -1)")"
fi
echo "头文件目录: $INC"
ls "$INC" | head -8
echo "macOS 二进制架构:"
lipo -info "$MAC_FW/onnxruntime" 2>/dev/null || file "$MAC_FW/onnxruntime"

echo "===== [2/5] 生成最小 ONNX 模型 ====="
python3 -m venv "$WORK/venv"
"$WORK/venv/bin/pip" install --quiet --upgrade pip
"$WORK/venv/bin/pip" install --quiet onnx
"$WORK/venv/bin/python" ios/tools/make_tiny_model.py "$WORK/tiny.onnx"

echo "===== [3/5] macOS 上编译冒烟程序 ====="
clang -O2 -I "$INC" -F "$(dirname "$MAC_FW")" -framework onnxruntime -lc++ \
  ios/tools/ort_smoke.c -o "$WORK/ort_smoke"
echo "编译完成"

echo "===== [4/5] macOS 上跑一次真实推理 ====="
DYLD_FRAMEWORK_PATH="$(dirname "$MAC_FW")" "$WORK/ort_smoke" "$WORK/tiny.onnx"
echo "macOS 推理结果: 通过"

echo "===== [5/5] iOS arm64 链接验证 ====="
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
echo "iOS SDK: $SDK"
clang -target arm64-apple-ios15.0 -isysroot "$SDK" \
  -I "$INC" -F "$(dirname "$IOS_FW")" -framework onnxruntime -lc++ \
  ios/tools/ort_smoke.c -o "$WORK/ort_ios"
echo "--- 产物信息 ---"
file "$WORK/ort_ios"
lipo -info "$WORK/ort_ios"
echo "iOS 链接: 通过（arm64 iOS 可执行文件，未签名）"

echo "===== 全部验证通过 ====="