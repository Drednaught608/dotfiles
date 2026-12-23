#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon

; Start with Windows: the first time this runs, it adds a shortcut to itself in the Startup folder
startup := A_Startup "\Shortcuts.lnk"
if !FileExist(startup)
    FileCreateShortcut(A_ScriptFullPath, startup, A_ScriptDir)

^+t:: {
    Run("wt.exe")
}

^+q:: {
    Run("taskkill /f /im explorer.exe", , "Hide")
    Sleep(500)
    Run("explorer.exe")
}

