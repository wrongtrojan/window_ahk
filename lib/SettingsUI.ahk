; Unified settings window: Apps, Templates, Workspaces, Settings.
; All edits go to an in-memory draft (Map) and are written once by "保存并重载".

global SUI := ""

SettingsMonitorChoices() {
    return ["primary", "left", "right", "1", "2", "3", "4"]
}

SettingsLayoutChoices() {
    return ["rect", "max", "min"]
}

SettingsKindChoices() {
    return Map("text", "文本内容", "file", "复制文件", "shellnew", "系统空白文档")
}

SettingsOpenChoices() {
    return Map("", "自动", "code", "VS Code", "default", "默认程序")
}

; tab: 1 应用, 2 模板, 3 工作区, 4 设置, 5 帮助
ShowSettings(tab := 1) {
    global SUI
    if IsObject(SUI) && IsObject(SUI.Gui) {
        try {
            SettingsShowPage(tab)
            ReshowGui(SUI.Gui)
            return
        }
        SUI := ""
    }
    try {
        draft := LoadConfigMap()
    } catch Any as e {
        GuiMsgBox("", "无法读取 Config.json，请先修正文件：`n`n" e.Message, "无法打开设置")
        return
    }
    SUI := {
        Gui: "", Draft: draft, Dirty: false, Loading: false,
        Picking: false, PickDown: false, PickCb: "",
        Pages: [], PageSeen: "", PageCards: [], NavItems: [], Page: 0
    }
    ; The title only shows on the taskbar; the window draws its own caption area.
    SUI.Gui := NewAppGui("-MaximizeBox", "WindowManager 设置", BuildSettingsGui)
    EnableCustomFrame(SUI.Gui, 48)
    SettingsShowPage(tab)
    SettingsRefresh("Apps", 1)
    SettingsRefresh("Templates", 1)
    SettingsRefresh("Workspaces", 1)
    SettingsLoadSettingsTab()
    SettingsSetDirty(false)
    ShowGuiOnMouseMonitor(SUI.Gui, 980, 580)
}

SettingsPageNames() {
    return ["应用", "模板", "工作区", "设置", "帮助"]
}

; Pages are laid out in local coordinates (content origin x22 y44, width 756, bottom y462) and
; shifted into the content area by SettingsEndPage.
BuildSettingsGui(g) {
    global SUI
    g.OnEvent("Close", (*) => SettingsClose())
    g.OnEvent("Escape", (*) => SettingsClose())
    g.BackColor := "F3F3F3"
    SettingsAddNav(g)
    UiCaptionButtons(g, 980, "F3F3F3", () => SettingsClose())

    ; ---------------- Apps ----------------
    SettingsBeginPage(g)
    SettingsCard(g, 22, 44, 420, 380)
    SUI.AppLv := g.Add("ListView", "x23 y45 w418 h378 -Multi NoSort -E0x200", ["热键", "窗口 ID", "启动路径"])
    SUI.AppLv.ModifyCol(1, 70), SUI.AppLv.ModifyCol(2, 170), SUI.AppLv.ModifyCol(3, 170)
    SUI.AppLv.OnEvent("ItemSelect", (*) => SUI.Loading ? 0 : SettingsLoadForm("Apps"))
    SettingsAddListButtons(g, "Apps", 22, 432)

    SettingsCard(g, 456, 44, 322, 418)
    g.Add("Text", "x472 y62", "热键（! Alt  ^ Ctrl  + Shift  # Win）")
    SUI.AppKey := g.Add("Edit", "x472 y80 w120")
    SUI.AppHk := SettingsAddHotkeyRecorder(g, "x598 y80 w164", SUI.AppKey, "Apps")
    g.Add("Text", "x472 y118", "窗口识别 ID（如 ahk_exe chrome.exe）")
    SUI.AppId := g.Add("Edit", "x472 y136 w290")
    g.Add("Text", "x472 y174", "启动路径（程序、快捷方式或 URL）")
    SUI.AppPath := g.Add("Edit", "x472 y192 w204")
    UiButton(g, "x682 y191 w80", "浏览…", () => SettingsBrowseFile(SUI.AppPath, "程序或快捷方式 (*.exe; *.lnk; *.bat; *.cmd)"))
    UiButton(g, "x472 y234 w130 h30", "从窗口拾取…", () => SettingsPickApp())
    g.Add("Text", "x472 y286 w290 h80 cGray", "按热键：激活或轮换该程序的窗口；当前就在该程序时最小化；没有窗口时按路径启动。按住 N 再按热键会强制新开一个实例。")
    for ctrl in [SUI.AppKey, SUI.AppId, SUI.AppPath]
        ctrl.OnEvent("Change", (*) => SettingsFormChanged("Apps"))
    SettingsEndPage(g, "应用", "按热键激活、轮换或启动程序窗口")

    ; ---------------- Templates ----------------
    SettingsBeginPage(g)
    SettingsCard(g, 22, 44, 300, 380)
    SUI.TplLv := g.Add("ListView", "x23 y45 w298 h378 -Multi NoSort -E0x200", ["热键", "扩展名", "类型"])
    SUI.TplLv.ModifyCol(1, 80), SUI.TplLv.ModifyCol(2, 80), SUI.TplLv.ModifyCol(3, 120)
    SUI.TplLv.OnEvent("ItemSelect", (*) => SUI.Loading ? 0 : SettingsLoadForm("Templates"))
    SettingsAddListButtons(g, "Templates", 22, 432, 68)

    SettingsCard(g, 336, 44, 442, 418)
    g.Add("Text", "x352 y62", "热键")
    SUI.TplKey := g.Add("Edit", "x352 y80 w120")
    SUI.TplHk := SettingsAddHotkeyRecorder(g, "x478 y80 w284", SUI.TplKey, "Templates")
    g.Add("Text", "x352 y118", "扩展名")
    SUI.TplExt := g.Add("Edit", "x352 y136 w96")
    g.Add("Text", "x462 y118", "类型")
    kinds := []
    for k, label in SettingsKindChoices()
        kinds.Push(label)
    SUI.TplKind := g.Add("DropDownList", "x462 y136 w136", kinds)
    g.Add("Text", "x612 y118", "创建后打开方式")
    opens := []
    for k, label in SettingsOpenChoices()
        opens.Push(label)
    SUI.TplOpen := g.Add("DropDownList", "x612 y136 w150", opens)
    g.Add("Text", "x352 y174", "文本内容（{{Name}} = 文件名，{{Time}} = 当前时间）")
    SUI.TplText := g.Add("Edit", "x352 y192 w410 h146 Multi WantTab")
    g.Add("Text", "x352 y350", "模板文件（类型为「复制文件」时使用，如带格式的 docx）")
    SUI.TplSrc := g.Add("Edit", "x352 y368 w324")
    SUI.TplSrcBtn := UiButton(g, "x682 y367 w80", "浏览…", () => SettingsBrowseFile(SUI.TplSrc, "模板文件 (*.*)"))
    g.Add("Text", "x352 y406 w410 h40 cGray", "在资源管理器或桌面按热键新建文件。「系统空白文档」与右键「新建」菜单相同，适合 docx / pptx / xlsx。")
    for ctrl in [SUI.TplKey, SUI.TplExt, SUI.TplText, SUI.TplSrc]
        ctrl.OnEvent("Change", (*) => SettingsFormChanged("Templates"))
    SUI.TplKind.OnEvent("Change", (*) => SettingsFormChanged("Templates"))
    SUI.TplOpen.OnEvent("Change", (*) => SettingsFormChanged("Templates"))
    SettingsEndPage(g, "模板", "在资源管理器或桌面按热键新建文件")

    ; ---------------- Workspaces ----------------
    SettingsBeginPage(g)
    SettingsCard(g, 22, 44, 200, 380)
    SUI.WsLv := g.Add("ListView", "x23 y45 w198 h378 -Multi NoSort -E0x200", ["热键", "名称"])
    SUI.WsLv.ModifyCol(1, 64), SUI.WsLv.ModifyCol(2, 120)
    SUI.WsLv.OnEvent("ItemSelect", (*) => SUI.Loading ? 0 : SettingsLoadForm("Workspaces"))
    UiButton(g, "x22 y432 w96 h28", "新增", () => SettingsListAdd("Workspaces"), "light")
    UiButton(g, "x126 y432 w96 h28", "删除", () => SettingsListDelete("Workspaces"), "light")

    SettingsCard(g, 236, 44, 542, 418)
    g.Add("Text", "x252 y62", "名称")
    SUI.WsName := g.Add("Edit", "x252 y80 w180")
    g.Add("Text", "x444 y62", "热键")
    SUI.WsKey := g.Add("Edit", "x444 y80 w110")
    SUI.WsHk := SettingsAddHotkeyRecorder(g, "x560 y80 w202", SUI.WsKey, "Workspaces")
    SUI.WsName.OnEvent("Change", (*) => SettingsFormChanged("Workspaces"))
    SUI.WsKey.OnEvent("Change", (*) => SettingsFormChanged("Workspaces"))

    SUI.WinLv := g.Add("ListView", "x252 y118 w510 h146 -Multi NoSort", ["#", "窗口", "屏幕", "布局"])
    SUI.WinLv.ModifyCol(1, 30), SUI.WinLv.ModifyCol(2, 226), SUI.WinLv.ModifyCol(3, 70), SUI.WinLv.ModifyCol(4, 160)
    SUI.WinLv.OnEvent("ItemSelect", (*) => SUI.Loading ? 0 : SettingsLoadForm("Windows"))
    UiButton(g, "x252 y272 w84", "点选添加…", () => SettingsPickWorkspaceWindow())
    UiButton(g, "x342 y272 w80", "下层窗口", () => SettingsAddWindowBelow())
    UiButton(g, "x428 y272 w60", "删除", () => SettingsListDelete("Windows"))
    UiButton(g, "x494 y272 w56", "上移", () => SettingsListMove("Windows", -1))
    UiButton(g, "x556 y272 w56", "下移", () => SettingsListMove("Windows", 1))
    UiButton(g, "x672 y272 w90", "测试布局", () => SettingsTestWorkspace(), "primary")

    g.Add("Text", "x252 y316", "ID")
    SUI.WinId := g.Add("Edit", "x290 y312 w294")
    g.Add("Text", "x598 y316", "屏幕")
    SUI.WinMon := g.Add("DropDownList", "x636 y312 w126", SettingsMonitorChoices())
    g.Add("Text", "x252 y350", "布局")
    SUI.WinLayout := g.Add("DropDownList", "x290 y346 w80", SettingsLayoutChoices())
    g.Add("Text", "x384 y350", "比例 x,y,w,h")
    SUI.WinRect := g.Add("Edit", "x462 y346 w160")
    g.Add("Text", "x252 y384", "启动")
    SUI.WinPath := g.Add("Edit", "x290 y380 w386")
    UiButton(g, "x682 y379 w80", "浏览…", () => SettingsBrowseFile(SUI.WinPath, "程序或快捷方式 (*.exe; *.lnk; *.bat; *.cmd)"))
    g.Add("Text", "x252 y416 w510 h40 cGray", "比例相对窗口所在屏幕的工作区，例如 0.5,0,0.5,1 = 右半屏。「下层窗口」会添加设置窗口正下方的那个窗口。")
    for ctrl in [SUI.WinId, SUI.WinRect, SUI.WinPath]
        ctrl.OnEvent("Change", (*) => SettingsFormChanged("Windows"))
    SUI.WinMon.OnEvent("Change", (*) => SettingsFormChanged("Windows"))
    SUI.WinLayout.OnEvent("Change", (*) => SettingsFormChanged("Windows"))
    SettingsEndPage(g, "工作区", "一键摆放一组窗口，再按一次隐藏")

    ; ---------------- Settings ----------------
    ; Rows are 34 high inside full-width cards: label at row+9, inputs at row+5, right edge x762.
    SettingsBeginPage(g)
    SettingsAddSection(g, 22, 44, "窗口")
    SettingsCard(g, 22, 70, 756, 136)
    g.Add("Text", "x38 y79", "Alt+F 连按判定间隔（毫秒）")
    SUI.SetSwitch := g.Add("Edit", "x642 y75 w120 Number")
    UiDivider(g, 38, 104, 724)
    g.Add("Text", "x38 y113", "Alt+←/→ 吸附宽度比例（逗号分隔，依次轮换）")
    SUI.SetSnap := g.Add("Edit", "x562 y109 w200")
    UiDivider(g, 38, 138, 724)
    g.Add("Text", "x38 y147", "Alt+↓ 居中窗口占屏比例（0–1）")
    SUI.SetCenter := g.Add("Edit", "x642 y143 w120")
    UiDivider(g, 38, 172, 724)
    SUI.SetCaps := g.Add("Checkbox", "x38 y179 w724 h20", "启用 CapsLock 导航层（按住 Caps + H/J/K/L 方向，U 退格，O End，P Home）。关闭后 CapsLock 恢复系统默认。")

    SettingsAddSection(g, 22, 220, "划词翻译", "自动使用系统代理")
    SettingsCard(g, 22, 246, 756, 130)
    SUI.SetTranslate := g.Add("Checkbox", "x38 y253 w724 h20", "启用划词翻译（拖选或双击选中文字后，鼠标旁显示「译」按钮）")
    UiDivider(g, 38, 280, 724)
    g.Add("Text", "x38 y289", "语言")
    fromLabels := []
    for item in TranslateLanguages(true)
        fromLabels.Push(item.Label)
    SUI.SetTrFrom := g.Add("DropDownList", "x456 y285 w140", fromLabels)
    g.Add("Text", "x600 y289 w18 Center cGray", "→")
    toLabels := []
    for item in TranslateLanguages(false)
        toLabels.Push(item.Label)
    SUI.SetTrTo := g.Add("DropDownList", "x622 y285 w140", toLabels)
    UiDivider(g, 38, 314, 724)
    g.Add("Text", "x38 y323", "引擎")
    engineLabels := []
    for item in TranslateEngines()
        engineLabels.Push(item.Label)
    SUI.SetTrEngine := g.Add("DropDownList", "x342 y319 w334", engineLabels)
    UiButton(g, "x682 y318 w80", "测试", () => SettingsTestTranslate())
    SUI.SetTrStatus := g.Add("Text", "x38 y353 w724 h18 cGray +0xC", "")

    for ctrl in [SUI.SetSwitch, SUI.SetSnap, SUI.SetCenter]
        ctrl.OnEvent("Change", (*) => SettingsSetDirty(true))
    for ctrl in [SUI.SetCaps, SUI.SetTranslate]
        ctrl.OnEvent("Click", (*) => SettingsSetDirty(true))
    for ctrl in [SUI.SetTrFrom, SUI.SetTrTo, SUI.SetTrEngine]
        ctrl.OnEvent("Change", (*) => SettingsSetDirty(true))

    SettingsAddSection(g, 22, 390, "配置文件")
    SettingsCard(g, 22, 416, 756, 44)
    g.Add("Text", "x38 y430 w580 h18 cGray +0xC", ConfigPath())
    UiButton(g, "x634 y425 w128", "打开所在文件夹", () => Run('explorer.exe /select,"' ConfigPath() '"'))
    SettingsEndPage(g, "设置", "窗口操作参数、CapsLock 导航与划词翻译")

    ; ---------------- Help ----------------
    SettingsBeginPage(g)
    SettingsCard(g, 22, 44, 756, 418)
    g.SetFont("s10", "Consolas")
    g.Add("Edit", "x36 y56 w738 h400 ReadOnly Multi VScroll -WantReturn -E0x200", HelpText())
    g.SetFont("s9", UiFont())
    SettingsEndPage(g, "帮助", "全部快捷键与规则速查")

    ; ---------------- Bottom bar ----------------
    UiDivider(g, 176, 522, 804, "E0E0E0")
    SUI.Status := g.Add("Text", "x200 y544 w480 cGray", "")
    UiButton(g, "x744 y535 w120 h30", "保存并重载", () => SettingsSave(), "primary")
    UiButton(g, "x872 y535 w84 h30", "取消", () => SettingsClose(), "light")
}

SettingsAddNav(g) {
    g.SetFont("s10 w600 c1A1A1A")
    try {
        if A_IsCompiled
            g.Add("Picture", "x20 y20 w20 h20 Icon1", A_ScriptFullPath)
        else
            g.Add("Picture", "x20 y20 w20 h20", A_ScriptDir "\assets\app.ico")
    }
    g.Add("Text", "x48 y20 w124 h20 +0x200", "WindowManager")
    g.SetFont("s10 w400")
    y := 64
    for i, name in SettingsPageNames() {
        ; Accent bar and item sit side by side: overlapping static controls repaint unreliably.
        bar := g.Add("Text", "x8 y" (y + 10) " w3 h16 BackgroundF3F3F3")
        item := g.Add("Text", "x12 y" y " w152 h36 +0x200 BackgroundF3F3F3", "   " name)
        item.OnEvent("Click", SettingsShowPage.Bind(i))
        UiRegisterHover(item, "F3F3F3", "EAEAEA")
        SUI.NavItems.Push({ Bar: bar, Item: item })
        y += 40
    }
    g.SetFont("s9 w400 cDefault")
}

SettingsAddSection(g, x, y, title, note := "") {
    g.SetFont("s10 w600 c1A1A1A")
    t := g.Add("Text", "x" x " y" y, title)
    g.SetFont("s9 w400 cDefault")
    if (note != "") {
        t.GetPos(, , &tw)
        g.Add("Text", "x" (x + tw + 10) " y" (y + 2) " cGray", note)
    }
}

; Cards are remembered per page so SettingsEndPage can give the labels on them a white background.
SettingsCard(g, x, y, w, h) {
    SUI.PageCards.Push(UiCard(g, x, y, w, h))
}

SettingsBeginPage(g) {
    SUI.PageSeen := Map()
    SUI.PageCards := []
    for hwnd, ctrl in g
        SUI.PageSeen[hwnd] := true
}

SettingsEndPage(g, title, subtitle) {
    static DX := 178, DY := 46
    page := []
    for hwnd, ctrl in g {
        if SUI.PageSeen.Has(hwnd)
            continue
        ctrl.GetPos(&x, &y)
        if (ctrl.Type = "ListView")
            SettingsStyleListView(ctrl)
        else if (ctrl.Type = "Edit")
            ctrl.Opt("+BackgroundFFFFFF")
        else if (ctrl.Type = "Text" || ctrl.Type = "CheckBox")
            && !UiDecor.Has(hwnd) && !UiHover.Has(hwnd) && SettingsOnCard(x, y)
            ctrl.Opt("+BackgroundFFFFFF")
        ctrl.Move(x + DX, y + DY)
        page.Push(ctrl)
    }
    g.SetFont("s16 w600 c1A1A1A")
    page.Push(g.Add("Text", "x200 y18 w600", title))
    g.SetFont("s9 w400 c6B6B6B")
    page.Push(g.Add("Text", "x200 y58 w600", subtitle))
    g.SetFont("s9 w400 cDefault")
    SUI.Pages.Push(page)
}

SettingsOnCard(x, y) {
    for c in SUI.PageCards
        if (x >= c.X && x < c.X + c.W && y >= c.Y && y < c.Y + c.H)
            return true
    return false
}

; Explorer theme gives Windows 11 hover and selection styling; LVS_EX_DOUBLEBUFFER avoids flicker.
SettingsStyleListView(lv) {
    try DllCall("uxtheme\SetWindowTheme", "ptr", lv.Hwnd, "wstr", "Explorer", "ptr", 0)
    lv.Opt("+LV0x10000")
}

SettingsShowPage(n, *) {
    if !IsObject(SUI) || n < 1 || n > SUI.Pages.Length
        return
    for i, page in SUI.Pages
        for ctrl in page
            ctrl.Visible := (i = n)
    for i, nav in SUI.NavItems {
        sel := (i = n)
        nav.Bar.Opt("Background" (sel ? "107C10" : "F3F3F3"))
        UiRepaint(nav.Bar)
        UiSetHoverNormal(nav.Item, sel ? "E5E5E5" : "F3F3F3")
    }
    SUI.Page := n
}

SettingsWindowActive() {
    return IsObject(SUI) && IsObject(SUI.Gui) && SUI.Gui.Hwnd && WinActive("ahk_id " SUI.Gui.Hwnd)
}

#HotIf SettingsWindowActive()
^Tab::SettingsShowPage(Mod(SUI.Page, SUI.Pages.Length) + 1)
^+Tab::SettingsShowPage(Mod(SUI.Page - 2 + SUI.Pages.Length, SUI.Pages.Length) + 1)
#HotIf

SettingsAddListButtons(g, section, x, y, btnW := 76) {
    step := btnW + 6
    UiButton(g, "x" x " y" y " w" btnW " h28", "新增", () => SettingsListAdd(section), "light")
    UiButton(g, "x" (x + step) " y" y " w" btnW " h28", "删除", () => SettingsListDelete(section), "light")
    UiButton(g, "x" (x + step * 2) " y" y " w" btnW " h28", "上移", () => SettingsListMove(section, -1), "light")
    UiButton(g, "x" (x + step * 3) " y" y " w" btnW " h28", "下移", () => SettingsListMove(section, 1), "light")
}

; Hotkey control that mirrors into a text Edit. Config hotkeys are suspended while it has focus,
; otherwise pressing e.g. Alt+G to record would trigger the live Alt+G binding.
SettingsAddHotkeyRecorder(g, opts, targetEdit, section) {
    hk := g.Add("Hotkey", opts)
    hk.OnEvent("Change", (ctrl, *) => SettingsHotkeyRecorded(ctrl, targetEdit, section))
    try hk.OnEvent("Focus", (*) => Suspend(true))
    try hk.OnEvent("LoseFocus", (*) => Suspend(false))
    return hk
}

SettingsHotkeyRecorded(hk, targetEdit, section) {
    if SUI.Loading || hk.Value = ""
        return
    targetEdit.Value := hk.Value
    SettingsFormChanged(section)
}

SettingsChoose(ddl, text) {
    try {
        ddl.Choose(text)
        return true
    } catch {
        ddl.Choose(1)
        return false
    }
}

SettingsSetHotkeyControl(hk, key) {
    try
        hk.Value := key
    catch
        try hk.Value := ""
}

SettingsSetDirty(dirty) {
    SUI.Dirty := dirty
    try SUI.Status.Value := dirty ? "有未保存的修改" : ""
}

; ---------------- Draft access ----------------

SettingsLv(section) {
    switch section {
        case "Apps": return SUI.AppLv
        case "Templates": return SUI.TplLv
        case "Workspaces": return SUI.WsLv
        case "Windows": return SUI.WinLv
    }
}

SettingsList(section) {
    if (section = "Windows") {
        ws := SettingsCurrentWorkspace()
        return IsObject(ws) ? ws["Windows"] : ""
    }
    return SUI.Draft[section]
}

SettingsCurrentWorkspace() {
    row := SUI.WsLv.GetNext(0)
    list := SUI.Draft["Workspaces"]
    return (row && row <= list.Length) ? list[row] : ""
}

SettingsSelectedItem(section, &row := 0) {
    list := SettingsList(section)
    row := SettingsLv(section).GetNext(0)
    if !IsObject(list) || !row || row > list.Length
        return ""
    return list[row]
}

SettingsRowValues(section, item, i) {
    switch section {
        case "Apps":
            return [item.Get("Key", ""), item.Get("ID", ""), item.Get("Path", "")]
        case "Templates":
            return [item.Get("Key", ""), item.Get("Ext", ""), SettingsKindChoices()[TemplateKind(item)]]
        case "Workspaces":
            return [item.Get("Key", ""), item.Get("Name", "")]
        case "Windows":
            label := item.Get("_Title", item.Get("ID", ""))
            return [i, label, item.Get("Monitor", ""), SettingsLayoutLabel(item)]
    }
}

SettingsLayoutLabel(item) {
    if item.Has("State")
        return item["State"]
    return item.Has("Rect") ? SettingsRectText(item["Rect"]) : "?"
}

SettingsRectText(rect) {
    parts := []
    for v in rect
        parts.Push(SettingsNum(v))
    out := ""
    for i, p in parts
        out .= (i > 1 ? "," : "") p
    return out
}

SettingsNum(v) {
    if !IsNumber(v)
        return String(v)
    if IsInteger(v)
        return String(Integer(v))
    s := RTrim(RTrim(Round(v, 3), "0"), ".")
    return s = "" ? "0" : s
}

SettingsRefresh(section, selectRow := 0) {
    lv := SettingsLv(section)
    list := SettingsList(section)
    SUI.Loading := true
    lv.Delete()
    if IsObject(list) {
        for i, item in list
            lv.Add("", SettingsRowValues(section, item, i)*)
        if (selectRow > list.Length)
            selectRow := list.Length
        if (selectRow >= 1)
            lv.Modify(selectRow, "Select Focus Vis")
    }
    SUI.Loading := false
    SettingsLoadForm(section)
}

SettingsRefreshRow(section, row) {
    list := SettingsList(section)
    if IsObject(list) && row >= 1 && row <= list.Length
        SettingsLv(section).Modify(row, "", SettingsRowValues(section, list[row], row)*)
}

; ---------------- Form <-> draft ----------------

SettingsLoadForm(section) {
    item := SettingsSelectedItem(section)
    has := IsObject(item)
    SUI.Loading := true
    try {
        switch section {
            case "Apps":
                SUI.AppKey.Value := has ? item.Get("Key", "") : ""
                SettingsSetHotkeyControl(SUI.AppHk, SUI.AppKey.Value)
                SUI.AppId.Value := has ? item.Get("ID", "") : ""
                SUI.AppPath.Value := has ? item.Get("Path", "") : ""
                for c in [SUI.AppKey, SUI.AppHk, SUI.AppId, SUI.AppPath]
                    c.Enabled := has
            case "Templates":
                SUI.TplKey.Value := has ? item.Get("Key", "") : ""
                SettingsSetHotkeyControl(SUI.TplHk, SUI.TplKey.Value)
                SUI.TplExt.Value := has ? item.Get("Ext", "") : ""
                SettingsChoose(SUI.TplKind, SettingsKindChoices()[has ? TemplateKind(item) : "text"])
                SettingsChoose(SUI.TplOpen, SettingsOpenChoices()[has ? SettingsOpenKey(item) : ""])
                SUI.TplText.Value := has ? item.Get("Tpl", "") : ""
                SUI.TplSrc.Value := has ? item.Get("Source", "") : ""
                for c in [SUI.TplKey, SUI.TplHk, SUI.TplExt, SUI.TplKind, SUI.TplOpen]
                    c.Enabled := has
                SettingsUpdateTemplateEnables(has)
            case "Workspaces":
                SUI.WsName.Value := has ? item.Get("Name", "") : ""
                SUI.WsKey.Value := has ? item.Get("Key", "") : ""
                SettingsSetHotkeyControl(SUI.WsHk, SUI.WsKey.Value)
                for c in [SUI.WsName, SUI.WsKey, SUI.WsHk]
                    c.Enabled := has
                SUI.Loading := false
                SettingsRefresh("Windows", 1)
                return
            case "Windows":
                SUI.WinId.Value := has ? item.Get("ID", "") : ""
                SettingsChoose(SUI.WinMon, has ? item.Get("Monitor", "primary") : "primary")
                layout := has && item.Has("State") ? item["State"] : "rect"
                SettingsChoose(SUI.WinLayout, layout)
                SUI.WinRect.Value := has && item.Has("Rect") ? SettingsRectText(item["Rect"]) : ""
                SUI.WinPath.Value := has ? item.Get("Path", "") : ""
                for c in [SUI.WinId, SUI.WinMon, SUI.WinLayout, SUI.WinPath]
                    c.Enabled := has
                SUI.WinRect.Enabled := has && layout = "rect"
        }
    } finally {
        SUI.Loading := false
    }
}

SettingsOpenKey(item) {
    mode := StrLower(item.Get("Open", ""))
    return (mode = "code" || mode = "default") ? mode : ""
}

SettingsKindFromLabel(label) {
    for k, l in SettingsKindChoices()
        if (l = label)
            return k
    return "text"
}

SettingsOpenFromLabel(label) {
    for k, l in SettingsOpenChoices()
        if (l = label)
            return k
    return ""
}

SettingsUpdateTemplateEnables(has := true) {
    kind := SettingsKindFromLabel(SUI.TplKind.Text)
    SUI.TplText.Enabled := has && kind = "text"
    SUI.TplSrc.Enabled := has && kind = "file"
    SUI.TplSrcBtn.Enabled := has && kind = "file"
}

SettingsFormChanged(section) {
    if SUI.Loading
        return
    item := SettingsSelectedItem(section, &row)
    if !IsObject(item)
        return
    switch section {
        case "Apps":
            item["Key"] := Trim(SUI.AppKey.Value)
            item["ID"] := Trim(SUI.AppId.Value)
            item["Path"] := Trim(SUI.AppPath.Value)
        case "Templates":
            item["Key"] := Trim(SUI.TplKey.Value)
            ext := Trim(SUI.TplExt.Value)
            if (ext != "" && SubStr(ext, 1, 1) != ".")
                ext := "." ext
            item["Ext"] := ext
            item["Kind"] := SettingsKindFromLabel(SUI.TplKind.Text)
            open := SettingsOpenFromLabel(SUI.TplOpen.Text)
            if (open = "")
                item.Has("Open") ? item.Delete("Open") : 0
            else
                item["Open"] := open
            item["Tpl"] := SUI.TplText.Value
            src := Trim(SUI.TplSrc.Value)
            if (src = "")
                item.Has("Source") ? item.Delete("Source") : 0
            else
                item["Source"] := src
            SettingsUpdateTemplateEnables()
        case "Workspaces":
            item["Name"] := Trim(SUI.WsName.Value)
            item["Key"] := Trim(SUI.WsKey.Value)
        case "Windows":
            item["ID"] := Trim(SUI.WinId.Value)
            item["Monitor"] := SUI.WinMon.Text
            item["Path"] := Trim(SUI.WinPath.Value)
            layout := SUI.WinLayout.Text
            if (layout = "rect") {
                item.Has("State") ? item.Delete("State") : 0
                rect := SettingsParseRect(SUI.WinRect.Value)
                if IsObject(rect)
                    item["Rect"] := rect
                else if !item.Has("Rect")
                    item["Rect"] := [0, 0, 1, 1]
                SUI.WinRect.Enabled := true
            } else {
                item["State"] := layout
                item.Has("Rect") ? item.Delete("Rect") : 0
                SUI.WinRect.Enabled := false
            }
    }
    SettingsRefreshRow(section, row)
    SettingsSetDirty(true)
}

; "x,y,w,h" -> [x,y,w,h] of numbers in 0..1, or "" when invalid.
SettingsParseRect(text) {
    parts := StrSplit(RegExReplace(text, "\s"), ",")
    if (parts.Length != 4)
        return ""
    out := []
    for p in parts {
        if !IsNumber(p) || p < 0 || p > 1
            return ""
        out.Push(p + 0)
    }
    return out
}

; ---------------- List actions ----------------

SettingsListAdd(section) {
    list := SettingsList(section)
    if !IsObject(list)
        return
    switch section {
        case "Apps":
            list.Push(Map("Key", "", "ID", "", "Path", ""))
        case "Templates":
            list.Push(Map("Key", "", "Ext", ".docx", "Kind", "shellnew", "Tpl", ""))
        case "Workspaces":
            list.Push(Map("Key", SettingsNextWorkspaceKey(), "Name", "新工作区", "Windows", [], "Focus", 1, "Timeout", 15000))
        default:
            return
    }
    SettingsRefresh(section, list.Length)
    SettingsSetDirty(true)
}

SettingsNextWorkspaceKey() {
    used := Map()
    for ws in SUI.Draft["Workspaces"]
        used[CanonicalHotkey(ws.Get("Key", ""))] := true
    loop 9
        if !used.Has(CanonicalHotkey("^!" A_Index))
            return "^!" A_Index
    return ""
}

SettingsListDelete(section) {
    item := SettingsSelectedItem(section, &row)
    if !IsObject(item)
        return
    if (section = "Workspaces" && item["Windows"].Length > 0) {
        if (GuiMsgBox(SUI.Gui, "删除工作区「" item.Get("Name", "") "」？", "设置", "YesNo Icon?") = "No")
            return
    }
    SettingsList(section).RemoveAt(row)
    SettingsRefresh(section, row)
    SettingsSetDirty(true)
}

SettingsListMove(section, delta) {
    item := SettingsSelectedItem(section, &row)
    if !IsObject(item)
        return
    list := SettingsList(section)
    target := row + delta
    if (target < 1 || target > list.Length)
        return
    list.RemoveAt(row)
    list.InsertAt(target, item)
    SettingsRefresh(section, target)
    SettingsSetDirty(true)
}

SettingsBrowseFile(edit, filter) {
    SUI.Gui.Opt("+OwnDialogs")
    start := Trim(edit.Value)
    path := FileSelect(1, start != "" ? start : A_Desktop, "选择文件", filter)
    if (path = "")
        return
    edit.Value := path
}

; ---------------- Window picking ----------------

SettingsStartPick(callback) {
    if SUI.Picking
        return
    SUI.Picking := true
    SUI.PickDown := false
    SUI.PickCb := callback
    SUI.Gui.Hide()
    Tip("在目标窗口上单击左键选中它，Esc 取消", 0)
    SetTimer(SettingsPickPoll, 30)
    Hotkey("$*Esc", SettingsPickCancel, "On")
}

SettingsStopPick() {
    SUI.Picking := false
    SetTimer(SettingsPickPoll, 0)
    try Hotkey("$*Esc", "Off")
    UiToastHide()
}

SettingsPickCancel(*) {
    SettingsStopPick()
    ReshowGui(SUI.Gui)
}

SettingsPickPoll() {
    if !IsObject(SUI) || !SUI.Picking
        return
    if GetKeyState("LButton", "P") {
        SUI.PickDown := true
        return
    }
    if !SUI.PickDown
        return
    MouseGetPos(, , &under)
    SettingsStopPick()
    Sleep(60)
    hwnd := under
    if !hwnd || !IsManageableWindow(hwnd) {
        fg := WinExist("A")
        hwnd := (fg && IsManageableWindow(fg)) ? fg : 0
    }
    cb := SUI.PickCb
    ReshowGui(SUI.Gui)
    if !hwnd || hwnd = SUI.Gui.Hwnd {
        Tip("无法添加该窗口（桌面、任务栏、工具窗口不能添加）")
        return
    }
    cb(hwnd)
}

SettingsPickApp() {
    if !IsObject(SettingsSelectedItem("Apps"))
        SettingsListAdd("Apps")
    SettingsStartPick(SettingsOnAppPicked)
}

SettingsOnAppPicked(hwnd) {
    item := SettingsSelectedItem("Apps", &row)
    if !IsObject(item)
        return
    try item["ID"] := "ahk_exe " WinGetProcessName(hwnd)
    path := ""
    try path := WinGetProcessPath(hwnd)
    if (path != "")
        item["Path"] := path
    SettingsRefreshRow("Apps", row)
    SettingsLoadForm("Apps")
    SettingsSetDirty(true)
    if IsWindowElevated(hwnd)
        Tip("注意：该窗口以管理员身份运行，脚本可能无法控制它", 3000)
    else
        Tip("已填入: " item["ID"])
}

SettingsEnsureWorkspace() {
    if !IsObject(SettingsCurrentWorkspace())
        SettingsListAdd("Workspaces")
    return SettingsCurrentWorkspace()
}

SettingsPickWorkspaceWindow() {
    SettingsEnsureWorkspace()
    SettingsStartPick(SettingsAddWorkspaceWindow)
}

; Adds the first normal window directly below the settings window in z-order.
SettingsAddWindowBelow() {
    SettingsEnsureWorkspace()
    hwnd := SUI.Gui.Hwnd
    loop 200 {
        hwnd := DllCall("GetWindow", "ptr", hwnd, "uint", 2, "ptr") ; GW_HWNDNEXT
        if !hwnd
            break
        if IsManageableWindow(hwnd) && WinGetMinMax(hwnd) != -1 {
            SettingsAddWorkspaceWindow(hwnd)
            return
        }
    }
    Tip("设置窗口下方没有可添加的窗口")
}

SettingsAddWorkspaceWindow(hwnd) {
    ws := SettingsCurrentWorkspace()
    if !IsObject(ws)
        return
    entry := CaptureEntryFromHwnd(hwnd)
    if !IsObject(entry) {
        Tip("无法采集该窗口（最小化的窗口请先还原）")
        return
    }
    m := WindowEntryToMap(entry)
    title := ""
    try title := WinGetTitle(hwnd)
    if (title != "")
        m["_Title"] := title
    ws["Windows"].Push(m)
    SettingsRefresh("Windows", ws["Windows"].Length)
    SettingsSetDirty(true)
    if entry.HasProp("_Elevated")
        Tip("已添加，但该窗口以管理员身份运行，工作区可能无法移动它", 3000)
    else
        Tip("已添加: " SubStr(title, 1, 40))
}

SettingsTestWorkspace() {
    ws := SettingsCurrentWorkspace()
    if !IsObject(ws) || ws["Windows"].Length = 0 {
        GuiMsgBox(SUI.Gui, "请先选择一个包含窗口的工作区。", "测试布局", "Icon!")
        return
    }
    test := DeepCloneMap(ws)
    test["Key"] := "__test__"
    for w in test["Windows"]
        w.Has("_Title") ? w.Delete("_Title") : 0
    ActivateWorkspace(MapToObj(test))
}

; ---------------- Settings tab ----------------

SettingsLoadSettingsTab() {
    s := SUI.Draft["Settings"]
    SUI.Loading := true
    SUI.SetSwitch.Value := s["SwitchThreshold"]
    snap := ""
    for i, r in s["SnapRatios"]
        snap .= (i > 1 ? ", " : "") SettingsNum(r)
    SUI.SetSnap.Value := snap
    SUI.SetCenter.Value := SettingsNum(s["CenterRatio"])
    SUI.SetCaps.Value := s["CapsNav"] ? 1 : 0
    SUI.SetTranslate.Value := s["Translate"] ? 1 : 0
    SettingsChoose(SUI.SetTrFrom, TranslateLabelFromCode(s["TranslateFrom"], true))
    SettingsChoose(SUI.SetTrTo, TranslateLabelFromCode(s["TranslateTo"], false))
    SettingsChoose(SUI.SetTrEngine, TranslateEngineLabel(s["TranslateEngine"]))
    SUI.SetTrStatus.Value := ""
    SUI.Loading := false
}

SettingsTestTranslate() {
    if !IsObject(SUI)
        return
    SUI.SetTrStatus.Value := "测试中…"
    from := TranslateCodeFromLabel(SUI.SetTrFrom.Text, "auto")
    to := TranslateCodeFromLabel(SUI.SetTrTo.Text, "zh-CN")
    TranslateAsync("Hello, world", from, to, SettingsOnTestTranslateDone, TranslateEngineCode(SUI.SetTrEngine.Text))
}

SettingsOnTestTranslateDone(res) {
    if !IsObject(SUI)
        return
    try SUI.SetTrStatus.Value := res.Ok ? ("成功（" res.Engine " · " TranslateRouteLabel() "）: " res.Text) : res.Error
}

SettingsApplySettingsTab(errors) {
    s := SUI.Draft["Settings"]
    v := Trim(SUI.SetSwitch.Value)
    if IsInteger(v) && v >= 100 && v <= 5000
        s["SwitchThreshold"] := Integer(v)
    else
        errors.Push("设置：连按间隔需为 100–5000 的整数")
    ratios := []
    for p in StrSplit(SUI.SetSnap.Value, ",") {
        p := Trim(p)
        if (p = "")
            continue
        if !IsNumber(p) || p <= 0 || p >= 1 {
            errors.Push("设置：吸附比例需为 0–1 之间的数字，问题值: " p)
            ratios := ""
            break
        }
        ratios.Push(p + 0)
    }
    if IsObject(ratios) {
        if ratios.Length
            s["SnapRatios"] := ratios
        else
            errors.Push("设置：至少需要一个吸附比例")
    }
    c := Trim(SUI.SetCenter.Value)
    if IsNumber(c) && c > 0 && c <= 1
        s["CenterRatio"] := c + 0
    else
        errors.Push("设置：居中比例需为 0–1 之间的数字")
    s["CapsNav"] := SUI.SetCaps.Value ? 1 : 0
    s["Translate"] := SUI.SetTranslate.Value ? 1 : 0
    s["TranslateFrom"] := TranslateCodeFromLabel(SUI.SetTrFrom.Text, "auto")
    s["TranslateTo"] := TranslateCodeFromLabel(SUI.SetTrTo.Text, "zh-CN")
    s["TranslateEngine"] := TranslateEngineCode(SUI.SetTrEngine.Text)
}

; ---------------- Save / close ----------------

SettingsLooksLikeLocalPath(path) {
    return path != "" && !(path ~= "^[a-zA-Z][\w+.-]*://") && InStr(path, "\")
}

SettingsSave() {
    loop {
        SettingsCollectIssues(&errors, &warnings, &missingPaths)
        if (errors.Length > 0) {
            ShowIssuesDialog(SUI.Gui, "无法保存", "请先修正以下问题：", errors, ["返回修改"])
            return
        }
        if (warnings.Length = 0)
            break
        buttons := missingPaths ? ["仍然保存", "自动补全路径", "返回修改"] : ["仍然保存", "返回修改"]
        answer := ShowIssuesDialog(SUI.Gui, "保存前检查", "以下问题不会阻止保存：", warnings, buttons)
        if (answer = "仍然保存")
            break
        if (answer != "自动补全路径")
            return
        filled := SettingsAutoFillPaths()
        Tip(filled ? "已补全 " filled " 个启动路径" : "没有找到正在运行的对应程序，请先打开它们")
        if !filled
            return
    }
    SettingsStopPick()
    Suspend(false)
    SaveConfigAndReload(SUI.Draft)
}

; Fills empty workspace window Paths from running windows that match the entry ID.
SettingsAutoFillPaths() {
    filled := 0
    for ws in SUI.Draft["Workspaces"] {
        for w in ws["Windows"] {
            if (Trim(w.Get("Path", "")) != "")
                continue
            try list := WinGetList(w["ID"])
            catch
                continue
            for hwnd in list {
                if !IsManageableWindow(hwnd)
                    continue
                try {
                    w["Path"] := WinGetProcessPath(hwnd)
                    filled++
                    break
                }
            }
        }
    }
    if filled {
        SettingsLoadForm("Windows")
        SettingsSetDirty(true)
    }
    return filled
}

SettingsCollectIssues(&errors, &warnings, &missingPaths) {
    errors := []
    warnings := []
    missingPaths := 0
    draft := SUI.Draft
    SettingsApplySettingsTab(errors)
    if (draft["Settings"]["TranslateFrom"] != "auto"
        && StrLower(draft["Settings"]["TranslateFrom"]) = StrLower(draft["Settings"]["TranslateTo"]))
        warnings.Push("设置：划词翻译的原语言与目标语言相同（" draft["Settings"]["TranslateTo"] "）")
    for p in CollectHotkeyProblems(draft)
        errors.Push(p.Message)

    for i, a in draft["Apps"] {
        if (Trim(a.Get("ID", "")) = "")
            errors.Push("应用 第 " i " 行缺少窗口 ID")
        path := ExpandEnvVars(a.Get("Path", ""))
        if SettingsLooksLikeLocalPath(path) && !FileExist(path)
            warnings.Push("应用 第 " i " 行路径不存在: " path)
    }
    for i, t in draft["Templates"] {
        ext := t.Get("Ext", "")
        if !(ext ~= "^\.[^\\/:*?`"<>|\s.]+$")
            errors.Push("模板 第 " i " 行扩展名无效: " ext)
        kind := TemplateKind(t)
        if (kind = "file") {
            src := ExpandEnvVars(t.Get("Source", ""))
            if (src = "" || !FileExist(src))
                errors.Push("模板 第 " i " 行模板文件不存在: " src)
        }
        if (kind != "text" && t.Has("Tpl"))
            t.Delete("Tpl")
        if (kind != "file" && t.Has("Source"))
            t.Delete("Source")
    }
    for i, ws in draft["Workspaces"] {
        name := ws.Get("Name", "")
        if (ws["Windows"].Length = 0)
            warnings.Push("工作区「" name "」没有窗口，热键不会生效")
        for j, w in ws["Windows"] {
            if (Trim(w.Get("ID", "")) = "")
                errors.Push("工作区「" name "」第 " j " 个窗口缺少 ID")
            path := ExpandEnvVars(w.Get("Path", ""))
            if (path = "") {
                missingPaths++
                warnings.Push("工作区「" name "」第 " j " 个窗口没有启动路径（程序未打开时会失败）")
            } else if SettingsLooksLikeLocalPath(path) && !FileExist(path)
                warnings.Push("工作区「" name "」第 " j " 个窗口路径不存在: " path)
        }
    }
}

SettingsClose() {
    global SUI
    if !IsObject(SUI)
        return true
    if SUI.Dirty {
        if (GuiMsgBox(SUI.Gui, "放弃未保存的修改？", "设置", "YesNo Icon?") = "No")
            return true
    }
    SettingsStopPick()
    Suspend(false)
    g := SUI.Gui
    SUI := ""
    try g.Destroy()
    return true
}
