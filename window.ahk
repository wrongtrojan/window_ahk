; =================================================================
; Module: Window & Application Management Extension (External Config)
; Environment: AutoHotkey v2.0
; Description: Handles app switching, snapping, and templates with JSON support.
; =================================================================

#Include lib\JSON.ahk
#Include lib\Monitor.ahk
#Include lib\Workspace.ahk

EnablePerMonitorDpi()
; Do not toggle CapsLock around Send — that is what pops the OS caps indicator.
SetStoreCapsLockMode(false)

; --- Default Configuration (Fallback if JSON is missing) ---
global GlobalConfig := {
    Apps: [
        { Key: "!t", ID: "ahk_class CASCADIA_HOSTING_WINDOW_CLASS", Path: "wt.exe" },
    ],
    Templates: [
        { Key: "^!m", Ext: ".md",  Tpl: "# {{Name}}`n`nCreated: {{Time}}`n`n" },
        { Key: "^!c", Ext: ".cpp", Tpl: "#include <iostream>`n`nint main() {`n    std::cout << `"Hello World`" << std::endl;`n    return 0;`n}" },
        { Key: "^!p", Ext: ".py",  Tpl: "import os`n`ndef main():`n    print(`"Hello World`")`n`nif __name__ == '__main__':`n    main()" },
        { Key: "^!k", Ext: ".ahk", Tpl: "; AutoHotkey v2 Script`n`n!j::MsgBox(`"Hello`")" }
    ],
    Settings: {
        SwitchThreshold: 800,
        SnapRatios: [0.618, 0.50, 0.382],
        CenterRatio: 0.7
    },
    Workspaces: []
}

/**
 * Loads configuration and converts Map to Object for property access compatibility.
 */
LoadExternalConfig() {
    configPath := A_ScriptDir . "\Config.json"
    
    if !FileExist(configPath) {
        try {
            FileAppend(JSON.stringify(GlobalConfig, "  "), configPath, "UTF-8")
        }
    } else {
        try {
            fileContent := FileRead(configPath, "UTF-8")
            if (Trim(fileContent) == "") 
                return

            ; Parse JSON into a Map (default behavior of thqby's library)
            externalData := JSON.parse(fileContent)
            
            ; JSON.parse returns nested Maps. Workspaces contain arrays of maps,
            ; so convert the whole tree before property access.
            if externalData.Has("Settings") {
                for k, v in externalData["Settings"]
                    GlobalConfig.Settings.%k% := MapToObj(v)
            }
            if externalData.Has("Apps")
                GlobalConfig.Apps := MapToObj(externalData["Apps"])
            if externalData.Has("Templates")
                GlobalConfig.Templates := MapToObj(externalData["Templates"])
            if externalData.Has("Workspaces")
                GlobalConfig.Workspaces := MapToObj(externalData["Workspaces"])
        } catch Any as e {
            MsgBox("Config Load Error: " . e.Message, "Error", 16)
        }
    }
}


/**
 * Main Initialization logic: Loads config and binds hotkeys dynamically.
 */
InitWindowExtensions() {
    LoadExternalConfig()

    ; Bind Application Hotkeys
    for app in GlobalConfig.Apps {
        ( (a) => Hotkey(a.Key, (k) => GetKeyState("n", "P") ? RunNewInstance(a.Path) : SmartActivate(a.ID, a.Path)) )(app)
    }

    ; Bind Template Hotkeys
    for tpl in GlobalConfig.Templates {
        ( (t) => Hotkey(t.Key, (k) => NewFileFromExplorer(t.Ext, t.Tpl)) )(tpl)
    }

    ; Bind Workspace Hotkeys
    for ws in GlobalConfig.Workspaces {
        if ws.HasProp("Key") && ws.HasProp("Windows")
            ( (w) => Hotkey(w.Key, (k) => ToggleWorkspace(w)) )(ws)
    }
}

MapToObj(value) {
    if (value is Map) {
        obj := {}
        for k, v in value
            obj.%k% := MapToObj(v)
        return obj
    }
    if (value is Array) {
        arr := []
        for item in value
            arr.Push(MapToObj(item))
        return arr
    }
    return value
}

; Execute Startup Initialization
InitWindowExtensions()

global capsLayer := false

; --- Global Interaction Layer ---
#HotIf ; Reset conditions
!x:: (active := WinExist("A")) ? WinClose(active) : 0
!Up:: WinMaximize("A")
!Down:: CenterWindow("A")
!a:: ToggleAlwaysOnTop("A")
!Left:: CycleSnap("Left")
!Right:: CycleSnap("Right")
!vkC0:: {
    SoundBeep(880, 90)
    Reload()
}
^+!w::CaptureActiveWindowLayout()
^!x::CloseLastWorkspace()
*CapsLock:: {
    global capsLayer
    capsLayer := true
}
*CapsLock up:: {
    global capsLayer
    capsLayer := false
}
+CapsLock::SetCapsLockState !GetKeyState("CapsLock", "T")
#HotIf capsLayer
h::SendInput "{Blind}{Left}"
j::SendInput "{Blind}{Down}"
k::SendInput "{Blind}{Up}"
l::SendInput "{Blind}{Right}"
u::SendInput "{Blind}{Backspace}"
; i::SendInput "{Blind}{Enter}"
o::SendInput "{Blind}{End}"
p::SendInput "{Blind}{Home}"
a::return
b::return
c::return
d::return
e::return
f::return
g::return
i::return
m::return
n::return
q::return
r::return
s::return
t::return
v::return
w::return
x::return
y::return
z::return
#HotIf

global lastSwitchTime := 0
global switchIndex := 1
!f:: CycleTaskWindows()
#HotIf

; --- Business Logic Layer ---

CycleTaskWindows() {
    global lastSwitchTime, switchIndex
    currentTime := A_TickCount
    
    if (currentTime - lastSwitchTime > GlobalConfig.Settings.SwitchThreshold)
        switchIndex := 1

    validWindows := GetSwitchableWindows()
    if (validWindows.Length == 0)
        return

    activeHWnd := WinExist("A")
    if (switchIndex > validWindows.Length)
        switchIndex := 1

    targetHwnd := validWindows[switchIndex]

    if (targetHwnd == activeHWnd && validWindows.Length > 1) {
        switchIndex := Mod(switchIndex, validWindows.Length) + 1
        targetHwnd := validWindows[switchIndex]
    }

    try {
        if WinGetMinMax(targetHwnd) == -1
            WinRestore(targetHwnd)
        WinActivate(targetHwnd)
        switchIndex := Mod(switchIndex, validWindows.Length) + 1
        lastSwitchTime := currentTime
    }
}

SmartActivate(TargetIdentifier, PathOrEXE := "") {
    static LastIDMap := Map()
    if !LastIDMap.Has(TargetIdentifier)
        LastIDMap[TargetIdentifier] := 0

    try {
        fullList := WinGetList(TargetIdentifier)
        
        if (fullList.Length == 0) {
            if (PathOrEXE == "") 
                throw Error("No path provided for activation.")
            return RunNewInstance(PathOrEXE)
        }
        activeID := WinExist("A")

        isCurrentInGroup := false
        for id in fullList {
            if (id == activeID) {
                isCurrentInGroup := true
                break
            }
        }

        if (isCurrentInGroup) {
            isTopmost := WinGetExStyle(activeID) & 0x8
            if (isTopmost) {
                if (fullList.Length > 1) {
                    nextIndex := 1
                    for index, id in fullList {
                        if (id == activeID) {
                            nextIndex := Mod(index, fullList.Length) + 1
                            break
                        }
                    }
                    targetID := fullList[nextIndex]
                    if WinGetMinMax(targetID) == -1 
                        WinRestore(targetID)
                    WinActivate(targetID)
                    LastIDMap[TargetIdentifier] := targetID
                } else {
                    ToolTip("📍 Only one window exists and is pinned")
                    SetTimer () => ToolTip(), -1000
                }
            } else {
                WinMinimize(activeID)
                return 
            }
        } else {
            nextIndex := 1
            for index, id in fullList {
                if (id == LastIDMap[TargetIdentifier]) {
                    nextIndex := Mod(index, fullList.Length) + 1
                    break
                }
            }
            targetID := fullList[nextIndex]
            if WinGetMinMax(targetID) == -1 
                WinRestore(targetID)
            WinActivate(targetID)
            LastIDMap[TargetIdentifier] := targetID
        }
    } catch Any as e {
        NotifyError("Operation Failed: " e.Message)
    }
}

CycleSnap(Side) {
    static POS_MAP := Map("Left", 0, "Right", 0)
    if !(hwnd := WinExist("A"))
        return

    POS_MAP[Side] := Mod(POS_MAP[Side], GlobalConfig.Settings.SnapRatios.Length) + 1
    ratio := GlobalConfig.Settings.SnapRatios[POS_MAP[Side]]

    area := GetWorkAreaForWindow(hwnd)
    if !IsObject(area)
        return

    targetW := (area.R - area.L) * ratio
    targetH := area.B - area.T
    targetX := (Side == "Left") ? area.L : area.R - targetW

    MoveWindowIgnoreBorders(hwnd, targetX, area.T, targetW, targetH)
}

CenterWindow(winTitle) {
    if !(hwnd := WinExist(winTitle))
        return

    area := GetWorkAreaForWindow(hwnd)
    if !IsObject(area)
        return
    ratio := GlobalConfig.Settings.CenterRatio

    targetW := (area.R - area.L) * ratio
    targetH := (area.B - area.T) * ratio
    targetX := area.L + (area.R - area.L - targetW) / 2
    targetY := area.T + (area.B - area.T - targetH) / 2

    MoveWindowIgnoreBorders(hwnd, targetX, targetY, targetW, targetH)
}

NewFileFromExplorer(Extension, TemplateContent := "") {
    try {
        shellApp := ComObject("Shell.Application")
        activeHwnd := WinExist("A")
        targetPath := ""
        
        for window in shellApp.Windows {
            if (window.HWND == activeHwnd) {
                targetPath := window.Document.Folder.Self.Path
                break
            }
        }

        if (targetPath == "") {
            MsgBox("Use this function within a valid File Explorer window.", "Notice")
            return
        }

        userInput := InputBox("Enter filename (without extension):", "New " Extension, "w300 h130")
        if (userInput.Result == "Cancel") 
            return
        
        fileName := (userInput.Value == "") ? "NewFile" : userInput.Value
        if (fileName ~= '[\\/:*?"<>|]') {
            MsgBox("Invalid characters in filename!", "Error")
            return
        }

        fullPath := targetPath . "\" . fileName . Extension
        if FileExist(fullPath) {
            MsgBox("File already exists!", "Warning")
            return
        }

        content := StrReplace(TemplateContent, "{{Name}}", fileName)
        content := StrReplace(content, "{{Time}}", FormatTime(, "yyyy-MM-dd HH:mm"))

        FileAppend(content, fullPath, "UTF-8")
        try {
            Run('code -r "' . fullPath . '"')
        } catch {
            Run('"' . fullPath . '"')
        }
    } catch Any as e {
        NotifyError("New File Failed: " e.Message)
    }
}

ToggleAlwaysOnTop(winTitle) {
    if !(hwnd := WinExist(winTitle))
        return
    WinSetAlwaysOnTop(-1, hwnd)
    isTop := WinGetExStyle(hwnd) & 0x8
    ToolTip(isTop ? "📌 Window Pinned" : "🔓 Pinned Cancelled")
    SetTimer () => ToolTip(), -1500
}

; --- System Call Layer ---

GetSwitchableWindows() {
    allWindows := WinGetList()
    validWindows := []
    for hwnd in allWindows {
        style := WinGetStyle(hwnd)
        exStyle := WinGetExStyle(hwnd)
        title := WinGetTitle(hwnd)
        if (title != "" && (style & 0x10000000) && !(exStyle & 0x80) && WinGetMinMax(hwnd) != -1) {
            if !(title ~= "Program Manager|Taskbar|SearchHost")
                validWindows.Push(hwnd)
        }
    }
    return validWindows
}

RunNewInstance(Path) {
    try {
        Run('"' Path '"')
    } catch Any as e {
        NotifyError("Launch Failed: " e.Message)
    }
}

NotifyError(msg) {
    ToolTip("Error: " msg)
    SetTimer () => ToolTip(), -3000
}