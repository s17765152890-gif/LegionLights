# LegionLights · 刃机箱灯光

[![License: MITNC-1.0](https://img.shields.io/badge/License-MITNC--1.0-red.svg)](LICENSE)

在 macOS 上调节联想拯救者刃系列台式机的机箱灯光。应用用 SwiftUI 编写，通过 IOKit 直接访问 USB HID 灯控器，运行时无需 Windows、Legion Zone 或额外的内核扩展。

Native macOS lighting control for Lenovo Legion desktops with the **17EF:C955** USB controller. Tested on a Legion 7000K desktop running macOS 26.7.3. The interface is in Simplified Chinese.

![机箱灯光面板，展示进气风扇和前面板标志的明黄常亮主题](docs/panel.png)

## 兼容范围

实测机型为拯救者刃 7000K 2024 超能版（90XF），系统为 Intel macOS 26.7.3。不同机型的灯位接线可能有差异。

| 灯位或功能 | 验证情况 |
| --- | --- |
| 前置进气风扇 × 2 | 两个风扇作为一组，已实测黄色常亮 |
| 前面板 LEGION 标志 | 已实测黄色常亮，可单独编辑 |
| 顶部、后置、CPU 风扇 | 提供分区设置，实物灯位未验证 |
| 幻夜彩虹、静谧呼吸、彩虹波浪、旋转光谱、流星、彩虹流星 | 已通过指令生成测试，尚未逐项验证实物效果 |
| 显卡字标、屏光同步 | 暂不支持 |

软件只处理灯效，不调节风扇转速。可以先在终端检查设备。

```sh
hidutil list | grep -i 'c955'
```

目标设备为 `ITE Device(8297)`，供应商 ID 为 `0x17ef`，产品 ID 为 `0xc955`。应用还会检查用法页和特征报告描述符。没有匹配设备时仍可编译、运行测试和预览界面。

## 编译和安装

在安装了 Xcode 的 Mac 上运行以下命令。开发环境为 Xcode 26.6，使用系统自带框架。

```sh
git clone https://github.com/s17765152890-gif/LegionLights.git
cd LegionLights
bash build.sh
open "$HOME/Applications/刃 · 机箱灯光.app"
```

脚本运行离线测试，编译应用，用系统苹方字体生成图标，并在本机签名。默认安装到 `~/Applications`。更新前请退出旧版。脚本会将识别到的旧版移到同目录的带时间戳备份中。若只想构建到临时目录，运行 `bash build.sh "$(mktemp -d)"`。

## 使用

1. 确认右上角显示 **C955 已连接**。连接状态变化后可点击旁边的刷新按钮。
2. 在左侧选一个主题，或先选分区再设置模式、颜色、亮度和速度。个别模式使用固定参数，对应的控件会变灰。
3. 点击 **应用灯效** 发送面板中所有分区的设置。**另存为主题** 只把方案保存到当前用户的本地偏好。

面板显示上次从应用发送的方案或默认预览，无法从硬件读取当前主题。打开应用不会自动改变灯效。程序不发送写入闪存的保存指令，断电后能否保留设置取决于设备。

## 测试和协议

```sh
out="$(mktemp -d)"
xcrun swiftc Lights.swift Themes.swift Test.swift -o "$out/check"
"$out/check"
```

默认测试覆盖指令长度、分区顺序、颜色、主题序列化和无效参数，不访问 USB。接入设备后运行 `"$out/check" --probe` 可检查连接。只有显式运行 `"$out/check" --yellow` 才会从测试工具下发黄色常亮。

[Lights.swift](Lights.swift) 负责生成与发送 64 字节 HID 特征报告。报告 ID 为 `0xCC`，相邻指令间隔 50 毫秒。以下地址均为十六进制。

| 目标 | 地址 |
| --- | --- |
| 前置风扇 | `10`、`14`、`16` |
| 顶部风扇 | `12`、`15` |
| 后置风扇 | `11` |
| CPU 风扇 | `13` |
| 前面板标志 | `17` |

每次应用先清除轮播状态，再逐区发送模式、速度、亮度和 RGB，最后用 `2D FF FF` 应用。流星轮播会额外发送 `41 FF` 和 `42 01`。

## 参考与许可

本项目为非官方独立实现。分区映射与主题参数参照本机 Legion Zone 的 90XF 配置，并对照 [OpenRGB 的 C955 支持记录](https://gitlab.com/CalcProgrammer1/OpenRGB/-/merge_requests/3760)。机型介绍见[联想社区](https://club.lenovo.com.cn/thread-7926118-1-1.html)。仓库不含联想软件、固件或字体文件。

本项目采用 [MIT + NO CLAUDE License（MITNC-1.0）](LICENSE)，属于源码可见许可。第 2 条排除了 Anthropic 及条款列明的其他主体。其他用户可按协议使用、修改、分发和商用。再分发或发布衍生作品时，须保留版权声明、许可声明和第 2 条的限制。构建脚本会将完整协议放入应用包的 `Contents/Resources/LICENSE`。

许可证标识为 `LicenseRef-MITNC-1.0`。详见 [MITNC 项目说明](https://github.com/the-shop/mitnc)。Lenovo 和 LEGION 商标归各自权利人所有。
