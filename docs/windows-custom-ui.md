# RustDesk Windows 桌面版

在这个仓库根目录执行以下命令。首次构建、更新上游、切换 Rust 特性或修改原生依赖后，都应跑完整构建。

```powershell
py -3.14 scripts/build_windows.py
```

只修改 Flutter 界面时，以下命令会复用最近一次完整构建的 Rust DLL，重新构建 Windows 界面和单文件包。

```powershell
py -3.14 scripts/build_windows.py --ui-only
```

最终文件在 `dist/RustDesk-<版本>-x64.exe`。脚本使用仓库自带的 `libs/portable/generate.py` 打包。日志在 `target/build-logs/`。脚本不会安装客户端、启动系统服务或改写服务器设置。

## 本机依赖

本机将 Flutter SDK、vcpkg 和 Pub 缓存放在 `%USERPROFILE%\workspace\GitRoot` 下，与 `rustdesk` 平级。构建脚本通过用户环境变量查找依赖。环境变量更新后，重新打开终端或 IDE 可加载新值。

| 配置 | 本机位置 | 用途 |
| --- | --- | --- |
| `PATH` | `GitRoot\flutter\bin`、`GitRoot\vcpkg` | 查找 Flutter 和 vcpkg 命令 |
| `PUB_CACHE` | `GitRoot\pub-cache` | 由 Pub 管理 Dart 和 Git 依赖 |
| `VCPKG_ROOT` | `GitRoot\vcpkg` | 使用 `installed\x64-windows-static` 下的库 |

`PUB_CACHE` 只存放可复用的包源码、Git 检出和校验数据。具体使用哪些版本由本项目的 `flutter/pubspec.lock` 决定。`VCPKG_ROOT/installed` 里的静态库可供使用相同版本、特性和目标架构的项目复用。

## 项目内文件

| 路径 | 内容 |
| --- | --- |
| `flutter/lib/`、`libs/hbb_common/` | 客户端源码和正式子模块，保留在仓库中 |
| `flutter/.dart_tool/`、`flutter/build/`、各平台的 `flutter/ephemeral/` | 本项目解析的包路径、插件链接、Flutter 编译缓存和产物 |
| `target/release/`、`target/win64/`、`target/build-logs/` | 本项目的 Cargo、CMake 构建文件和日志 |
| `target/libclang/` | Rust bindgen 使用的 Windows x64 版 libclang 18.1.1，仅完整构建需要 |
| `target/portable-inputs/`、`target/portable-tools/` | Windows 打包专用驱动和 Python 依赖 |
| `dist/` | 可分发的单文件客户端 |

完整构建会在缺少 libclang 时通过 pip 安装到 `target/libclang/`，校验 DLL 的 SHA-256，并仅在构建进程中设置 `LIBCLANG_PATH`。仅修改 UI 时，`--ui-only` 会跳过这一步。

清理本项目的构建缓存不会删除外部工具链。重新构建时可能需要联网获取 libclang、Brotli 和驱动包，驱动包在解压前校验 SHA-256。

## 新机器准备

1. 准备 Python 3.14、Rust、Visual Studio 2022 C++ 工具链、Windows SDK 和 CMake。Flutter 未检测到 VS 内置 CMake 时，脚本调用 PATH 中的独立 CMake。
2. 初始化 Git 子模块。按 [官方 Windows 工作流](../.github/workflows/flutter-build.yml) 准备与源码版本匹配的 `bridge-artifact`、Flutter 和 vcpkg 依赖。当前基线使用 Flutter 3.24.5，SDK 需要应用[下拉菜单补丁](../.github/patches/flutter_3.24.4_dropdown_menu_enableFilter.diff)。更新或重置共享 SDK 前请检查补丁。
3. 设置上述变量。脚本默认使用已有的 Cargo 和 Pub 缓存。新机器首次构建或锁文件变更时，在仓库根目录运行 `cargo fetch --locked`，再到 `flutter/` 执行 `flutter pub get --enforce-lockfile`。Windows 未启用符号链接时，脚本可通过目录联接处理桌面插件。
4. 回到仓库根目录执行完整构建。单文件打包使用 [RustDesk 自带的打包器](../libs/portable/generate.py)。

## 测试

在仓库根目录运行以下命令。

```powershell
Push-Location flutter
try {
    flutter test --no-pub
} finally {
    Pop-Location
}
```

Windows 上 `download_path_test.dart` 的符号链接用例需要系统允许创建符号链接。缺少权限时可能报错 1314。

## 上游更新

日常修改在 `custom-ui` 分支进行。`origin` 指向自己的仓库，`upstream` 指向 RustDesk 官方仓库。更新前先获取上游历史并核对差异，重点检查 Flutter 依赖、桥接文件和子模块版本。更新后重新验证 ID 连接、控制栏、设置及安装窗口，再执行完整构建。
