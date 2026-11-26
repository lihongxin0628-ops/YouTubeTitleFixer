# YouTubeTitleFixer

[English](README.en.md) · [下载 Windows 版](https://github.com/lihongxin0628-ops/YouTubeTitleFixer/releases/latest) · [GPL-2.0](LICENSE)

**选中文字，按 F8：空格变成 `_`，数字之间的空格变成 `-`。**

一个免安装的 Windows 桌面快捷键工具，适合整理视频标题、素材名称和其他单行文字。无需标题库、账号、API 或文件导入。

| 选中的文字 | 按 F8 后 |
| --- | --- |
| `任意 新标题` | `任意_新标题` |
| `1 2` | `1-2` |
| `Product EN 16 9 Feature` | `Product_EN_16-9_Feature` |
| `Hello   world` | `Hello_world` |
| `2026 11 26` | `2026-11-26` |

## 开始使用

1. 在 [Releases](https://github.com/lihongxin0628-ops/YouTubeTitleFixer/releases/latest) 下载 `YouTubeTitleFixer-v3.0.0-windows-x64.zip`。
2. **完整解压**到一个固定文件夹，双击 `YouTubeTitleFixer.exe`。
3. 在标题输入框中按 **Ctrl+A → 松开按键 → F8**。
4. 如果希望以后登录自动运行，勾选一次“登录 Windows 后自动启动（当前用户）”，然后收起到托盘。

普通用户无需安装 AutoHotkey 或 Python，也无需管理员权限。不要在 ZIP 内直接运行；启用自动启动后，请保留解压目录。移动前先取消自动启动，移动后重新启用。

## 转换规则

- 每段连续水平空白变成一个 `_`，包含普通空格、制表符、全角空格等。
- 空白两侧紧邻 ASCII 数字 `0–9` 时，使用 `-`。因此 `A1 2B` 也会变成 `A1-2B`。
- 保留原文字、大小写、扩展名以及已有的下划线、连字符和其他符号。
- 规则适用于任意单行文字，不识别产品线或视频功能，不猜测命名字段。
- 首尾空格同样会转换；选中多行、没有选区或选区发生变化时不修改。

## 支持范围

Windows 10/11 64 位；F8 在 Chrome、Edge、Firefox、Brave、Vivaldi、Opera 和记事本中响应。它会修改当前选区，保存和发布仍由你自己操作。

关闭设置窗口会收起到托盘；在设置或托盘菜单中选择“退出”才会停止 F8。再次双击 EXE 可打开设置。另一个程序占用 F8 时，请先处理快捷键冲突。

## 剪贴板与隐私

工具临时通过复制读取选区，替换前再次确认选区和焦点，操作后恢复原剪贴板，包括非文字格式。没有云端分析、浏览器自动化、账号登录或运行时网络请求。

`Data/status.json` 只保存版本、进程号、开关状态、操作次数和结果类别，不保存选中文字或剪贴板内容。目录不可写时，运行数据保存在当前用户的本地应用数据目录中。

## 从源码构建

需要 Windows 64 位和 Python 3.10 或更新版本；**仅开发和构建需要 Python**。

```powershell
git clone https://github.com/lihongxin0628-ops/YouTubeTitleFixer.git
cd YouTubeTitleFixer
py scripts/build.py
```

构建脚本从官方 GitHub 下载固定版本的 AutoHotkey 与 Ahk2Exe，验证 SHA-256，编译 EXE 并运行检查。工具链保存在 `.tools`，输出位于 `dist`。

- 默认运行：60 项格式规则/幂等检查、8 项启动项检查及 EXE 权限清单检查。
- 启动项检查只在测试目录创建临时快捷方式，不修改真实登录启动项。
- 如需手动做记事本 F8 验收：`py scripts/build.py --desktop-tests`。运行期间请勿操作键鼠；检测到焦点改变会中止测试。
- `--offline` 只使用已验证的本地工具链缓存。

GitHub Actions 执行无桌面交互的构建与检查。记事本测试需要已登录、可交互的 Windows 桌面，不在 CI 中自动发送按键。

## 项目结构

```text
src/       AutoHotkey v2 源码与测试
scripts/   构建、校验和打包
docs/      维护说明
.github/   Windows CI
```

## 许可证

项目源码采用 [GNU GPL v2.0](LICENSE)（`GPL-2.0-only`）。发行包包含项目源码、构建脚本、AutoHotkey 对应源码与许可；详情见 [NOTICE](NOTICE)。

本项目由社区独立开发，与 YouTube 或 Google 无隶属关系。
