; Hotkey actions on the active window and on configured apps.

Tip(msg, ms := 1500) {
    ToolTip(msg)
    SetTimer(() => ToolTip(), -ms)
}

NotifyError(msg) {
    Tip("错误：" msg, 3000)
}

RunNewInstance(path) {
    try {
        Run('"' path '"')
    } catch Any as e {
        NotifyError("启动失败: " e.Message)
    }
}

; Activate / cycle the app's windows; minimize when it is already active; launch when absent.
SmartActivate(winTitle, path := "") {
    static lastHwnd := Map()
    if !lastHwnd.Has(winTitle)
        lastHwnd[winTitle] := 0
    try {
        list := WinGetList(winTitle)
        if (list.Length = 0) {
            if (path = "")
                throw Error("未配置启动路径")
            return RunNewInstance(path)
        }
        active := WinExist("A")
        activeIndex := 0
        for i, hwnd in list
            if (hwnd = active)
                activeIndex := i

        if activeIndex {
            ; Pinned windows are cycled instead of minimized.
            if !(WinGetExStyle(active) & 0x8) {
                WinMinimize(active)
                return
            }
            if (list.Length = 1) {
                Tip("只有一个窗口且已置顶", 1000)
                return
            }
            target := list[Mod(activeIndex, list.Length) + 1]
        } else {
            nextIndex := 1
            for i, hwnd in list
                if (hwnd = lastHwnd[winTitle])
                    nextIndex := Mod(i, list.Length) + 1
            target := list[nextIndex]
        }
        if (WinGetMinMax(target) = -1)
            WinRestore(target)
        WinActivate(target)
        lastHwnd[winTitle] := target
    } catch Any as e {
        NotifyError(e.Message)
    }
}

CycleTaskWindows() {
    static lastTime := 0, index := 1
    now := A_TickCount
    if (now - lastTime > GlobalConfig.Settings.SwitchThreshold)
        index := 1
    windows := GetSwitchableWindows()
    if (windows.Length = 0)
        return
    if (index > windows.Length)
        index := 1
    target := windows[index]
    if (target = WinExist("A") && windows.Length > 1) {
        index := Mod(index, windows.Length) + 1
        target := windows[index]
    }
    try {
        if (WinGetMinMax(target) = -1)
            WinRestore(target)
        WinActivate(target)
        index := Mod(index, windows.Length) + 1
        lastTime := now
    }
}

GetSwitchableWindows() {
    result := []
    for hwnd in WinGetList() {
        try {
            title := WinGetTitle(hwnd)
            if (title = "" || !(WinGetStyle(hwnd) & 0x10000000) || (WinGetExStyle(hwnd) & 0x80))
                continue
            if (WinGetMinMax(hwnd) = -1 || title ~= "Program Manager|Taskbar|SearchHost")
                continue
            result.Push(hwnd)
        }
    }
    return result
}

CycleSnap(side) {
    static step := Map("Left", 0, "Right", 0)
    if !(hwnd := WinExist("A"))
        return
    ratios := GlobalConfig.Settings.SnapRatios
    step[side] := Mod(step[side], ratios.Length) + 1
    area := GetWorkAreaForWindow(hwnd)
    if !IsObject(area)
        return
    w := (area.R - area.L) * ratios[step[side]]
    x := (side = "Left") ? area.L : area.R - w
    MoveWindowIgnoreBorders(hwnd, x, area.T, w, area.B - area.T, area)
}

CenterWindow(winTitle) {
    if !(hwnd := WinExist(winTitle))
        return
    area := GetWorkAreaForWindow(hwnd)
    if !IsObject(area)
        return
    ratio := GlobalConfig.Settings.CenterRatio
    w := (area.R - area.L) * ratio
    h := (area.B - area.T) * ratio
    MoveWindowIgnoreBorders(hwnd, area.L + (area.R - area.L - w) / 2, area.T + (area.B - area.T - h) / 2, w, h, area)
}

ToggleAlwaysOnTop(winTitle) {
    if !(hwnd := WinExist(winTitle))
        return
    WinSetAlwaysOnTop(-1, hwnd)
    Tip((WinGetExStyle(hwnd) & 0x8) ? "已置顶" : "已取消置顶")
}
