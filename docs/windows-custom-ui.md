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

当前分支从 `c73b624d4` 开始，`libs/hbb_common` 固定在 `4aa4ed265`。本机已有匹配的桥接文件和离线依赖。脚本使用 Rust 及其本机 Cargo 缓存、Visual Studio 2022 C++ 工具链、Windows SDK、CMake 和 Python 3.14。若 Flutter 未找到 VS 内置的 CMake，脚本会使用 PATH 中的独立 CMake。

`target/deps-win/` 保存以下本机依赖，不提交到 Git。清理构建产物时请保留此目录。直接执行 `cargo clean` 会把它一起删除。

| 路径 | 用途 |
| --- | --- |
| `flutter/` | Flutter 3.24.5，应用官方工作流中的下拉菜单补丁 |
| `pub-cache/` | 与 `flutter/pubspec.lock` 匹配的 Dart 和 Git 包缓存 |
| `v/installed/` | vcpkg 的 x64-windows-static 库，`v/` 下还应有 `.vcpkg-root` |
| `tools/clang/native/` | libclang |
| `portable-tools/` | Python Brotli 模块 |
| `portable-inputs/` | 打包用的打印及虚拟显示驱动压缩包，文件名与 SHA-256 见构建脚本 |

在新机器上，先初始化 Git 子模块，按 [Windows 构建工作流](../.github/workflows/flutter-build.yml) 准备上述依赖、Cargo 缓存和同提交的 `bridge-artifact`。桥接文件按原有相对路径放回仓库，保留官方忽略规则。SDK 中的补丁见 [dropdown_menu_enableFilter](../.github/patches/flutter_3.24.4_dropdown_menu_enableFilter.diff)。本机脚本按离线模式运行，不负责下载工具链。

## 测试

在已准备好依赖的仓库根目录中运行以下命令。

```powershell
$env:PUB_CACHE = (Resolve-Path target/deps-win/pub-cache).Path
Push-Location flutter
try {
    & ../target/deps-win/flutter/bin/flutter.bat test --no-pub
} finally {
    Pop-Location
}
```

Windows 上 `download_path_test.dart` 的符号链接用例需要系统允许创建符号链接。缺少权限时可能报错 1314。

## 上游更新

日常修改在 `custom-ui` 分支进行。`origin` 指向自己的仓库，`upstream` 指向 RustDesk 官方仓库。更新前先获取上游历史并核对差异，重点检查 Flutter 依赖、桥接文件和子模块版本。更新后重新验证 ID 连接、控制栏、设置及安装窗口，再执行完整构建。
