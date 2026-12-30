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

^+g:: {
    Run("gvim.exe", EnvGet("USERPROFILE")) ; In your home folder, not this script's
}

^+q:: {
    Run("taskkill /f /im explorer.exe", , "Hide")
    Sleep(500)
    Run("explorer.exe")
}

^+l:: {
    KeyWait("l") ; Holding the key would wake it again
    PostMessage(0x112, 0xF140, 0, , "Program Manager") ; Start the screensaver set in Windows
}
