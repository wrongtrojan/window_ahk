; WindowManager — app switching, window snapping, file templates and multi-monitor workspaces.
; Config: Config.json next to this script / exe. Settings UI: Ctrl+Alt+,

#Requires AutoHotkey v2.0
#SingleInstance Force
;@Ahk2Exe-SetMainIcon assets\app.ico
;@Ahk2Exe-SetDescription WindowManager

#Include lib\JSON.ahk
#Include lib\Monitor.ahk
#Include lib\Gui.ahk
#Include lib\ConfigStore.ahk
#Include lib\Hotkeys.ahk
#Include lib\WindowActions.ahk
#Include lib\Templates.ahk
#Include lib\Workspace.ahk
#Include lib\Translate.ahk
#Include lib\HelpText.ahk
#Include lib\SettingsUI.ahk

EnablePerMonitorDpi()
; Do not toggle CapsLock around Send — that is what pops the OS caps indicator.
SetStoreCapsLockMode(false)

if !A_IsCompiled && FileExist(A_ScriptDir "\assets\app.ico")
    TraySetIcon(A_ScriptDir "\assets\app.ico")
A_IconTip := "WindowManager"
A_TrayMenu.Insert("1&", "设置…", (*) => ShowSettings(1))
A_TrayMenu.Insert("2&", "工作区编排…", (*) => ShowSettings(3))
A_TrayMenu.Insert("3&", "划词翻译", ToggleTranslateFromTray)
A_TrayMenu.Insert("4&", "帮助", (*) => ShowSettings(5))
A_TrayMenu.Insert("5&")
A_TrayMenu.Default := "设置…"

global GlobalConfig := ""
global capsLayer := false
firstRun := !FileExist(ConfigPath())
LoadConfig()
SyncTranslateTrayCheck()
BindAllConfigHotkeys()
if (firstRun || !GlobalConfig.Settings.FirstRunDone)
    SetTimer(OpenFirstRunSettings, -500)

OpenFirstRunSettings() {
    MarkFirstRunDone()
    ShowSettings(5)
}

CapsNavEnabled() {
    return GlobalConfig.Settings.CapsNav
}

; --- Window ---
!x:: (active := WinExist("A")) ? WinClose(active) : 0
!Up:: WinMaximize("A")
!Down:: CenterWindow("A")
!a:: ToggleAlwaysOnTop("A")
!Left:: CycleSnap("Left")
!Right:: CycleSnap("Right")
!f:: CycleTaskWindows()

; --- System / workspaces ---
!vkC0:: {
    SoundBeep(880, 90)
    Reload()
}
^!vkBC::ShowSettings(1)
^!w::ShowSettings(3)
^+!w::CaptureActiveWindowLayout()
^!x::CloseLastWorkspace()
^!t::ToggleTranslateFromTray()

; --- Caps navigation layer (Settings.CapsNav) ---
#HotIf CapsNavEnabled()
*CapsLock:: {
    global capsLayer
    capsLayer := true
}
*CapsLock up:: {
    global capsLayer
    capsLayer := false
}
+CapsLock::SetCapsLockState !GetKeyState("CapsLock", "T")

#HotIf CapsNavEnabled() && capsLayer
h::SendInput "{Blind}{Left}"
j::SendInput "{Blind}{Down}"
k::SendInput "{Blind}{Up}"
l::SendInput "{Blind}{Right}"
u::SendInput "{Blind}{Backspace}"
o::SendInput "{Blind}{End}"
p::SendInput "{Blind}{Home}"
; Swallow the remaining letters so they never reach the focused text box.
a::
b::
c::
d::
e::
f::
g::
i::
m::
n::
q::
r::
s::
t::
v::
w::
x::
y::
z::return
#HotIf
