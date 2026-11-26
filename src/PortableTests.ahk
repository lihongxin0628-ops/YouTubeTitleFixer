#Requires AutoHotkey v2.0
global TestOriginalClip := "", TestWindow := 0, TestEditor := "", TestFileName := "", DesktopPassed := 0

FormatCases() {
    return [
        ["1 2", "1-2"], ["9 16", "9-16"], ["16 9", "16-9"],
        ["任何 新标题 1 2", "任何_新标题_1-2"],
        ["Unknown video title", "Unknown_video_title"],
        ["Product EN 16 9 Feature STAFF Unlisted 20300101", "Product_EN_16-9_Feature_STAFF_Unlisted_20300101"],
        ["AAA BBB 4 5 CCC", "AAA_BBB_4-5_CCC"],
        ["a b c", "a_b_c"], ["Hello   world", "Hello_world"],
        ["1   2", "1-2"], [" leading trailing ", "_leading_trailing_"],
        ["a`t b", "a_b"], ["1`t2", "1-2"],
        ["Bonjour café été", "Bonjour_café_été"],
        ["a" Chr(0xA0) "b", "a_b"], ["1" Chr(0x3000) "2", "1-2"],
        ["already_good_16-9", "already_good_16-9"],
        ["1 2 3", "1-2-3"], ["2026 11 26", "2026-11-26"],
        ["A1 2B", "A1-2B"], ["1.5 2.5", "1.5-2.5"],
        ["x 1 y 2", "x_1_y_2"], ["hello world.mp4", "hello_world.mp4"],
        ["Case stays SAME", "Case_stays_SAME"], ["a - b", "a_-_b"],
        [" ", "_"], ["", ""], ["line one`nline two", ""],
        ["line one`rline two", ""], ["a" Chr(0x2028) "b", ""]
    ]
}

RunMatchingChecks(path) {
    checks := 0
    try {
        for pair in FormatCases() {
            actual := FormatTitle(pair[1])
            if !(actual == pair[2])
                throw Error("Formatting rule mismatch at case " (checks + 1))
            checks += 1
            if !(FormatTitle(actual) == actual)
                throw Error("Formatting was not idempotent")
            checks += 1
        }
        WriteText(path, '{"passed":true,"checks":' checks ',"compiled":' (A_IsCompiled ? "true" : "false") ',"pointer_bits":' (A_PtrSize * 8) ',"admin":' (A_IsAdmin ? "true" : "false") ',"session_id":' CurrentSession() ',"mode":"generic_spaces","title_library_required":false}')
        return 0
    } catch as err {
        try WriteText(path, '{"passed":false,"checks":' checks ',"error":' JsonValue(err.Message) ',"line":' err.Line '}')
        return 1
    }
}

RunDesktopChecks() {
    global TestOriginalClip, TestWindow, TestEditor, TestFileName, DesktopPassed
    global ReportPath, ActionCount, LastAction, ClipBackup
    SetTitleMatchMode(2)
    CoordMode("Mouse", "Screen")
    SendMode("Event")
    SendLevel(1)
    SetKeyDelay(15, 15)
    errorText := "", originalRestored := false, originalWindow := WinExist("A")
    try {
        desk := DllCall("OpenInputDesktop", "UInt", 0, "Int", false, "UInt", 1, "Ptr")
        if !desk
            throw Error("Interactive input desktop unavailable")
        DllCall("CloseDesktop", "Ptr", desk)
        TestOriginalClip := ClipboardAll()
        SplitPath(ReportPath, , &directory)
        DirCreate(directory)
        testFile := directory "\TitleFixerPortableTest_" A_Now "_" A_TickCount ".txt"
        SplitPath(testFile, &TestFileName)
        FileAppend("Portable title fixer acceptance test.", testFile, "UTF-8")
        Run('notepad.exe "' testFile '"')
        deadline := A_TickCount + 10000
        while A_TickCount < deadline {
            for hwnd in WinGetList("ahk_exe notepad.exe") {
                ; Windows 11 may open a new tab in an existing window.
                ; Only the uniquely named test document is ever edited.
                if InStr(WinGetTitle(hwnd), TestFileName) {
                    TestWindow := hwnd
                    break
                }
            }
            if TestWindow
                break
            Sleep(100)
        }
        if !TestWindow
            throw Error("Dedicated test Notepad document not found")
        WinActivate(TestWindow)
        if !WinWaitActive(TestWindow, , 5)
            throw Error("Test Notepad did not become active")
        for control in WinGetControls(TestWindow) {
            if RegExMatch(control, "i)^(Edit|RichEdit.*)[0-9]+$") && DllCall("IsWindowVisible", "Ptr", ControlGetHwnd(control, TestWindow)) {
                TestEditor := control
                break
            }
        }
        if TestEditor = ""
            throw Error("No visible Notepad editor control")
        SetTestClipboard()
        cases := FormatCases()
        for index in [1, 4, 5, 6, 8, 9, 17, 26] {
            pair := cases[index]
            DesktopCase(pair[1], pair[2])
        }
        DesktopCase("line one`r`nline two", "line one`r`nline two")
        DesktopCase("No text selected", "No text selected", false)
        GuardTestEditor()
        SendMessage(0xB9, 0, 0, TestEditor, TestWindow)
    } catch as err {
        errorText := err.Message " (line " err.Line ")"
    } finally {
        originalRestored := RestoreTestClipboard()
        if !originalRestored
            errorText .= " Original clipboard restore failed."
        try WriteText(ReportPath, '{"passed":' (errorText = "" ? "true" : "false") ',"checks":' DesktopPassed ',"compiled":' (A_IsCompiled ? "true" : "false") ',"session_id":' CurrentSession() ',"admin":' (A_IsAdmin ? "true" : "false") ',"f8_actions":' ActionCount ',"last_action":' JsonValue(LastAction) ',"clipboard_text_and_binary_preserved":' (DesktopPassed > 0 ? "true" : "false") ',"original_clipboard_restored":' (originalRestored ? "true" : "false") ',"error":' JsonValue(errorText) '}')
    }
    if errorText = "" {
        try {
            GuardTestEditor()
            SendEvent("^w")
            Sleep(150)
            if originalWindow && WinExist(originalWindow)
                WinActivate(originalWindow)
        }
    }
    ExitApp(errorText = "" ? 0 : 1)
}

GuardTestEditor() {
    global TestWindow, TestFileName
    if !WinActive(TestWindow) || !InStr(WinGetTitle(TestWindow), TestFileName)
        throw Error("Focus or active tab left the dedicated test document")
}

DesktopCase(input, expected, selectAll := true) {
    global TestWindow, TestEditor, DesktopPassed, ActionCount, LastAction
    GuardTestEditor()
    ControlSetText(input, TestEditor, TestWindow)
    stableInput := 0, setupDeadline := A_TickCount + 3000
    while A_TickCount < setupDeadline {
        stableInput := ControlGetText(TestEditor, TestWindow) == input ? stableInput + 1 : 0
        if stableInput >= 3
            break
        Sleep(100)
    }
    if stableInput < 3
        throw Error("Test fixture text did not settle")
    ControlFocus(TestEditor, TestWindow)
    rect := Buffer(16, 0)
    if !DllCall("GetWindowRect", "Ptr", ControlGetHwnd(TestEditor, TestWindow), "Ptr", rect)
        throw Error("Editor rectangle unavailable")
    GuardTestEditor()
    Click(NumGet(rect, 0, "Int") + 25, NumGet(rect, 4, "Int") + 20)
    Sleep(100)
    SendEvent(selectAll ? "^a" : "^{End}")
    Sleep(120)
    selection := SendMessage(0xB0, 0, 0, TestEditor, TestWindow)
    if selectAll && ((selection >> 16) & 0xFFFF) <= (selection & 0xFFFF)
        throw Error("Ctrl+A did not select the fixture text")
    before := ActionCount
    GuardTestEditor()
    SendTestF8()
    deadline := A_TickCount + 5000
    while ActionCount <= before && A_TickCount < deadline
        Sleep(25)
    if ActionCount <= before
        throw Error("Compiled F8 hotkey did not respond")
    stable := 0, deadline := A_TickCount + 8000
    while A_TickCount < deadline {
        GuardTestEditor()
        actual := ControlGetText(TestEditor, TestWindow)
        stable := actual == expected ? stable + 1 : 0
        if stable >= 2
            break
        Sleep(80)
    }
    if stable < 2
        throw Error("Editor text mismatch in case " (DesktopPassed + 1) "; actual=" actual "; expected=" expected)
    if !(A_Clipboard == "Portable clipboard marker — 中文") || !TestMarkerExists()
        throw Error("Clipboard text or custom binary format changed")
    DesktopPassed += 1
}

SendTestF8() {
    ; Send both native key events atomically. A SendEvent call in this same
    ; process can be interrupted on key-down before it has sent key-up.
    size := A_PtrSize = 8 ? 40 : 28
    keyboardOffset := A_PtrSize = 8 ? 8 : 4
    inputs := Buffer(size * 2, 0)
    NumPut("UInt", 1, inputs, 0)
    NumPut("UShort", 0x77, inputs, keyboardOffset)
    NumPut("UInt", 1, inputs, size)
    NumPut("UShort", 0x77, inputs, size + keyboardOffset)
    NumPut("UInt", 2, inputs, size + keyboardOffset + 4)
    if DllCall("SendInput", "UInt", 2, "Ptr", inputs, "Int", size, "UInt") != 2
        throw Error("Native F8 input was not delivered")
}

SetTestClipboard() {
    A_Clipboard := "Portable clipboard marker — 中文"
    formatId := DllCall("RegisterClipboardFormat", "Str", "YouTubeTitleFixerShare.TestMarker", "UInt")
    if !DllCall("OpenClipboard", "Ptr", A_ScriptHwnd)
        throw Error("Test clipboard unavailable")
    handle := 0
    try {
        handle := DllCall("GlobalAlloc", "UInt", 0x42, "UPtr", 8, "Ptr")
        pointer := DllCall("GlobalLock", "Ptr", handle, "Ptr")
        if !pointer
            throw Error("Test clipboard allocation failed")
        NumPut("UInt", 0x1234ABCD, "UInt", 0x5678EF90, pointer)
        DllCall("GlobalUnlock", "Ptr", handle)
        if !DllCall("SetClipboardData", "UInt", formatId, "Ptr", handle, "Ptr")
            throw Error("Test binary clipboard format unavailable")
        handle := 0
    } finally {
        if handle
            DllCall("GlobalFree", "Ptr", handle)
        DllCall("CloseClipboard")
    }
}

TestMarkerExists() {
    formatId := DllCall("RegisterClipboardFormat", "Str", "YouTubeTitleFixerShare.TestMarker", "UInt")
    if !DllCall("OpenClipboard", "Ptr", A_ScriptHwnd)
        return false
    try {
        handle := DllCall("GetClipboardData", "UInt", formatId, "Ptr")
        if !handle
            return false
        pointer := DllCall("GlobalLock", "Ptr", handle, "Ptr")
        if !pointer
            return false
        result := NumGet(pointer, 0, "UInt") = 0x1234ABCD && NumGet(pointer, 4, "UInt") = 0x5678EF90
        DllCall("GlobalUnlock", "Ptr", handle)
        return result
    } finally {
        DllCall("CloseClipboard")
    }
}

RestoreTestClipboard() {
    global TestOriginalClip
    if !IsObject(TestOriginalClip)
        return true
    try {
        A_Clipboard := TestOriginalClip
        TestOriginalClip := ""
        return true
    }
    return false
}
