"""Build the Windows x64 client and its single-file distribution."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import tomllib
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / "flutter"
TARGET = ROOT / "target"
RELEASE = TARGET / "release"
PORTABLE = ROOT / "libs/portable"
LOGS = TARGET / "build-logs"
FLUTTER = shutil.which("flutter")
PUB_CACHE = Path(os.environ.get("PUB_CACHE") or Path(os.environ["LOCALAPPDATA"]) / "Pub/Cache")
DRIVERS = {
    "printer_driver_adapter.zip": "e90e5d52c8807b4c6293c78a52479338715e0bf396b1b34802777b8c452e6781",
    "rustdesk_printer_driver_v4-1.4.zip": "c4cf4d3b48c4d9079b243edc43bb1db03b076282bc259c9f49883e9db20fa8b5",
    "usbmmidd_v2.zip": "629b51e9944762bae73948171c65d09a79595cf4c771a82ebc003fbba5b24f51",
}


def run(name, *args, cwd=ROOT, fallback=None):
    print(f"Building {name}...", flush=True)
    log = LOGS / f"{name}.log"
    with log.open("wb") as stream:
        result = subprocess.run([str(a) for a in args], cwd=cwd, stdout=stream,
                                stderr=subprocess.STDOUT)
    if result.returncode:
        output = log.read_text("utf-8", errors="replace")
        if fallback and fallback in output:
            return False
        raise SystemExit(f"{output[-2400:]}\nSee {log}")
    return True


def prepare_libclang():
    tools = TARGET / "libclang"
    native = tools / "clang/native"
    dll = native / "libclang.dll"
    if not dll.is_file():
        run("libclang", sys.executable, "-m", "pip", "install", "--target", tools,
            "--only-binary=:all:", "--no-deps", "--no-compile", "--upgrade", "libclang==18.1.1")
    if hashlib.sha256(dll.read_bytes()).hexdigest() != (
        "b13ec96d9a036d6c6c36dd09e00415ead7acc7fcfd40e721bf33ea86b3490f9d"
    ):
        raise SystemExit(f"Unexpected Windows x64 libclang: {dll}")
    os.environ["LIBCLANG_PATH"] = str(native)


def prepare_plugins():
    args = (FLUTTER, "pub", "get", "--offline", "--enforce-lockfile")
    ready = run("pub", *args, cwd=APP, fallback="requires symlink support")

    # Flutter checks both desktop plugin directories on Windows. Directory
    # junctions work on machines without permission to create symbolic links.
    import _winapi
    plugins = json.loads((APP / ".flutter-plugins-dependencies").read_text("utf-8"))
    for platform in ("windows", "linux"):
        links = APP / platform / "flutter/ephemeral/.plugin_symlinks"
        links.mkdir(parents=True, exist_ok=True)
        for plugin in plugins["plugins"][platform]:
            source = Path(plugin["path"]).resolve(strict=True)
            link = links / plugin["name"]
            if not source.is_relative_to(PUB_CACHE.resolve()) or link.parent != links:
                raise SystemExit(f"Unexpected plugin path: {source} -> {link}")
            if not link.exists():
                _winapi.CreateJunction(str(source), str(link))
            if not link.samefile(source):
                raise SystemExit(f"Stale plugin junction: {link}")
    if not ready:
        run("pub-retry", *args, cwd=APP)


def build_windows():
    prepare_plugins()
    if run("flutter-windows", FLUTTER, "build", "windows", "--release",
           "--no-pub", "--no-tree-shake-icons", cwd=APP,
           fallback="Unable to find suitable Visual Studio toolchain"):
        return APP / "build/windows/x64/runner/Release"

    # Flutter 3.24 writes the Windows configuration before checking for
    # bundled CMake. This installation uses standalone CMake with VS 2022.
    build = TARGET / "win64"
    run("configure", "cmake", "-S", APP / "windows", "-B", build,
        "-G", "Visual Studio 17 2022", "-A", "x64",
        "-DFLUTTER_TARGET_PLATFORM=windows-x64", cwd=APP)
    run("windows", "cmake", "--build", build, "--config", "Release",
        "--target", "INSTALL", "--parallel", "5", cwd=APP)
    return build / "runner/Release"


def add_drivers(payload):
    for filename, digest in DRIVERS.items():
        archive = TARGET / "portable-inputs" / filename
        if archive.exists():
            data = archive.read_bytes()
        else:
            release = ("rustdesk-org/rdev/releases/download/usbmmidd_v2"
                       if filename == "usbmmidd_v2.zip"
                       else "rustdesk/hbb_common/releases/download/driver")
            with urllib.request.urlopen(f"https://github.com/{release}/{filename}", timeout=60) as response:
                data = response.read()
        if hashlib.sha256(data).hexdigest() != digest:
            raise SystemExit(f"Unexpected driver archive: {archive}")
        if not archive.exists():
            archive.parent.mkdir(exist_ok=True)
            archive.write_bytes(data)
        with zipfile.ZipFile(archive) as z:
            for member in z.namelist():
                if member.endswith(("/", ".exe", ".bat")) or "/Win32/" in member:
                    continue
                path = payload / member.replace("rustdesk_printer_driver_v4-1.4/",
                                                "drivers/RustDeskPrinterDriver/")
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(z.read(member))
    shutil.copy2(RELEASE / "dylib_virtual_display.dll", payload)


def package(bundle):
    tools = TARGET / "portable-tools"
    if not (tools / "brotli.py").is_file():
        run("brotli", sys.executable, "-m", "pip", "install", "--target", tools,
            "-r", PORTABLE / "requirements.txt")
    version = tomllib.loads((ROOT / "Cargo.toml").read_text("utf-8"))["package"]["version"]
    output = ROOT / "dist" / f"RustDesk-{version}-x64.exe"
    generated = [PORTABLE / "data.bin", PORTABLE / "app_metadata.toml"]
    if any(item.exists() for item in generated):
        raise SystemExit("Portable build inputs already exist in libs/portable.")
    with tempfile.TemporaryDirectory(dir=TARGET) as staging:
        payload = Path(staging) / "payload"
        payload.mkdir()
        for item in [bundle / "rustdesk.exe", *bundle.glob("*.dll")]:
            shutil.copy2(item, payload)
        shutil.copytree(bundle / "data", payload / "data")
        add_drivers(payload)
        for name in ("data/app.so", "data/icudtl.dat", "librustdesk.dll", "flutter_windows.dll"):
            if not (payload / name).stat().st_size:
                raise SystemExit(f"Empty bundle file: {name}")
        try:
            run("portable", sys.executable, "-B", "generate.py", "-f", payload,
                "-o", PORTABLE, "-l", "8", cwd=PORTABLE)
            exe = RELEASE / "rustdesk-portable-packer.exe"
            binary = exe.read_bytes()
            if not all(f.stat().st_size and f.read_bytes() in binary for f in generated):
                raise SystemExit("Portable bundle does not contain the new payload.")
            output.parent.mkdir(exist_ok=True)
            staged = Path(staging) / output.name
            shutil.copy2(exe, staged)
            staged.replace(output)
        finally:
            for item in generated:
                item.unlink(missing_ok=True)
    print(output)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ui-only", action="store_true",
                        help="Reuse Rust DLLs from the previous full build.")
    args = parser.parse_args()
    if not FLUTTER:
        raise SystemExit("Add the Flutter SDK bin directory to PATH.")
    LOGS.mkdir(parents=True, exist_ok=True)
    os.environ.update(
        PYTHONPATH=str(TARGET / "portable-tools"),
        FLUTTER_SUPPRESS_ANALYTICS="true", DART_SUPPRESS_ANALYTICS="true", CI="true",
        VCPKG_DEFAULT_TRIPLET="x64-windows-static",
        VCPKG_DEFAULT_HOST_TRIPLET="x64-windows-static",
        CARGO_TARGET_DIR=str(TARGET), CARGO_INCREMENTAL="0", CARGO_NET_OFFLINE="true",
    )
    if not args.ui_only:
        if not os.environ.get("VCPKG_ROOT"):
            raise SystemExit("Set VCPKG_ROOT before building.")
        prepare_libclang()
        run("rust", "cargo", "build", "--locked", "--release", "--lib",
            "--features", "flutter,hwcodec,vram")
        run("virtual-display", "cargo", "build", "--locked", "--release",
            "--lib", "-p", "dylib_virtual_display")
    elif not all((RELEASE / name).exists() for name in
                 ("librustdesk.dll", "dylib_virtual_display.dll")):
        raise SystemExit("Run a full build first.")
    package(build_windows())


if __name__ == "__main__":
    main()
