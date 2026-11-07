; Shared GUI helpers.
; The script thread runs Per-Monitor-v2 so window snapping uses physical pixels. AHK GUIs do not
; re-layout on WM_DPICHANGED, so GUIs are created and positioned System-DPI-aware instead and
; Windows scales them on monitors with a different DPI.

; DPI_AWARENESS_CONTEXT_SYSTEM_AWARE = -2
GuiDpiBegin() {
    Critical("On")
    return DllCall("SetThreadDpiAwarenessContext", "ptr", -2, "ptr")
}

GuiDpiEnd(prev) {
    if prev
        DllCall("SetThreadDpiAwarenessContext", "ptr", prev, "ptr")
    Critical("Off")
}

; Builds a GUI inside a System-DPI context. build(g) adds controls; every child must be created
; in the same context as its parent.
NewAppGui(options, title, build) {
    prev := GuiDpiBegin()
    try {
        g := Gui(options, title)
        g.SetFont("s9", "Segoe UI")
        build(g)
    } finally {
        GuiDpiEnd(prev)
    }
    return g
}

MonitorIndexAtPoint(px, py) {
    loop MonitorGetCount() {
        MonitorGet(A_Index, &l, &t, &r, &b)
        if (px >= l && px < r && py >= t && py < b)
            return A_Index
    }
    return MonitorGetPrimary()
}

; Shows g centered on the monitor under the mouse. w/h are 96-DPI units (AHK applies DPIScale).
ShowGuiOnMouseMonitor(g, w, h) {
    prev := GuiDpiBegin()
    try {
        CoordMode("Mouse", "Screen")
        MouseGetPos(&mx, &my)
        mon := MonitorIndexAtPoint(mx, my)
        MonitorGetWorkArea(mon, &l, &t, &r, &b)
        g.Show("Hide w" w " h" h)
        WinGetPos(, , &ow, &oh, g.Hwnd)
        x := l + Max(0, (r - l - ow) // 2)
        y := t + Max(0, (b - t - oh) // 2)
        WinMove(x, y, , , g.Hwnd)
        g.Show()
        WinActivate(g.Hwnd)
    } finally {
        GuiDpiEnd(prev)
    }
}

; Re-shows an already positioned GUI (e.g. after window picking) without moving it.
ReshowGui(g) {
    prev := GuiDpiBegin()
    try {
        g.Show()
        WinActivate(g.Hwnd)
    } finally {
        GuiDpiEnd(prev)
    }
}

; Modal list dialog: one non-wrapping line per issue. Returns the clicked button label, "" if closed.
ShowIssuesDialog(owner, title, intro, lines, buttons, maxLines := 14) {
    static W := 660, BTN_W := 110
    state := { Result: "", H: 0 }
    build(g) {
        g.Add("Text", "x16 y14 w" (W - 32), intro)
        y := 42
        loop Min(lines.Length, maxLines) {
            ; 0xC = SS_LEFTNOWORDWRAP: keep each issue on one line.
            g.Add("Text", "x24 y" y " w" (W - 40) " h18 +0xC", "• " lines[A_Index])
            y += 22
        }
        if (lines.Length > maxLines) {
            g.Add("Text", "x24 y" y " w" (W - 40) " cGray", "… 另有 " (lines.Length - maxLines) " 项")
            y += 22
        }
        y += 12
        x := W - 16 - buttons.Length * (BTN_W + 8) + 8
        for i, label in buttons {
            btn := g.Add("Button", "x" x " y" y " w" BTN_W (i = 1 ? " Default" : ""), label)
            btn.OnEvent("Click", IssuesDialogClose.Bind(g, state, label))
            x += BTN_W + 8
        }
        g.OnEvent("Close", IssuesDialogClose.Bind(g, state, ""))
        g.OnEvent("Escape", IssuesDialogClose.Bind(g, state, ""))
        state.H := y + 44
    }
    dlg := NewAppGui("+Owner" owner.Hwnd " -MinimizeBox -MaximizeBox", title, build)
    owner.Opt("+Disabled")
    try {
        ShowGuiCenteredOn(dlg, owner, W, state.H)
        WinWaitClose("ahk_id " dlg.Hwnd)
    } finally {
        owner.Opt("-Disabled")
        try WinActivate(owner.Hwnd)
    }
    return state.Result
}

IssuesDialogClose(g, state, label, *) {
    state.Result := label
    try g.Destroy()
}

ShowGuiCenteredOn(g, owner, w, h) {
    prev := GuiDpiBegin()
    try {
        WinGetPos(&ox, &oy, &ow, &oh, owner.Hwnd)
        g.Show("Hide w" w " h" h)
        WinGetPos(, , &gw, &gh, g.Hwnd)
        WinMove(ox + (ow - gw) // 2, oy + (oh - gh) // 2, , , g.Hwnd)
        g.Show()
    } finally {
        GuiDpiEnd(prev)
    }
}

; Mouse position for popup placement. Read inside the System-DPI context: coordinates read on the
; Per-Monitor-v2 script thread are physical pixels and would land on the wrong monitor here.
PopupAnchorFromMouse() {
    prev := GuiDpiBegin()
    try {
        CoordMode("Mouse", "Screen")
        MouseGetPos(&px, &py)
    } finally {
        GuiDpiEnd(prev)
    }
    return { X: px, Y: py }
}

; Shows a non-activating popup next to anchor, clamped to the anchor's monitor.
ShowPopupAt(g, w, h, anchor, offsetX := 10, offsetY := 14) {
    prev := GuiDpiBegin()
    try {
        mon := MonitorIndexAtPoint(anchor.X, anchor.Y)
        MonitorGetWorkArea(mon, &l, &t, &r, &b)
        g.Show("Hide w" w " h" h)
        WinGetPos(, , &gw, &gh, g.Hwnd)
        x := Min(Max(l + 4, anchor.X + offsetX), Max(l + 4, r - gw - 4))
        y := Min(Max(t + 4, anchor.Y + offsetY), Max(t + 4, b - gh - 4))
        WinMove(x, y, , , g.Hwnd)
        g.Show("NoActivate")
    } finally {
        GuiDpiEnd(prev)
    }
}

ShowPopupNearMouse(g, w, h, offsetX := 10, offsetY := 14) {
    ShowPopupAt(g, w, h, PopupAnchorFromMouse(), offsetX, offsetY)
}

; Windows 11 rounded corners and border color (RGB); ignored on Windows 10.
; corner: 2 = round, 3 = small round.
ApplyPopupFrame(hwnd, borderRgb, corner := 2) {
    bgr := ((borderRgb & 0xFF) << 16) | (borderRgb & 0xFF00) | ((borderRgb >> 16) & 0xFF)
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", hwnd, "uint", 33, "int*", corner, "uint", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", hwnd, "uint", 34, "uint*", bgr, "uint", 4)
}

; MsgBox owned by g so it stays above an AlwaysOnTop GUI and on the same monitor.
GuiMsgBox(g, text, title := "WindowManager", options := "") {
    owner := (IsObject(g) && g.Hwnd) ? " Owner" g.Hwnd : ""
    return MsgBox(text, title, Trim(options owner))
}
