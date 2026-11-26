#Requires AutoHotkey v2.0

FormatTitle(text) {
    if text = "" || RegExMatch(text, "[\r\n\x{0085}\x{2028}\x{2029}]")
        return ""
    text := RegExReplace(text, "(?<=[0-9])\h+(?=[0-9])", "-")
    return RegExReplace(text, "\h+", "_")
}

WriteText(path, text) {
    SplitPath(path, , &directory)
    DirCreate(directory)
    output := FileOpen(path ".tmp", "w", "UTF-8-RAW")
    output.Write(text)
    output.Close()
    FileMove(path ".tmp", path, 1)
}

DataDirectory() {
    for directory in [A_ScriptDir "\Data", EnvGet("LOCALAPPDATA") "\YouTubeTitleFixerShare"] {
        try {
            DirCreate(directory)
            probe := directory "\write-check-" DllCall("GetCurrentProcessId", "UInt") ".tmp"
            file := FileOpen(probe, "w")
            file.Close()
            FileDelete(probe)
            return directory
        }
    }
    throw Error("无法写入运行数据，请将程序解压到本人可写入的文件夹。")
}

CurrentSession() {
    id := 0
    if !DllCall("Kernel32\ProcessIdToSessionId", "UInt", DllCall("GetCurrentProcessId", "UInt"), "UInt*", &id)
        throw OSError()
    return id
}

FocusSnapshot() {
    info := Buffer(8 + 6 * A_PtrSize + 16, 0)
    NumPut("UInt", info.Size, info)
    if !DllCall("GetGUIThreadInfo", "UInt", 0, "Ptr", info, "Int")
        return {Window: 0, Control: 0}
    return {Window: WinExist("A"), Control: NumGet(info, 8 + A_PtrSize, "Ptr")}
}

FocusMatches(original) {
    now := FocusSnapshot()
    return original.Window && now.Window = original.Window && now.Control = original.Control
}

JsonValue(text) {
    text := StrReplace(StrReplace(text, "\", "\\"), '"', '\"')
    text := StrReplace(StrReplace(text, "`r", "\r"), "`n", "\n")
    return '"' text '"'
}
