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
            ToolTip("Workspace " state.Name " hidden")
            SetTimer(() => ToolTip(), -1500)
            return
        }
    }
    ActivateWorkspace(ws)
}

CloseLastWorkspace() {
    global WorkspaceStates, LastWorkspaceKey
    if (LastWorkspaceKey = "" || !WorkspaceStates.Has(LastWorkspaceKey)) {
        ToolTip("No workspace to close")
        SetTimer(() => ToolTip(), -1500)
        return
    }
    state := WorkspaceStates[LastWorkspaceKey]
    for hwnd in LiveWorkspaceWindows(state)
        try WinClose(hwnd)
    WorkspaceStates.Delete(LastWorkspaceKey)
    LastWorkspaceKey := ""
    ToolTip("Workspace " state.Name " closed")
    SetTimer(() => ToolTip(), -1500)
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
        ToolTip("Workspace is already running")
        SetTimer(() => ToolTip(), -1000)
        return
    }
    if !ws.HasProp("Windows") || !(ws.Windows is Array) || ws.Windows.Length = 0 {
        NotifyError("Workspace has no Windows")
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
        NotifyError("Workspace Failed: " e.Message)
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
                try PlaceWorkspaceWindow(job.Hwnd, job.Entry)
                catch
                    job.Failed := true
                job.Done := true
            }
        }

        done := 0
        for job in ctx.Jobs
            if job.Done
                done++
        ToolTip("Workspace " ctx.Name ": " done "/" ctx.Jobs.Length)

        if (pending > 0)
            return

        ctx.Finished := true
        if ctx.Armed
            SetTimer(ctx.Tick, 0)
        WorkspaceBusy := false

        global WorkspaceStates, LastWorkspaceKey
        hwnds := []
        for job in ctx.Jobs
            if job.Hwnd
                hwnds.Push(job.Hwnd)
        WorkspaceStates[ctx.Ws.Key] := { Name: ctx.Name, Hwnds: hwnds, Hidden: false }
        LastWorkspaceKey := ctx.Ws.Key

        focus := ctx.Ws.HasProp("Focus") ? Number(ctx.Ws.Focus) : 0
        if (focus >= 1 && focus <= ctx.Jobs.Length && ctx.Jobs[focus].Hwnd)
            try WinActivate(ctx.Jobs[focus].Hwnd)

        failed := ""
        for job in ctx.Jobs {
            if !job.Failed
                continue
            id := job.Entry.HasProp("ID") ? job.Entry.ID : "?"
            failed .= (failed = "" ? "" : ", ") . id
        }
        if (failed != "")
            ToolTip("Workspace " ctx.Name " failed: " failed)
        else
            ToolTip("Workspace " ctx.Name " ready")
        SetTimer(() => ToolTip(), -2500)
    } catch Any as e {
        ctx.Finished := true
        if ctx.Armed
            try SetTimer(ctx.Tick, 0)
        WorkspaceBusy := false
        NotifyError("Workspace Failed: " e.Message)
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

    if (state = "max" || state = "min") {
        ; Land on the target monitor before changing show state.
        MoveWindowIgnoreBorders(hwnd, mon.L, mon.T, (mon.R - mon.L) * 0.5, (mon.B - mon.T) * 0.5)
        if (state = "max")
            WinMaximize(hwnd)
        else
            WinMinimize(hwnd)
        return
    }

    rect := [0, 0, 1, 1]
    if entry.HasProp("Rect") && (entry.Rect is Array) && entry.Rect.Length >= 4
        rect := entry.Rect
    areaW := mon.R - mon.L
    areaH := mon.B - mon.T
    MoveWindowIgnoreBorders(hwnd,
        mon.L + areaW * rect[1],
        mon.T + areaH * rect[2],
        areaW * rect[3],
        areaH * rect[4])
}

CaptureActiveWindowLayout() {
    hwnd := WinExist("A")
    if !hwnd {
        NotifyError("No active window")
        return
    }
    try {
        exe := WinGetProcessName(hwnd)
        mon := GetWorkAreaForWindow(hwnd)
        monitorName := DescribeMonitor(mon)
        if (WinGetMinMax(hwnd) = 1) {
            line := Format('{{ "ID": "ahk_exe {1}", "Path": "", "Monitor": "{2}", "State": "max" }}', exe, monitorName)
        } else if (WinGetMinMax(hwnd) = -1) {
            ToolTip("Restore the window before capturing")
            SetTimer(() => ToolTip(), -1500)
            return
        } else {
            bounds := GetVisibleBounds(hwnd)
            areaW := mon.R - mon.L
            areaH := mon.B - mon.T
            if (areaW <= 0 || areaH <= 0) {
                NotifyError("Monitor work area is empty")
                return
            }
            rx := Round((bounds.L - mon.L) / areaW, 3)
            ry := Round((bounds.T - mon.T) / areaH, 3)
            rw := Round((bounds.R - bounds.L) / areaW, 3)
            rh := Round((bounds.B - bounds.T) / areaH, 3)
            line := Format('{{ "ID": "ahk_exe {1}", "Path": "", "Monitor": "{2}", "Rect": [{3}, {4}, {5}, {6}] }}', exe, monitorName, rx, ry, rw, rh)
        }
        A_Clipboard := line
        ToolTip("Copied: " line)
        SetTimer(() => ToolTip(), -2500)
    } catch Any as e {
        NotifyError("Capture Failed: " e.Message)
    }
}

GetVisibleBounds(hwnd) {
    rect := Buffer(16, 0)
    hr := DllCall("dwmapi\DwmGetWindowAttribute", "ptr", hwnd, "uint", 9, "ptr", rect, "uint", 16, "int")
    if (hr = 0) {
        return {
            L: NumGet(rect, 0, "int"),
            T: NumGet(rect, 4, "int"),
            R: NumGet(rect, 8, "int"),
            B: NumGet(rect, 12, "int")
        }
    }
    WinGetPos(&x, &y, &w, &h, hwnd)
    return {L: x, T: y, R: x + w, B: y + h}
}
