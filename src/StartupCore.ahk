#Requires AutoHotkey v2.0

StartupLinkPath() {
    return A_Startup "\YouTubeTitleFixer Shared.lnk"
}

StartupIsEnabled(link := "", target := "") {
    link := link = "" ? StartupLinkPath() : link
    target := target = "" ? A_ScriptFullPath : target
    if !FileExist(link)
        return false
    try {
        FileGetShortcut(link, &foundTarget, , &foundArgs)
        return StrLower(foundTarget) = StrLower(target) && foundArgs = "--startup"
    }
    return false
}

SetStartupLink(enabled, link := "", target := "") {
    link := link = "" ? StartupLinkPath() : link
    target := target = "" ? A_ScriptFullPath : target
    if enabled {
        if !FileExist(target)
            throw Error("程序文件不存在。请先将 ZIP 完整解压到固定文件夹。")
        if FileExist(link) && !StartupIsEnabled(link, target)
            throw Error("其他位置的共享版已设置自动启动。请先在旧版本中取消，再启用当前版本。")
        SplitPath(link, , &linkDir)
        SplitPath(target, , &workingDir)
        DirCreate(linkDir)
        FileCreateShortcut(target, link, workingDir, "--startup", "YouTubeTitleFixer — 登录后自动启用 F8", target)
        if !StartupIsEnabled(link, target)
            throw Error("自动启动项写入后校验失败。")
    } else if FileExist(link) {
        if !StartupIsEnabled(link, target)
            throw Error("此启动项属于另一位置的共享版，未做修改。")
        FileDelete(link)
    }
}

RunStartupChecks(path) {
    checks := 0
    try {
        SplitPath(path, , &directory)
        fixture := directory "\startup-fixture-" A_TickCount
        DirCreate(fixture)
        link := fixture "\YouTubeTitleFixer Shared.lnk"
        if StartupIsEnabled(link)
            throw Error("Fresh startup link unexpectedly exists")
        checks += 1
        SetStartupLink(true, link)
        if !StartupIsEnabled(link)
            throw Error("Startup link validation failed")
        checks += 1
        FileGetShortcut(link, &target, &workingDir, &args)
        if StrLower(target) != StrLower(A_ScriptFullPath) || StrLower(workingDir) != StrLower(A_ScriptDir) || args != "--startup"
            throw Error("Startup shortcut fields are incorrect")
        checks += 1
        SetStartupLink(true, link)
        checks += 1
        rejected := false
        try SetStartupLink(false, link, A_WinDir "\notepad.exe")
        catch
            rejected := true
        if !rejected || !StartupIsEnabled(link)
            throw Error("Different program was allowed to remove this startup link")
        checks += 1
        rejected := false
        try SetStartupLink(true, link, A_WinDir "\notepad.exe")
        catch
            rejected := true
        if !rejected || !StartupIsEnabled(link)
            throw Error("Existing startup link could be overwritten by another copy")
        checks += 1
        SetStartupLink(false, link)
        if FileExist(link)
            throw Error("Disable did not remove own startup shortcut")
        checks += 1
        SetStartupLink(false, link)
        checks += 1
        DirDelete(fixture)
        WriteText(path, '{"passed":true,"checks":' checks ',"compiled":' (A_IsCompiled ? "true" : "false") ',"admin":' (A_IsAdmin ? "true" : "false") ',"actual_startup_folder_unchanged":true}')
        return 0
    } catch as err {
        try WriteText(path, '{"passed":false,"checks":' checks ',"error":' JsonValue(err.Message) ',"line":' err.Line '}')
        return 1
    }
}
