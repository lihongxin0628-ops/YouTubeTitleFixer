# YouTubeTitleFixer

[中文](README.md) · [Download for Windows](https://github.com/lihongxin0628-ops/YouTubeTitleFixer/releases/latest) · [GPL-2.0](LICENSE)

**Select text and press F8: spaces become underscores, and spaces immediately between digits become hyphens.**

A portable Windows hotkey utility for video titles, asset names, and other single-line text. No title library, accounts, APIs, or file imports.

| Before | After F8 |
| --- | --- |
| `Any new title` | `Any_new_title` |
| `1 2` | `1-2` |
| `Product EN 16 9 Feature` | `Product_EN_16-9_Feature` |
| `Hello   world` | `Hello_world` |
| `2026 11 26` | `2026-11-26` |

## Quick start

1. Download the Windows x64 ZIP from [Releases](https://github.com/lihongxin0628-ops/YouTubeTitleFixer/releases/latest).
2. Extract the **whole ZIP** to a permanent folder and run `YouTubeTitleFixer.exe`.
3. In a text field, press **Ctrl+A, release the keys, then F8**.
4. To launch automatically after sign-in, enable the startup checkbox once, then minimize the settings window to the tray.

No AutoHotkey installation, Python installation, or administrator privileges are required to use the EXE. Keep the extracted folder in place after enabling startup. The current interface is in Chinese.

## Exact behavior

Each run of horizontal whitespace becomes `_`, unless its immediate neighbors are ASCII digits `0–9`, in which case it becomes `-`. Tabs and full-width spaces are supported. For example, `A1 2B` becomes `A1-2B`, and `1 2 3` becomes `1-2-3`.

Existing characters, letter case, file extensions, underscores, hyphens, and punctuation are preserved. Leading and trailing spaces are converted too. Multi-line selections, missing selections, and changed selections are left untouched.

## Compatibility and privacy

Windows 10/11 x64. F8 is enabled in Chrome, Edge, Firefox, Brave, Vivaldi, Opera, and Notepad. Saving and publishing remain manual.

The app temporarily copies the selection, checks focus and selection again, then restores the original clipboard, including non-text formats. It does not use browser automation, sign in to accounts, or make runtime network requests. `Data/status.json` contains operational state only, never selected text or clipboard contents.

Closing settings keeps the app in the tray. Use **退出程序** / the tray exit item to stop it. The startup checkbox is **登录 Windows 后自动启动（当前用户）**.

## Build and test

Build requirements: Windows x64 and Python 3.10+.

```powershell
git clone https://github.com/lihongxin0628-ops/YouTubeTitleFixer.git
cd YouTubeTitleFixer
py scripts/build.py
```

The standard-library-only build script downloads pinned official toolchains, verifies SHA-256, compiles the app, and runs 60 format/idempotence checks, 8 startup-shortcut checks, and the EXE manifest check. Outputs are written to `dist`; caches are kept in `.tools`.

Use `--offline` with a populated cache. Optional `--desktop-tests` runs 10 real Notepad/F8 checks on an interactive desktop; do not use the keyboard or mouse during that test. CI never sends desktop keystrokes.

## License

[GNU GPL v2.0](LICENSE), SPDX `GPL-2.0-only`. Release ZIPs include application sources, build scripts, and the corresponding AutoHotkey runtime source and license. See [NOTICE](NOTICE).

This independent community project is not affiliated with YouTube or Google.
