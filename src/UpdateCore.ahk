#Requires AutoHotkey v2.0

ApplyFinalUpdate() {
    target := A_ScriptDir "\YouTubeTitleFixer.exe"
    backup := A_ScriptDir "\Data\previous.exe"
    report := A_ScriptDir "\Data\update_result.json"
    moved := false, started := false, stage := "preflight"
    try {
        if !A_IsCompiled || StrLower(A_ScriptFullPath) = StrLower(target)
            throw Error("请运行更新入口。")
        DirCreate(A_ScriptDir "\Data")
        if FileExist(backup)
            throw Error("上次更新的临时文件仍在，请先完成上次更新。")
        if RunWait('"' A_ScriptFullPath '" --self-test "' A_ScriptDir '\Data\update_validation.json"', A_ScriptDir, "Hide") != 0
            throw Error("新版本自检未通过，原程序未更改。")
        stage := "close_previous"
        if hwnd := WinExist("YTTitleFixerShared_v2 ahk_class AutoHotkey") {
            if StrLower(WinGetProcessPath(hwnd)) != StrLower(target)
                throw Error("其他目录中的工具正在运行，请先退出那个版本。")
            previousPid := WinGetPID(hwnd)
            PostMessage(0x8001, 0, 0, , hwnd)
            if ProcessWaitClose(previousPid, 10)
                throw Error("原工具尚未安全退出，请稍后重试。")
        }
        stage := "replace_executable"
        if FileExist(target) {
            FileMove(target, backup)
            moved := true
        }
        FileCopy(A_ScriptFullPath, target, 1)
        sourceBytes := FileRead(A_ScriptFullPath, "RAW")
        targetBytes := FileRead(target, "RAW")
        if sourceBytes.Size != targetBytes.Size || DllCall("msvcrt\memcmp", "Ptr", sourceBytes, "Ptr", targetBytes, "UPtr", sourceBytes.Size, "Int") != 0
            throw Error("最终 EXE 校验失败。")
        stage := "start_final"
        Run('"' target '"', A_ScriptDir, , &newPid)
        started := true
        deadline := A_TickCount + 10000, ready := false
        while A_TickCount < deadline {
            if !ProcessExist(newPid)
                break
            try {
                status := FileRead(A_ScriptDir "\Data\status.json", "UTF-8")
                if InStr(status, '"version":"3.0.0"') && InStr(status, '"pid":' newPid ',') && InStr(status, '"enabled":true') {
                    ready := true
                    break
                }
            }
            Sleep(100)
        }
        if !ready
            throw Error("新版本没有正常启用 F8。")
        if moved
            FileDelete(backup)
        WriteText(report, '{"success":true,"version":"3.0.0","pid":' newPid ',"session_id":' CurrentSession() ',"mode":"generic_spaces"}')
        return 0
    } catch as err {
        if started {
            try {
                if hwnd := WinExist("YTTitleFixerShared_v2 ahk_pid " newPid)
                    PostMessage(0x8001, 0, 0, , hwnd)
                ProcessWaitClose(newPid, 10)
            }
        }
        if moved && FileExist(backup) {
            try {
                if FileExist(target)
                    FileDelete(target)
                FileMove(backup, target)
                Run('"' target '" --startup', A_ScriptDir)
            }
        }
        try WriteText(report, '{"success":false,"stage":' JsonValue(stage) ',"error":' JsonValue(err.Message) ',"line":' err.Line '}')
        MsgBox("更新未完成：" err.Message, "YouTubeTitleFixer", "Iconx")
        return 1
    }
}
