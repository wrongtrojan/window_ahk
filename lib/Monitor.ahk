; Per-monitor work area, semantic monitor names, and border-aware moves.
; Coordinates are physical pixels after per-monitor v2 DPI awareness is enabled.

EnablePerMonitorDpi() {
    ; DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2 = -4
    static ctx := -4
    try DllCall("SetProcessDpiAwarenessContext", "ptr", ctx, "int")
    try DllCall("SetThreadDpiAwarenessContext", "ptr", ctx, "ptr")
    CoordMode "Pixel", "Screen"
}

EnumMonitorsSorted() {
    global MonitorEnumBuffer := []
    cb := CallbackCreate(MonitorEnumProc, , 4)
    DllCall("EnumDisplayMonitors", "ptr", 0, "ptr", 0, "ptr", cb, "ptr", 0)
    CallbackFree(cb)
    return SortMonitorsByOrigin(MonitorEnumBuffer)
}

MonitorEnumProc(hMon, hdc, lprc, data) {
    global MonitorEnumBuffer
    info := ReadMonitorInfo(hMon)
    if IsObject(info)
        MonitorEnumBuffer.Push(info)
    return true
}

ReadMonitorInfo(hMon) {
    if !hMon
        return ""
    ; MONITORINFO: cbSize, rcMonitor, rcWork, dwFlags = 40 bytes
    mi := Buffer(40, 0)
    NumPut("uint", 40, mi, 0)
    if !DllCall("GetMonitorInfoW", "ptr", hMon, "ptr", mi)
        return ""
    return {
        HMon: hMon,
        ML: NumGet(mi, 4, "int"),
        MT: NumGet(mi, 8, "int"),
        MR: NumGet(mi, 12, "int"),
        MB: NumGet(mi, 16, "int"),
        L: NumGet(mi, 20, "int"),
        T: NumGet(mi, 24, "int"),
        R: NumGet(mi, 28, "int"),
        B: NumGet(mi, 32, "int"),
        Primary: (NumGet(mi, 36, "uint") & 1) != 0
    }
}

SortMonitorsByOrigin(list) {
    n := list.Length
    loop n {
        i := A_Index
        loop n - i {
            j := i + A_Index
            if (list[j].ML < list[j - 1].ML) || (list[j].ML = list[j - 1].ML && list[j].MT < list[j - 1].MT) {
                tmp := list[j - 1]
                list[j - 1] := list[j]
                list[j] := tmp
            }
        }
    }
    return list
}

GetWorkAreaForWindow(hwnd) {
    hMon := DllCall("MonitorFromWindow", "ptr", hwnd, "uint", 2, "ptr") ; MONITOR_DEFAULTTONEAREST
    info := ReadMonitorInfo(hMon)
    if IsObject(info)
        return info
    return ResolveMonitor("primary")
}

; primary | left | right | 1-based index after sorting left-to-right.
; Missing monitors fall back to the primary.
ResolveMonitor(spec) {
    monitors := EnumMonitorsSorted()
    if (monitors.Length = 0)
        return ""

    primary := monitors[1]
    for m in monitors {
        if m.Primary {
            primary := m
            break
        }
    }

    name := StrLower(Trim(String(spec)))
    if (name = "" || name = "primary")
        return primary
    if (name = "left")
        return monitors[1]
    if (name = "right")
        return monitors[monitors.Length]
    if IsInteger(name) {
        n := Integer(name)
        if (n >= 1 && n <= monitors.Length)
            return monitors[n]
    }
    return primary
}

; Name a monitor the way Workspace config expects it.
DescribeMonitor(mon) {
    if !IsObject(mon)
        return "primary"
    monitors := EnumMonitorsSorted()
    if (monitors.Length = 0)
        return "primary"
    if mon.Primary
        return "primary"
    if (monitors.Length > 1 && mon.HMon = monitors[1].HMon)
        return "left"
    if (monitors.Length > 1 && mon.HMon = monitors[monitors.Length].HMon)
        return "right"
    for i, m in monitors {
        if (m.HMon = mon.HMon)
            return String(i)
    }
    return "primary"
}

; Visible window bounds (DWM extended frame), excluding the invisible resize border.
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

GetFrameInsets(hwnd) {
    rect := Buffer(16, 0)
    hr := DllCall("dwmapi\DwmGetWindowAttribute", "ptr", hwnd, "uint", 9, "ptr", rect, "uint", 16, "int")
    WinGetPos(&wx, &wy, &ww, &wh, hwnd)
    if (hr != 0 || ww <= 0 || wh <= 0)
        return {L: 0, T: 0, R: 0, B: 0}
    frameL := NumGet(rect, 0, "int")
    frameT := NumGet(rect, 4, "int")
    frameR := NumGet(rect, 8, "int")
    frameB := NumGet(rect, 12, "int")
    return {
        L: frameL - wx,
        T: frameT - wy,
        R: (wx + ww) - frameR,
        B: (wy + wh) - frameB
    }
}

; x,y,w,h are the desired visible bounds (work-area pixels), not the Win32 window rect.
; targetMon: when set, extra passes + center check so the window lands on that monitor after DPI change.
MoveWindowIgnoreBorders(hwnd, x, y, w, h, targetMon := "") {
    if !IsNumber(hwnd)
        hwnd := WinExist(hwnd)
    if !hwnd
        return
    try {
        if WinGetMinMax(hwnd) != 0
            WinRestore(hwnd)
    }
    ApplyFrameMove(hwnd, x, y, w, h)
    Sleep(50)
    ApplyFrameMove(hwnd, x, y, w, h)
    if IsObject(targetMon) {
        Sleep(50)
        ApplyFrameMove(hwnd, x, y, w, h)
        if !WindowCenterOnMonitor(hwnd, targetMon)
            NudgeWindowOntoMonitor(hwnd, targetMon, x, y, w, h)
    }
}

; Place using ratios [x,y,w,h] on a resolved monitor work area (resolution-independent).
MoveWindowToWorkAreaRect(hwnd, mon, rect) {
    if !IsObject(mon)
        return
    areaW := mon.R - mon.L
    areaH := mon.B - mon.T
    if (areaW <= 0 || areaH <= 0)
        return
    r := rect
    if !(r is Array) || r.Length < 4
        r := [0, 0, 1, 1]
    MoveWindowIgnoreBorders(hwnd,
        mon.L + areaW * r[1],
        mon.T + areaH * r[2],
        areaW * r[3],
        areaH * r[4],
        mon)
}

MaximizeOnMonitor(hwnd, mon) {
    if !IsObject(mon)
        return
    areaW := mon.R - mon.L
    areaH := mon.B - mon.T
    MoveWindowIgnoreBorders(hwnd, mon.L, mon.T, areaW, areaH, mon)
    Sleep(100)
    WinMaximize(hwnd)
}

MonitorFromPointXY(x, y) {
    pt := Buffer(8, 0)
    NumPut("int", Round(x), pt, 0)
    NumPut("int", Round(y), pt, 4)
    return DllCall("MonitorFromPoint", "ptr", pt, "uint", 2, "ptr")
}

WindowCenterOnMonitor(hwnd, mon) {
    try {
        bounds := GetVisibleBounds(hwnd)
        cx := (bounds.L + bounds.R) / 2
        cy := (bounds.T + bounds.B) / 2
        return MonitorFromPointXY(cx, cy) = mon.HMon
    } catch {
        return false
    }
}

NudgeWindowOntoMonitor(hwnd, targetMon, x, y, w, h) {
    cx := targetMon.L + (targetMon.R - targetMon.L) / 2
    cy := targetMon.T + (targetMon.B - targetMon.T) / 2
    try WinMove(Round(cx - 80), Round(cy - 80), 160, 160, hwnd)
    Sleep(80)
    ApplyFrameMove(hwnd, x, y, w, h)
    Sleep(50)
    ApplyFrameMove(hwnd, x, y, w, h)
}

ApplyFrameMove(hwnd, x, y, w, h) {
    ins := GetFrameInsets(hwnd)
    WinMove(
        Round(x - ins.L),
        Round(y - ins.T),
        Round(w + ins.L + ins.R),
        Round(h + ins.T + ins.B),
        hwnd)
}
