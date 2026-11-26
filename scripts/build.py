"""Build and test the portable Windows release using pinned official tools.

SPDX-License-Identifier: GPL-2.0-only
Only Python's standard library is required.
"""

from __future__ import annotations

import argparse
import ctypes
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import urllib.request
import xml.etree.ElementTree as ET
import zipfile

ROOT = Path(__file__).resolve().parent.parent
SOURCES = (
    "YouTubeTitleFixer.ahk", "PortableCore.ahk", "PortableTests.ahk",
    "StartupCore.ahk", "UpdateCore.ahk",
)


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def obtain(spec: dict, downloads: Path, offline: bool) -> Path:
    destination = downloads / spec["filename"]
    if not destination.exists():
        if offline:
            raise RuntimeError(f"Missing cached download: {destination.name}")
        temporary = destination.with_suffix(destination.suffix + ".part")
        request = urllib.request.Request(spec["url"], headers={"User-Agent": "YouTubeTitleFixer-build"})
        print(f"Downloading {destination.name}", flush=True)
        try:
            with urllib.request.urlopen(request, timeout=90) as response, temporary.open("wb") as output:
                shutil.copyfileobj(response, output)
            if sha256(temporary) != spec["sha256"]:
                raise RuntimeError(f"Checksum mismatch: {destination.name}")
            temporary.replace(destination)
        finally:
            if temporary.exists():
                temporary.unlink()
    if sha256(destination) != spec["sha256"]:
        raise RuntimeError(f"Cached checksum mismatch: {destination.name}")
    return destination


def extract(archive: Path, destination: Path) -> None:
    destination.mkdir(parents=True, exist_ok=True)
    boundary = destination.resolve()
    with zipfile.ZipFile(archive) as source:
        for name in source.namelist():
            resolved = (destination / name).resolve()
            if not resolved.is_relative_to(boundary):
                raise RuntimeError("Archive path escapes the tool directory")
        source.extractall(destination)


def run(arguments: list[str | Path], timeout: int = 90) -> None:
    completed = subprocess.run(
        [str(arg) for arg in arguments], cwd=ROOT, capture_output=True,
        text=True, encoding="utf-8", errors="replace", timeout=timeout,
    )
    if completed.returncode:
        raise RuntimeError(
            f"{Path(arguments[0]).name} exited {completed.returncode}\n"
            f"{completed.stdout}\n{completed.stderr}"
        )


def read_result(path: Path) -> dict:
    result = json.loads(path.read_text(encoding="utf-8-sig"))
    if not result.get("passed"):
        raise RuntimeError(f"Test failed: {result}")
    return result


def execution_manifest(exe: Path) -> dict:
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    kernel.LoadLibraryExW.argtypes = [ctypes.c_wchar_p, ctypes.c_void_p, ctypes.c_ulong]
    kernel.LoadLibraryExW.restype = ctypes.c_void_p
    kernel.FindResourceW.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p]
    kernel.FindResourceW.restype = ctypes.c_void_p
    kernel.SizeofResource.argtypes = [ctypes.c_void_p, ctypes.c_void_p]
    kernel.SizeofResource.restype = ctypes.c_ulong
    kernel.LoadResource.argtypes = [ctypes.c_void_p, ctypes.c_void_p]
    kernel.LoadResource.restype = ctypes.c_void_p
    kernel.LockResource.argtypes = [ctypes.c_void_p]
    kernel.LockResource.restype = ctypes.c_void_p
    kernel.FreeLibrary.argtypes = [ctypes.c_void_p]
    module = kernel.LoadLibraryExW(str(exe), None, 2)
    if not module:
        raise ctypes.WinError(ctypes.get_last_error())
    try:
        resource = kernel.FindResourceW(module, ctypes.c_void_p(1), ctypes.c_void_p(24))
        if not resource:
            raise RuntimeError("Executable manifest is missing")
        size = kernel.SizeofResource(module, resource)
        pointer = kernel.LockResource(kernel.LoadResource(module, resource))
        document = ET.fromstring(ctypes.string_at(pointer, size).decode("utf-8-sig").rstrip("\0"))
    finally:
        kernel.FreeLibrary(module)
    settings = next(node.attrib for node in document.iter() if node.tag.endswith("requestedExecutionLevel"))
    if settings.get("level") != "asInvoker" or settings.get("uiAccess") != "false":
        raise RuntimeError(f"Unexpected privilege request: {settings}")
    return settings


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--offline", action="store_true", help="Use the verified local download cache only")
    parser.add_argument("--desktop-tests", action="store_true", help="Run Notepad/F8 tests on an idle interactive desktop")
    args = parser.parse_args()
    if os.name != "nt":
        parser.error("The executable and its tests must be built on Windows.")

    version = (ROOT / "version.txt").read_text(encoding="utf-8-sig").strip()
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        raise RuntimeError("version.txt must contain a semantic release version")
    main_source = (ROOT / "src" / SOURCES[0]).read_text(encoding="utf-8-sig")
    if f";@Ahk2Exe-SetVersion {version}" not in main_source or f'Version := "{version}"' not in main_source:
        raise RuntimeError("Source version differs from version.txt")

    toolchain = json.loads((ROOT / "scripts" / "toolchain.json").read_text(encoding="utf-8-sig"))
    tools = ROOT / ".tools"
    downloads = tools / "downloads"
    downloads.mkdir(parents=True, exist_ok=True)
    archives = {name: obtain(spec, downloads, args.offline) for name, spec in toolchain.items()}
    extract(archives["runtime"], tools / "runtime")
    extract(archives["compiler"], tools / "compiler")
    runtime = tools / "runtime" / "AutoHotkey64.exe"
    compiler = tools / "compiler" / "Ahk2Exe.exe"

    build = ROOT / "build"
    checks = build / "checks"
    checks.mkdir(parents=True, exist_ok=True)
    package = build / "YouTubeTitleFixer"
    resolved = package.resolve()
    if not resolved.is_relative_to(ROOT) or package.is_symlink():
        raise RuntimeError("Package directory is outside this project")
    if package.exists():
        shutil.rmtree(package)
    package.mkdir()
    exe = package / "YouTubeTitleFixer.exe"
    source = ROOT / "src" / SOURCES[0]
    run([runtime, "/ErrorStdOut=UTF-8", "/Validate", source])
    run([compiler, "/in", source, "/out", exe, "/base", runtime, "/compress", "0", "/silent", "verbose"])
    if not exe.exists():
        raise RuntimeError("Compiler did not produce the executable")

    results = {"version": version, "manifest": execution_manifest(exe)}
    for mode, name in [("--self-test", "format"), ("--startup-self-test", "startup")]:
        report = checks / f"{name}.json"
        if report.exists():
            report.unlink()
        run([exe, mode, report])
        results[name] = read_result(report)
        if not results[name].get("compiled"):
            raise RuntimeError("Test did not exercise the compiled executable")
    if args.desktop_tests:
        report = checks / "desktop.json"
        if report.exists():
            report.unlink()
        run([exe, "--desktop-test", report], timeout=120)
        results["desktop"] = read_result(report)
        if not results["desktop"].get("session_id"):
            raise RuntimeError("Desktop test did not run in an interactive user session")

    # Package a clean source tree, never runtime Data or development history.
    source_package = package / "Source"
    (source_package / "src").mkdir(parents=True)
    (source_package / "scripts").mkdir()
    for name in SOURCES:
        shutil.copy2(ROOT / "src" / name, source_package / "src" / name)
    for name in ["build.py", "toolchain.json"]:
        shutil.copy2(ROOT / "scripts" / name, source_package / "scripts" / name)
    for name in [
        "README.md", "README.en.md", "使用说明.txt", "LICENSE", "NOTICE",
        "version.txt", "CHANGELOG.md", "CONTRIBUTING.md", ".gitignore", ".gitattributes",
    ]:
        shutil.copy2(ROOT / name, source_package / name)
    (source_package / "docs").mkdir()
    shutil.copy2(ROOT / "docs" / "MAINTAINING.md", source_package / "docs" / "MAINTAINING.md")
    (source_package / ".github" / "workflows").mkdir(parents=True)
    shutil.copy2(ROOT / ".github" / "workflows" / "build.yml", source_package / ".github" / "workflows" / "build.yml")
    for name in ["README.md", "README.en.md", "使用说明.txt", "LICENSE", "NOTICE"]:
        shutil.copy2(ROOT / name, package / name)
    licenses = package / "Licenses"
    licenses.mkdir()
    shutil.copy2(tools / "runtime" / "license.txt", licenses / "AutoHotkey-GPL-2.0.txt")
    shutil.copy2(archives["runtime_source"], licenses / archives["runtime_source"].name)

    dist = ROOT / "dist"
    dist.mkdir(exist_ok=True)
    archive = dist / f"YouTubeTitleFixer-v{version}-windows-x64.zip"
    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as output:
        for file in sorted(package.rglob("*")):
            if file.is_file():
                output.write(file, "YouTubeTitleFixer/" + file.relative_to(package).as_posix())
    with zipfile.ZipFile(archive) as output:
        if output.testzip() is not None:
            raise RuntimeError("Release ZIP is corrupt")
        if any("Data" in Path(name).parts or ".tools" in Path(name).parts for name in output.namelist()):
            raise RuntimeError("Runtime data or tool cache was included")
    checksum = sha256(archive)
    (dist / "SHA256SUMS.txt").write_text(f"{checksum}  {archive.name}\n", encoding="utf-8")
    results.update(exe_sha256=sha256(exe), zip_sha256=checksum, zip_bytes=archive.stat().st_size)
    (build / "results.json").write_text(json.dumps(results, indent=2), encoding="utf-8")
    print(json.dumps(results, ensure_ascii=False, indent=2))
    print(f"Release: dist/{archive.name}")


if __name__ == "__main__":
    main()
