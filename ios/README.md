# iOS 预研工程

这个目录是 iOS 版的**技术验证工程**，目的不是做成品，而是先确认一件事：

> 现有的算法核心（C/C++）和逻辑（Swift）能不能在苹果工具链上编译、测试、交叉编译到 iOS。

当前不包含任何界面代码。

## 结构

```
ios/
├── Package.swift                    # Swift Package 定义
├── Sources/
│   ├── PlateCoreC/                  # C 核心（平台无关，可与 Android 共用同一份源码）
│   │   ├── include/plate_core.h
│   │   └── plate_core.c             # 车牌国标校验、多帧投票置信度、字符归一化
│   └── PlateCore/                   # Swift 门面，供界面层调用
│       └── PlateValidator.swift
└── Tests/PlateCoreTests/            # 单元测试
```

## 为什么这样分层

Android 端的难点不在界面，而在这几块：

1. 低延迟视频解码
2. 端侧 OCR 推理（ONNX Runtime）
3. 实时音频链路
4. 特殊回放（边下边播、未收尾文件）

这四块依赖的底层能力，两个平台都要重写（Android 用 MediaCodec，iOS 用 VideoToolbox）。
但**纯算法部分**（车牌规则校验、投票、前后处理、协议解析）是平台无关的，
用 C/C++ 写一份、两端各自调用，是最省事的做法。

这个工程就是在验证这套分层能不能跑通。

## 自动构建

`.github/workflows/ios-build.yml` 会在每次推送时，用 GitHub 提供的 macOS 机器执行：

1. 打印 Xcode / Swift / SDK 版本
2. `swift build` —— 编译 Swift + C 混合工程
3. `swift test` —— 跑单元测试
4. `xcodebuild -destination generic/platform=iOS` —— 交叉编译到 iOS（不签名）

构建结果在仓库的 **Actions** 标签页里查看。