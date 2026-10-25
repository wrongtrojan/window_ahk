; Config-driven workspaces: reuse or launch apps, then place them on named monitors.

global WorkspaceBusy := false
; Key -> { Name, Hwnds, Hidden } for workspaces opened in this session.
global WorkspaceStates := Map()
global LastWorkspaceKey := ""

; Same hotkey: open/arrange when hidden or not yet opened, minimize all when shown.
ToggleWorkspace(ws) {
    global WorkspaceStates
    key := ws.Key
    if WorkspaceStates.Has(key) {
        state := WorkspaceStates[key]
        live := LiveWorkspaceWindows(state)
        if (!state.Hidden && live.Length > 0 && AnyWindowShown(live)) {
            for hwnd in live
                try WinMinimize(hwnd)
            state.Hidden := true
            Tip("工作区 " state.Name " 已隐藏")
            return
        }
    }
    ActivateWorkspace(ws)
}

CloseLastWorkspace() {
    global WorkspaceStates, LastWorkspaceKey
    if (LastWorkspaceKey = "" || !WorkspaceStates.Has(LastWorkspaceKey)) {
        Tip("没有可关闭的工作区")
        return
    }
    state := WorkspaceStates[LastWorkspaceKey]
    launched := state.HasProp("Launched") ? state.Launched : Map()
    reused := []
    for hwnd in LiveWorkspaceWindows(state) {
        if launched.Has(hwnd) {
            try WinClose(hwnd)
        } else {
            reused.Push(hwnd)
        }
    }
    if (reused.Length > 0) {
        answer := MsgBox(
            "工作区 " state.Name " 中有 " reused.Length " 个窗口在打开工作区之前就已存在。`n`n"
            "是 = 一并关闭    否 = 只最小化    取消 = 保留",
            "关闭工作区", "YesNoCancel Icon? 0x40000")
        for hwnd in reused {
            if (answer = "Yes") {
                try WinClose(hwnd)
            } else if (answer = "No") {
                try WinMinimize(hwnd)
            }
        }
    }
    WorkspaceStates.Delete(LastWorkspaceKey)
    LastWorkspaceKey := ""
    Tip("工作区 " state.Name " 已关闭")
}

LiveWorkspaceWindows(state) {
    live := []
    for hwnd in state.Hwnds
        if WinExist("ahk_id " hwnd)
            live.Push(hwnd)
    return live
}

AnyWindowShown(hwnds) {
    for hwnd in hwnds {
        try {
            if WinGetMinMax(hwnd) != -1
                return true
        }
    }
    return false
}

ActivateWorkspace(ws) {
    global WorkspaceBusy
    if WorkspaceBusy {
        Tip("工作区正在摆放中", 1000)
        return
    }
    if !ws.HasProp("Windows") || !(ws.Windows is Array) || ws.Windows.Length = 0 {
        NotifyError("工作区没有窗口")
        return
    }

    WorkspaceBusy := true
    try {
        name := ws.HasProp("Name") ? String(ws.Name) : "Workspace"
        timeout := ws.HasProp("Timeout") ? Number(ws.Timeout) : 15000
        jobs := []
        used := Map()

        for entry in ws.Windows {
            job := { Entry: entry, Hwnd: 0, Launched: false, Done: false, Failed: false }
            if !entry.HasProp("ID") || entry.ID = "" {
                job.Failed := true
                job.Done := true
            } else {
                hwnd := FindUnusedWindow(entry.ID, used)
                if hwnd {
                    job.Hwnd := hwnd
                    used[hwnd] := true
                } else if entry.HasProp("Path") && entry.Path != "" {
                    try {
                        LaunchWorkspaceApp(entry)
                        job.Launched := true
                    } catch Any as e {
                        job.Failed := true
                        job.Done := true
                    }
                } else {
                    job.Failed := true
                    job.Done := true
                }
            }
            jobs.Push(job)
        }

        ctx := {
            Jobs: jobs,
            Used: used,
            Start: A_TickCount,
            Timeout: timeout,
            Name: name,
            Ws: ws,
            Armed: false,
            Finished: false,
            Tick: ""
        }
        ctx.Tick := (*) => WorkspacePoll(ctx)
        WorkspacePoll(ctx)
        if !ctx.Finished {
            ctx.Armed := true
            SetTimer(ctx.Tick, 200)
        }
    } catch Any as e {
        WorkspaceBusy := false
        NotifyError("工作区失败: " e.Message)
    }
}

WorkspacePoll(ctx) {
    global WorkspaceBusy
    if ctx.Finished
        return
    try {
        pending := 0
        for job in ctx.Jobs {
            if job.Done
                continue
            if !job.Hwnd {
                hwnd := FindUnusedWindow(job.Entry.ID, ctx.Used)
                if hwnd {
                    job.Hwnd := hwnd
                    ctx.Used[hwnd] := true
                } else if (A_TickCount - ctx.Start > ctx.Timeout) {
                    job.Failed := true
                    job.Done := true
                    continue
                } else {
                    pending++
                    continue
                }
            }
            if job.Hwnd {
                if IsWindowElevated(job.Hwnd) {
                    job.Failed := true
                    job.Elevated := true
                } else {
                    try {
                        PlaceWorkspaceWindow(job.Hwnd, job.Entry)
                        Sleep(40)
                    } catch
                        job.Failed := true
                }
                job.Done := true
            }
        }

        done := 0
        for job in ctx.Jobs
            if job.Done
                done++
        ToolTip("工作区 " ctx.Name ": " done "/" ctx.Jobs.Length)

        if (pending > 0)
            return

        ctx.Finished := true
        if ctx.Armed
            SetTimer(ctx.Tick, 0)
        WorkspaceBusy := false

        global WorkspaceStates, LastWorkspaceKey
        hwnds := []
        launched := Map()
        for job in ctx.Jobs {
            if !job.Hwnd
                continue
            hwnds.Push(job.Hwnd)
            if job.Launched
                launched[job.Hwnd] := true
        }
        WorkspaceStates[ctx.Ws.Key] := { Name: ctx.Name, Hwnds: hwnds, Launched: launched, Hidden: false }
        LastWorkspaceKey := ctx.Ws.Key

        focus := ctx.Ws.HasProp("Focus") ? Number(ctx.Ws.Focus) : 0
        if (focus >= 1 && focus <= ctx.Jobs.Length && ctx.Jobs[focus].Hwnd)
            try WinActivate(ctx.Jobs[focus].Hwnd)

        failed := ""
        for job in ctx.Jobs {
            if !job.Failed
                continue
            id := job.Entry.HasProp("ID") ? job.Entry.ID : "?"
            if job.HasProp("Elevated")
                id .= " (管理员窗口，无法移动)"
            failed .= (failed = "" ? "" : ", ") . id
        }
        if (failed != "")
            Tip("工作区 " ctx.Name " 部分失败: " failed, 2500)
        else
            Tip("工作区 " ctx.Name " 已就绪", 2500)
    } catch Any as e {
        ctx.Finished := true
        if ctx.Armed
            try SetTimer(ctx.Tick, 0)
        WorkspaceBusy := false
        NotifyError("工作区失败: " e.Message)
    }
}

LaunchWorkspaceApp(entry) {
    args := entry.HasProp("Args") ? String(entry.Args) : ""
    if (args != "")
        Run('"' entry.Path '" ' args)
    else
        Run('"' entry.Path '"')
}

FindUnusedWindow(winTitle, used) {
    try
        list := WinGetList(winTitle)
    catch
        return 0
    for hwnd in list {
        if used.Has(hwnd)
            continue
        if IsManageableWindow(hwnd)
            return hwnd
    }
    return 0
}

IsManageableWindow(hwnd) {
    try {
        if !DllCall("IsWindowVisible", "ptr", hwnd, "int")
            return false
        cloaked := Buffer(4, 0)
        hr := DllCall("dwmapi\DwmGetWindowAttribute", "ptr", hwnd, "uint", 14, "ptr", cloaked, "uint", 4, "int")
        if (hr = 0 && NumGet(cloaked, 0, "int"))
            return false
        ex := WinGetExStyle(hwnd)
        if (ex & 0x80) ; WS_EX_TOOLWINDOW
            return false
        if (WinGetClass(hwnd) ~= "^(Progman|WorkerW|Shell_TrayWnd|Shell_SecondaryTrayWnd)$")
            return false
        return WinGetTitle(hwnd) != ""
    } catch {
        return false
    }
}

PlaceWorkspaceWindow(hwnd, entry) {
    state := entry.HasProp("State") ? StrLower(String(entry.State)) : "normal"
    spec := entry.HasProp("Monitor") ? entry.Monitor : "primary"
    mon := ResolveMonitor(spec)
    if !IsObject(mon)
        return

    if (state = "max") {
        MaximizeOnMonitor(hwnd, mon)
        return
    }
    if (state = "min") {
        areaW := mon.R - mon.L
        areaH := mon.B - mon.T
        MoveWindowIgnoreBorders(hwnd, mon.L, mon.T, areaW * 0.5, areaH * 0.5, mon)
        WinMinimize(hwnd)
        return
    }

    rect := [0, 0, 1, 1]
    if entry.HasProp("Rect") && (entry.Rect is Array) && entry.Rect.Length >= 4
        rect := entry.Rect
    MoveWindowToWorkAreaRect(hwnd, mon, rect)
}

; Returns a workspace window entry object, or "" on failure.
CaptureEntryFromHwnd(hwnd) {
    if !hwnd
        return ""
    try {
        if (WinGetMinMax(hwnd) = -1) {
            Tip("请先还原窗口再采集")
            return ""
        }
        exe := WinGetProcessName(hwnd)
        title := WinGetTitle(hwnd)
        idPath := InferWindowIdAndPath(exe, title)
        if (idPath.Path = "") {
            try idPath.Path := WinGetProcessPath(hwnd)
        }
        mon := GetWorkAreaForWindow(hwnd)
        if !IsObject(mon)
            return ""
        monitorName := DescribeMonitor(mon)
        entry := { ID: idPath.ID, Path: idPath.Path, Monitor: monitorName }
        if IsWindowElevated(hwnd)
            entry._Elevated := true
        if (WinGetMinMax(hwnd) = 1) {
            entry.State := "max"
            return entry
        }
        bounds := GetVisibleBounds(hwnd)
        areaW := mon.R - mon.L
        areaH := mon.B - mon.T
        if (areaW <= 0 || areaH <= 0)
            return ""
        ; Round(x, n) returns a String in AHK v2; +0 keeps Config numeric.
        entry.Rect := [
            Round((bounds.L - mon.L) / areaW, 3) + 0,
            Round((bounds.T - mon.T) / areaH, 3) + 0,
            Round((bounds.R - bounds.L) / areaW, 3) + 0,
            Round((bounds.B - bounds.T) / areaH, 3) + 0
        ]
        return entry
    } catch {
        return ""
    }
}

; True when the window's process runs elevated while this script does not (UIPI blocks moves).
IsWindowElevated(hwnd) {
    if A_IsAdmin
        return false
    try {
        pid := WinGetPID(hwnd)
        ; PROCESS_QUERY_LIMITED_INFORMATION
        hProc := DllCall("OpenProcess", "uint", 0x1000, "int", 0, "uint", pid, "ptr")
        if !hProc
            return true
        hToken := 0
        ok := DllCall("advapi32\OpenProcessToken", "ptr", hProc, "uint", 0x0008, "ptr*", &hToken)
        DllCall("CloseHandle", "ptr", hProc)
        if !ok
            return true
        elev := Buffer(4, 0)
        ; TokenElevation = 20
        got := DllCall("advapi32\GetTokenInformation", "ptr", hToken, "int", 20, "ptr", elev, "uint", 4, "uint*", &ret := 0)
        DllCall("CloseHandle", "ptr", hToken)
        return got && NumGet(elev, 0, "uint") != 0
    } catch {
        return false
    }
}

InferWindowIdAndPath(exe, title) {
    if RegExMatch(title, " - (.+?) - Obsidian", &m) {
        vault := m[1]
        return {
            ID: "- " vault " - Obsidian ahk_exe Obsidian.exe",
            Path: "obsidian://open?vault=" vault
        }
    }
    return { ID: "ahk_exe " exe, Path: "" }
}

WorkspaceEntryToJsonLine(entry) {
    return JSON.stringify(WindowEntryToMap(entry), 0, "")
}

CaptureActiveWindowLayout() {
    hwnd := WinExist("A")
    if !hwnd {
        NotifyError("没有活动窗口")
        return
    }
    entry := CaptureEntryFromHwnd(hwnd)
    if !IsObject(entry) {
        NotifyError("无法采集该窗口")
        return
    }
    line := WorkspaceEntryToJsonLine(entry)
    A_Clipboard := line
    Tip("已复制: " line, 2500)
}
