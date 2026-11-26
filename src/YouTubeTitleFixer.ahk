#Requires AutoHotkey v2.0
#SingleInstance Off
;@Ahk2Exe-SetName YouTubeTitleFixer
;@Ahk2Exe-SetDescription YouTubeTitleFixer Space Formatter
;@Ahk2Exe-SetVersion 3.0.0
;@Ahk2Exe-SetOrigFilename YouTubeTitleFixer.exe
#Include PortableCore.ahk
#Include StartupCore.ahk
#Include PortableTests.ahk
#Include UpdateCore.ahk

global Version := "3.0.0", Busy := false, ClipBackup := "", Enabled := false, HotkeyInstalled := false
global ActionCount := 0, LastAction := "ready", MainGui := "", StatusText := "", ToggleButton := ""
global StoreDir := "", IsDesktopTest := false, ReportPath := "", StartupBox := ""
SetKeyDelay(30, 30)
DetectHiddenWindows(true)
SetTitleMatchMode(3)
mode := A_Args.Length ? A_Args[1] : ""
if mode = "--self-test"
    ExitApp(RunMatchingChecks(A_Args.Length > 1 ? A_Args[2] : A_ScriptDir "\format-test.json"))
if mode = "--startup-self-test"
    ExitApp(RunStartupChecks(A_Args.Length > 1 ? A_Args[2] : A_ScriptDir "\startup-test.json"))
if CurrentSession() = 0
    ExitApp(2)
if A_ScriptName = "更新并启用.exe" || mode = "--apply-update"
    ExitApp(ApplyFinalUpdate())
if existing := WinExist("YTTitleFixerShared_v2 ahk_class AutoHotkey") {
    if mode != "--startup"
        PostMessage(0x8002, 0, 0, , existing)
    ExitApp()
}
WinSetTitle("YTTitleFixerShared_v2", A_ScriptHwnd)
OnExit(SharedCleanup)
Persistent()
OnMessage(0x8002, (*) => ShowSettings())
OnMessage(0x8001, RequestExit)
A_IconTip := "YouTubeTitleFixer — F8 转换空格"
A_TrayMenu.Delete()
A_TrayMenu.Add("打开设置", (*) => ShowSettings())
A_TrayMenu.Default := "打开设置"
A_TrayMenu.Add("启用 / 暂停 F8", (*) => ToggleHotkey())
A_TrayMenu.Add("退出", RequestExit)
if mode = "--desktop-test" {
    IsDesktopTest := true
    ReportPath := A_Args.Length > 1 ? A_Args[2] : A_ScriptDir "\desktop-test.json"
    if LegacyInstancePresent() {
        WriteText(ReportPath, '{"passed":false,"error":"another_title_fixer_is_running"}')
        ExitApp(3)
    }
    EnableHotkey()
    SetTimer(RunDesktopChecks, -400)
} else {
    try {
        StoreDir := DataDirectory()
        CreateSettings()
        EnableHotkey()
        PublishStatus()
        if mode != "--startup" || !Enabled
            ShowSettings()
    } catch as err {
        MsgBox(err.Message, "YouTubeTitleFixer", "Iconx")
        ExitApp(1)
    }
}

LegacyInstancePresent() {
    return !!WinExist("YouTubeTitleFixer | F8 ahk_class AutoHotkey")
}

CreateSettings() {
    global MainGui, StatusText, ToggleButton, StartupBox
    MainGui := Gui(, "YouTubeTitleFixer — 空格格式转换")
    MainGui.BackColor := "FFFFFF"
    MainGui.SetFont("s10", "Microsoft YaHei UI")
    MainGui.AddText("x22 y18 w630 h28", "选中文字，按 F8：空格 → _，数字之间的空格 → -")
    MainGui.AddText("x22 y57 w630 h48", "适用于任意单行文字，无需标题库或导入文件。`n保留原有文字、大小写和符号；连续空格合并为一个分隔符。")
    MainGui.AddText("x22 y117 w630 h58", "例如：任何 新标题 1 2 → 任何_新标题_1-2`n例如：Product EN 16 9 Feature → Product_EN_16-9_Feature")
    StatusText := MainGui.AddText("x22 y190 w630 h45", "")
    ToggleButton := MainGui.AddButton("x22 y247 w200 h38", "暂停 F8")
    ToggleButton.OnEvent("Click", (*) => ToggleHotkey())
    MainGui.AddButton("x238 y247 w200 h38", "收起到托盘").OnEvent("Click", (*) => MainGui.Hide())
    MainGui.AddButton("x454 y247 w200 h38", "退出程序").OnEvent("Click", RequestExit)
    StartupBox := MainGui.AddCheckbox("x22 y308 w630 h26", "登录 Windows 后自动启动（当前用户）")
    StartupBox.OnEvent("Click", ToggleStartup)
    MainGui.AddText("x22 y349 w630 h50", "使用：标题框 Ctrl+A → 松开按键 → F8。保存或发布仍由你操作。`n工具会恢复剪贴板；没有选区、选区变化或选中多行时不修改。")
    MainGui.OnEvent("Close", (*) => MainGui.Hide())
    MainGui.OnEvent("Escape", (*) => MainGui.Hide())
    UpdateStatus()
}

ShowSettings() {
    global MainGui, Busy
    if Busy || !IsObject(MainGui)
        return
    UpdateStatus()
    MainGui.Show("w680 h420")
}

UpdateStatus() {
    global Enabled, StatusText, ToggleButton, StartupBox
    if !IsObject(StatusText)
        return
    StatusText.Text := Enabled ? "F8 已启用 · 通用转换模式`n无需预先登记标题，可以收起窗口后直接使用。" : "F8 已暂停。"
    ToggleButton.Text := Enabled ? "暂停 F8" : "启用 F8"
    StartupBox.Value := StartupIsEnabled()
    PublishStatus()
}

ToggleStartup(control, *) {
    global Busy
    try {
        if Busy
            return
        if !A_IsCompiled
            throw Error("请通过 EXE 设置自动启动。")
        SetStartupLink(!!control.Value)
    } catch as err
        MsgBox(err.Message, "自动启动设置", "Icon!")
    finally
        UpdateStatus()
}

PublishStatus(running := true) {
    global StoreDir, Version, Enabled, ActionCount, LastAction, IsDesktopTest
    if StoreDir = "" || IsDesktopTest
        return
    try WriteText(StoreDir "\status.json", '{"version":' JsonValue(Version) ',"pid":' DllCall("GetCurrentProcessId", "UInt") ',"session_id":' CurrentSession() ',"running":' (running ? "true" : "false") ',"enabled":' (Enabled ? "true" : "false") ',"mode":"generic_spaces","actions":' ActionCount ',"last_action":' JsonValue(LastAction) ',"startup_enabled":' (StartupIsEnabled() ? "true" : "false") '}')
}

SupportedContext(*) {
    global Enabled
    if !Enabled
        return false
    try return InStr("|chrome.exe|msedge.exe|firefox.exe|brave.exe|vivaldi.exe|opera.exe|notepad.exe|", "|" StrLower(WinGetProcessName("A")) "|")
    return false
}

EnableHotkey() {
    global Enabled, HotkeyInstalled
    if LegacyInstancePresent()
        return false
    HotIf(SupportedContext)
    Hotkey("F8", RestoreTitle, "On T1 I0")
    HotIf()
    HotkeyInstalled := true
    Enabled := true
    UpdateStatus()
    return true
}

DisableHotkey() {
    global Enabled, HotkeyInstalled
    if HotkeyInstalled {
        HotIf(SupportedContext)
        Hotkey("F8", "Off")
        HotIf()
    }
    Enabled := false
    UpdateStatus()
}

ToggleHotkey() {
    global Busy, Enabled
    if Busy
        return
    if Enabled
        DisableHotkey()
    else {
        if !EnableHotkey()
            MsgBox("请先退出另一个标题修复工具，再启用 F8。", "暂未启用")
    }
}

RestoreTitle(*) {
    global Busy, ClipBackup, ActionCount, LastAction
    if Busy || IsObject(ClipBackup)
        return
    Busy := true, result := "error"
    try {
        if !KeyWait("F8", "L T1") {
            result := "key_not_released"
            return
        }
        Sleep(50)
        origin := FocusSnapshot()
        if !origin.Window || !origin.Control {
            result := "focus_unavailable"
            return
        }
        ClipBackup := ClipboardAll()
        if !FocusMatches(origin) {
            result := "focus_changed"
            return
        }
        A_Clipboard := ""
        SendEvent("^c")
        if !ClipWait(1.2) {
            result := "no_selection"
            return
        }
        selected := A_Clipboard
        replacement := FormatTitle(selected)
        if replacement = "" {
            result := "unsupported_text"
            return
        }
        if !FocusMatches(origin) {
            result := "focus_changed"
            return
        }
        if selected == replacement {
            result := "already_correct"
            return
        }
        A_Clipboard := ""
        SendEvent("^c")
        if !ClipWait(1.2) || !(A_Clipboard == selected) || !FocusMatches(origin) {
            result := "selection_changed"
            return
        }
        SendText(replacement)
        Sleep(200)
        result := "restored"
    } catch {
        result := "error"
    } finally {
        restored := RestoreSavedClipboard()
        Busy := false
        LastAction := restored ? result : "clipboard_restore_pending"
        ActionCount += 1
        if !restored
            SetTimer(RetryClipboardRestore, 100)
        PublishStatus()
        Notice(result = "restored" ? "已转换：空格 → _，数字间空格 → -" : result = "already_correct" ? "没有需要转换的空格" : result = "no_selection" ? "未修改：请先选中文字" : result = "unsupported_text" ? "未修改：请只选中一行文字" : "未修改：焦点或选区发生变化")
    }
}

RestoreSavedClipboard() {
    global ClipBackup
    if !IsObject(ClipBackup)
        return true
    Loop 5 {
        try {
            A_Clipboard := ClipBackup
            ClipBackup := ""
            return true
        } catch
            Sleep(30)
    }
    return false
}

RetryClipboardRestore() {
    if RestoreSavedClipboard()
        SetTimer(RetryClipboardRestore, 0)
}

Notice(message) {
    global IsDesktopTest
    if IsDesktopTest
        return
    ToolTip(message)
    SetTimer(() => ToolTip(), -1500)
}

RequestExit(*) {
    SetTimer(ExitWhenSafe, 100)
}

ExitWhenSafe() {
    global Busy
    if !Busy && RestoreSavedClipboard()
        ExitApp()
}

SharedCleanup(*) {
    RestoreSavedClipboard()
    RestoreTestClipboard()
    PublishStatus(false)
}
