; Shared GUI helpers and the app's UI kit (frameless windows, flat buttons, cards, dialogs, toasts).
; The script thread runs Per-Monitor-v2 so window snapping uses physical pixels. AHK GUIs do not
; re-layout on WM_DPICHANGED, so GUIs are created and positioned System-DPI-aware instead and
; Windows scales them on monitors with a different DPI.

global UiFrames := Map()     ; hwnd -> drag band height (96-DPI units) for frameless windows
global UiHover := Map()      ; control hwnd -> hover colors
global UiHoverHwnd := 0
global UiDecor := Map()      ; card / divider hwnds that keep their own background
global UiToastState := ""

UiFont() {
    return "Microsoft YaHei UI"
}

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
        g.SetFont("s9", UiFont())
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

; ---------------- Showing windows ----------------

; Shows g centered on the monitor under the mouse. w/h are 96-DPI units (AHK applies DPIScale).
ShowGuiOnMouseMonitor(g, w, h) {
    prev := GuiDpiBegin()
    try {
        CoordMode("Mouse", "Screen")
        MouseGetPos(&mx, &my)
        mon := MonitorIndexAtPoint(mx, my)
        MonitorGetWorkArea(mon, &l, &t, &r, &b)
        UiShowHidden(g, w, h)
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

ShowGuiCenteredOn(g, owner, w, h) {
    prev := GuiDpiBegin()
    try {
        WinGetPos(&ox, &oy, &ow, &oh, owner.Hwnd)
        UiShowHidden(g, w, h)
        WinGetPos(, , &gw, &gh, g.Hwnd)
        WinMove(ox + (ow - gw) // 2, oy + (oh - gh) // 2, , , g.Hwnd)
        g.Show()
    } finally {
        GuiDpiEnd(prev)
    }
}

UiShowHidden(g, w, h) {
    g.Show("Hide w" w " h" h)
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

; ---------------- Frameless windows ----------------

; Window without a system title bar: DWM still draws rounded corners, a hairline border and the
; shadow. The top dragHeight units act as the title bar. Call before the first Show.
EnableCustomFrame(g, dragHeight := 40) {
    static hooked := false
    if !hooked {
        OnMessage(0x84, UiOnNcHitTest)    ; WM_NCHITTEST
        hooked := true
    }
    UiFrames[g.Hwnd] := dragHeight
    g.Opt("-Caption +0x20000")            ; WS_MINIMIZEBOX: taskbar click minimizes
    ApplyPopupFrame(g.Hwnd, 0xD9D9D9, 2)
    ; DWMWA_NCRENDERING_POLICY = enabled, then a 1px glass margin so DWM adds its shadow.
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", g.Hwnd, "uint", 2, "int*", 2, "uint", 4)
    margins := Buffer(16, 0)
    NumPut("int", 1, margins, 8)
    try DllCall("dwmapi\DwmExtendFrameIntoClientArea", "ptr", g.Hwnd, "ptr", margins)
}

; Statics without SS_NOTIFY are hit-test transparent, so labels in the band also drag the window.
UiOnNcHitTest(wParam, lParam, msg, hwnd) {
    if !UiFrames.Has(hwnd)
        return
    pt := Buffer(8)
    NumPut("int", (lParam << 48) >> 48, "int", (lParam << 32) >> 48, pt)
    DllCall("ScreenToClient", "ptr", hwnd, "ptr", pt)
    return NumGet(pt, 4, "int") < UiFrames[hwnd] * A_ScreenDPI / 96 ? 2 : 1   ; HTCAPTION : HTCLIENT
}

; Minimize / close buttons for a frameless window of width w. bg matches the area under them.
UiCaptionButtons(g, w, bg, onClose, withMinimize := true) {
    g.SetFont("s7 w400 c1A1A1A", "Segoe MDL2 Assets")
    g.SetFont(, "Segoe Fluent Icons")
    close := g.Add("Text", "x" (w - 46) " y0 w46 h32 Center +0x200 Background" bg, Chr(0xE8BB))
    close.OnEvent("Click", (*) => onClose())
    UiRegisterHover(close, bg, "C42B1C", "1A1A1A", "FFFFFF")
    if withMinimize {
        mini := g.Add("Text", "x" (w - 92) " y0 w46 h32 Center +0x200 Background" bg, Chr(0xE921))
        mini.OnEvent("Click", (*) => WinMinimize(g.Hwnd))
        UiRegisterHover(mini, bg, bg = "FFFFFF" ? "EBEBEB" : "E3E3E3")
    }
    g.SetFont("s9 w400 cDefault", UiFont())
}

; ---------------- Controls ----------------

; Flat button (a notify-enabled Text). kind: primary (accent) / default (on white) / light (on gray).
UiButton(g, opts, label, onClick, kind := "default") {
    static styles := Map(
        "primary", ["107C10", "0E6A0E", "FFFFFF"],
        "default", ["EDEDED", "E0E0E0", "1A1A1A"],
        "light", ["FFFFFF", "F7F7F7", "1A1A1A"]
    )
    s := styles[kind]
    if !RegExMatch(opts, "i)(^|\s)h\d")
        opts .= " h26"
    btn := g.Add("Text", opts " Center +0x200 Background" s[1] " c" s[3], label)
    ; A fast second click arrives as a double-click; treat it as another click.
    btn.OnEvent("Click", (*) => onClick())
    btn.OnEvent("DoubleClick", (*) => onClick())
    UiRegisterHover(btn, s[1], s[2])
    return btn
}

; White card with a 1px border, kept at the bottom of the z-order so later controls draw on top.
UiCard(g, x, y, w, h) {
    border := g.Add("Text", "x" x " y" y " w" w " h" h " BackgroundE5E5E5")
    fill := g.Add("Text", "x" (x + 1) " y" (y + 1) " w" (w - 2) " h" (h - 2) " BackgroundFFFFFF")
    for c in [fill, border] {
        UiDecor[c.Hwnd] := true
        c.Opt("+0x04000000")   ; WS_CLIPSIBLINGS: never paint over the controls above it
        ; HWND_BOTTOM, SWP_NOSIZE | SWP_NOMOVE | SWP_NOACTIVATE
        DllCall("SetWindowPos", "ptr", c.Hwnd, "ptr", 1, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x13)
    }
    return { X: x, Y: y, W: w, H: h }
}

UiDivider(g, x, y, w, color := "EBEBEB") {
    d := g.Add("Text", "x" x " y" y " w" w " h1 Background" color)
    UiDecor[d.Hwnd] := true
    return d
}

; ---------------- Hover ----------------

UiRegisterHover(ctrl, normalBg, hoverBg, normalFg := "", hoverFg := "") {
    static hooked := false
    if !hooked {
        OnMessage(0x200, UiOnMouseMove)   ; WM_MOUSEMOVE
        hooked := true
    }
    UiHover[ctrl.Hwnd] := { Ctrl: ctrl, Normal: normalBg, Hover: hoverBg, NormalFg: normalFg, HoverFg: hoverFg }
}

; Changes the resting background (e.g. a selected nav item).
UiSetHoverNormal(ctrl, bg) {
    if !UiHover.Has(ctrl.Hwnd)
        return
    h := UiHover[ctrl.Hwnd]
    h.Normal := bg
    UiPaintHover(h, ctrl.Hwnd = UiHoverHwnd)
}

UiOnMouseMove(wParam, lParam, msg, hwnd) {
    global UiHoverHwnd
    if (hwnd = UiHoverHwnd)
        return
    UiHoverLeave()
    if UiHover.Has(hwnd) && DllCall("IsWindowEnabled", "ptr", hwnd, "int") {
        UiHoverHwnd := hwnd
        UiPaintHover(UiHover[hwnd], true)
        SetTimer(UiHoverCheck, 50)
    }
}

; Cursor and rect are read on the same thread, so they agree even when Windows scales the GUI
; on a monitor with another DPI (MouseGetPos control lookup does not).
UiHoverCheck() {
    pt := Buffer(8), rc := Buffer(16)
    DllCall("GetCursorPos", "ptr", pt)
    if !DllCall("IsWindowVisible", "ptr", UiHoverHwnd, "int")
        || !DllCall("GetWindowRect", "ptr", UiHoverHwnd, "ptr", rc, "int")
        || !DllCall("PtInRect", "ptr", rc, "int64", NumGet(pt, "int64"), "int")
        UiHoverLeave()
}

UiHoverLeave() {
    global UiHoverHwnd
    SetTimer(UiHoverCheck, 0)
    if UiHoverHwnd && UiHover.Has(UiHoverHwnd) {
        h := UiHover[UiHoverHwnd]
        if !DllCall("IsWindow", "ptr", UiHoverHwnd, "int")
            UiHover.Delete(UiHoverHwnd)
        else
            UiPaintHover(h, false)
    }
    UiHoverHwnd := 0
}

UiPaintHover(h, on) {
    try {
        h.Ctrl.Opt("Background" (on ? h.Hover : h.Normal))
        fg := on ? h.HoverFg : h.NormalFg
        if (fg != "")
            h.Ctrl.SetFont("c" fg)
        UiRepaint(h.Ctrl)
    }
}

; Repaints a control over its own client area. ctrl.Redraw() maps the rect into the parent from
; this Per-Monitor thread, which lands off target when Windows scales the GUI on another monitor.
UiRepaint(ctrl) {
    DllCall("InvalidateRect", "ptr", ctrl.Hwnd, "ptr", 0, "int", true)
    DllCall("UpdateWindow", "ptr", ctrl.Hwnd)
}

; Drops registry entries of destroyed windows and controls.
UiForgetDeadControls() {
    for reg in [UiHover, UiDecor, UiFrames] {
        dead := []
        for hwnd in reg
            if !DllCall("IsWindow", "ptr", hwnd, "int")
                dead.Push(hwnd)
        for hwnd in dead
            reg.Delete(hwnd)
    }
}

; ---------------- Dialogs ----------------

; Dialog in the app style: title, body, gray footer with buttons (first = primary, Enter).
; buildBody(g, y, w) adds content starting at y and returns the y below it.
; Modal to owner when given. Returns the clicked button label, "" when closed / Esc.
UiDialog(owner, title, buildBody, buttons, w := 440, onShown := "") {
    static BTN_W := 96
    state := { Result: "", H: 0 }
    close(label, *) {
        state.Result := label
        try dlg.Destroy()
    }
    build(g) {
        g.BackColor := "FFFFFF"
        g.MarginX := 0, g.MarginY := 0
        g.SetFont("s12 w600 c1A1A1A")
        g.Add("Text", "x24 y18 w" (w - 48 - 46), title)
        g.SetFont("s9 w400 cDefault")
        UiCaptionButtons(g, w, "FFFFFF", () => close(""), false)
        y := buildBody(g, 58, w)
        y += 20
        footer := g.Add("Text", "x0 y" y " w" w " h64 BackgroundF3F3F3")
        UiDecor[footer.Hwnd] := true
        UiDivider(g, 0, y, w, "E5E5E5")
        x := w - 24 - buttons.Length * (BTN_W + 8) + 8
        for i, label in buttons {
            UiButton(g, "x" x " y" (y + 17) " w" BTN_W " h30", label, close.Bind(label), i = 1 ? "primary" : "light")
            x += BTN_W + 8
        }
        g.Add("Button", "x0 y0 w0 h0 Default", "").OnEvent("Click", close.Bind(buttons[1]))
        g.OnEvent("Close", (*) => close(""))
        g.OnEvent("Escape", (*) => close(""))
        state.H := y + 64
    }
    hasOwner := IsObject(owner) && owner.Hwnd
    dlg := NewAppGui("-MinimizeBox -MaximizeBox" (hasOwner ? " +Owner" owner.Hwnd : " +AlwaysOnTop"), title, build)
    EnableCustomFrame(dlg, 52)
    if hasOwner
        owner.Opt("+Disabled")
    try {
        if hasOwner
            ShowGuiCenteredOn(dlg, owner, w, state.H)
        else
            ShowGuiOnMouseMonitor(dlg, w, state.H)
        if IsObject(onShown)
            onShown()
        WinWaitClose("ahk_id " dlg.Hwnd)
    } finally {
        if hasOwner {
            owner.Opt("-Disabled")
            try WinActivate(owner.Hwnd)
        }
        UiForgetDeadControls()
    }
    return state.Result
}

UiMessageDialog(owner, title, text, buttons, w := 440) {
    body(g, y, w) {
        t := g.Add("Text", "x24 y" y " w" (w - 48), text)
        t.GetPos(, , , &th)
        return y + th
    }
    return UiDialog(owner, title, body, buttons, w)
}

; Returns { Result: "OK" | "Cancel", Value }.
UiInputBox(title, prompt, default := "", w := 400) {
    edit := ""
    value := default
    body(g, y, w) {
        g.Add("Text", "x24 y" y " w" (w - 48), prompt)
        edit := g.Add("Edit", "x24 y" (y + 24) " w" (w - 48), default)
        ; The dialog is destroyed before UiDialog returns, so keep the value as it changes.
        edit.OnEvent("Change", (ctrl, *) => value := ctrl.Value)
        return y + 52
    }
    focus() {
        try {
            edit.Focus()
            SendMessage(0xB1, 0, -1, edit)   ; EM_SETSEL: select all
        }
    }
    result := UiDialog("", title, body, ["确定", "取消"], w, focus)
    return { Result: result = "确定" ? "OK" : "Cancel", Value: value }
}

; Modal list dialog: one non-wrapping line per issue. Returns the clicked button label, "" if closed.
ShowIssuesDialog(owner, title, intro, lines, buttons, maxLines := 14) {
    body(g, y, w) {
        g.Add("Text", "x24 y" y " w" (w - 48), intro)
        y += 30
        loop Min(lines.Length, maxLines) {
            ; 0xC = SS_LEFTNOWORDWRAP: keep each issue on one line.
            g.Add("Text", "x32 y" y " w" (w - 56) " h18 +0xC", "• " lines[A_Index])
            y += 22
        }
        if (lines.Length > maxLines) {
            g.Add("Text", "x32 y" y " w" (w - 56) " cGray", "… 另有 " (lines.Length - maxLines) " 项")
            y += 22
        }
        return y
    }
    return UiDialog(owner, title, body, buttons, 660)
}

; MsgBox replacement in the app style. options: "YesNo" / "YesNoCancel" / "OKCancel" (icons ignored).
; Returns "Yes" / "No" / "Cancel" / "OK" like MsgBox; closing picks the last choice.
GuiMsgBox(g, text, title := "WindowManager", options := "") {
    if InStr(options, "YesNoCancel")
        labels := ["是", "否", "取消"], results := ["Yes", "No", "Cancel"]
    else if InStr(options, "YesNo")
        labels := ["是", "否"], results := ["Yes", "No"]
    else if InStr(options, "OKCancel")
        labels := ["确定", "取消"], results := ["OK", "Cancel"]
    else
        labels := ["确定"], results := ["OK"]
    label := UiMessageDialog(g, title, text, labels)
    for i, l in labels
        if (l = label)
            return results[i]
    return results[results.Length]
}

; ---------------- Toast ----------------

; Small click-through card near the mouse. ms <= 0 keeps it until UiToastHide().
UiToast(msg, ms := 1500) {
    global UiToastState
    if IsObject(UiToastState) && StrLen(UiToastState.Text.Value) = StrLen(msg) {
        try {
            UiToastState.Text.Value := msg
            SetTimer(UiToastHide, ms > 0 ? -ms : 0)
            return
        }
    }
    UiToastHide()
    size := { W: 0, H: 0 }
    build(g) {
        g.BackColor := "FFFFFF"
        g.MarginX := 0, g.MarginY := 0
        g.SetFont("s9 c1A1A1A")
        t := g.Add("Text", "x14 y9", msg)
        t.GetPos(, , &tw, &th)
        if (tw > 420) {
            t.Visible := false
            t := g.Add("Text", "x14 y9 w420", msg)
            t.GetPos(, , &tw, &th)
        }
        size.W := tw + 28, size.H := th + 18, size.Text := t
    }
    ; WS_EX_NOACTIVATE | WS_EX_TRANSPARENT; layered (via WinSetTransparent) makes clicks pass through.
    g := NewAppGui("-Caption +ToolWindow +AlwaysOnTop +E0x08000020", "", build)
    ApplyPopupFrame(g.Hwnd, 0xDDDDDD)
    UiToastState := { Gui: g, Text: size.Text }
    ShowPopupNearMouse(g, size.W, size.H, 16, 22)
    try WinSetTransparent(250, g.Hwnd)
    SetTimer(UiToastHide, ms > 0 ? -ms : 0)
}

UiToastHide() {
    global UiToastState
    SetTimer(UiToastHide, 0)
    if IsObject(UiToastState) {
        g := UiToastState.Gui
        UiToastState := ""
        try g.Destroy()
    }
}
