; Selection translate: drag-select text -> small "译" icon -> popup (Google / Bing).

global TR := {
    DownX: 0, DownY: 0, DownTime: 0, DownCursor: "", DownHwnd: 0,
    DownWinX: 0, DownWinY: 0, LastUpTime: 0, LastUpX: 0, LastUpY: 0,
    DoubleClick: false, Active: false, SrcHwnd: 0,
    IconGui: "", PopupGui: "", PopupEdit: "", PopupCopy: "", PopupAnchor: "", PopupSource: "",
    LastTranslation: "", Req: "", ReqStart: 0, ReqTimeout: 8000, ReqCb: "", ReqTick: "", Bing: ""
}

TranslateLanguages(includeAuto := true) {
    list := []
    if includeAuto
        list.Push({ Code: "auto", Label: "自动检测 (auto)" })
    for pair in [
        ["zh-CN", "中文简体 (zh-CN)"],
        ["zh-TW", "中文繁体 (zh-TW)"],
        ["en", "英语 (en)"],
        ["ja", "日语 (ja)"],
        ["ko", "韩语 (ko)"],
        ["fr", "法语 (fr)"],
        ["de", "德语 (de)"],
        ["es", "西班牙语 (es)"],
        ["ru", "俄语 (ru)"]
    ]
        list.Push({ Code: pair[1], Label: pair[2] })
    return list
}

TranslateCodeFromLabel(label, fallback := "zh-CN") {
    if RegExMatch(label, "\(([A-Za-z-]+)\)\s*$", &m)
        return m[1]
    for item in TranslateLanguages(true)
        if (item.Code = Trim(label) || item.Label = Trim(label))
            return item.Code
    return fallback
}

TranslateLabelFromCode(code, includeAuto := true) {
    for item in TranslateLanguages(includeAuto)
        if (StrLower(item.Code) = StrLower(Trim(code)))
            return item.Label
    return includeAuto ? "自动检测 (auto)" : "中文简体 (zh-CN)"
}

TranslateEnabled() {
    global GlobalConfig, SUI
    if !IsObject(GlobalConfig) || !GlobalConfig.Settings.Translate
        return false
    if IsObject(SUI) && SUI.Picking
        return false
    return true
}

SyncTranslateTrayCheck() {
    global GlobalConfig
    try {
        if IsObject(GlobalConfig) && GlobalConfig.Settings.Translate
            A_TrayMenu.Check("划词翻译")
        else
            A_TrayMenu.Uncheck("划词翻译")
    }
}

ToggleTranslateFromTray(*) {
    global GlobalConfig, SUI
    next := !(IsObject(GlobalConfig) && GlobalConfig.Settings.Translate)
    if !next {
        HideTranslateIcon()
        CloseTranslatePopup()
    }
    SaveTranslateEnabled(next)
    SyncTranslateTrayCheck()
    if IsObject(SUI) && IsObject(SUI.Gui) {
        try {
            SUI.Draft["Settings"]["Translate"] := next ? 1 : 0
            SUI.SetTranslate.Value := next ? 1 : 0
        }
    }
    Tip("划词翻译已" (next ? "开启" : "关闭"))
}

IsOwnTranslateOrAppWindow(hwnd) {
    global TR, SUI
    if !hwnd
        return true
    for g in [TR.IconGui, TR.PopupGui, IsObject(SUI) ? SUI.Gui : ""]
        if IsObject(g) && g.Hwnd && (hwnd = g.Hwnd || DllCall("IsChild", "ptr", g.Hwnd, "ptr", hwnd, "int"))
            return true
    try {
        if (WinGetPID(hwnd) = ProcessExist())
            return true
    }
    return false
}

#HotIf TranslateEnabled()
~*LButton::TranslateOnMouseDown()
~*LButton Up::TranslateOnMouseUp()
#HotIf

#HotIf TranslatePopupVisible()
~*Esc::CloseTranslatePopup()
#HotIf

TranslatePopupVisible() {
    global TR
    return (IsObject(TR.PopupGui) && TR.PopupGui.Hwnd && DllCall("IsWindowVisible", "ptr", TR.PopupGui.Hwnd, "int"))
        || (IsObject(TR.IconGui) && TR.IconGui.Hwnd && DllCall("IsWindowVisible", "ptr", TR.IconGui.Hwnd, "int"))
}

TranslateOnMouseDown() {
    global TR
    CoordMode("Mouse", "Screen")
    MouseGetPos(&mx, &my, &under)

    if IsObject(TR.IconGui) && TR.IconGui.Hwnd && (under = TR.IconGui.Hwnd || DllCall("IsChild", "ptr", TR.IconGui.Hwnd, "ptr", under, "int")) {
        TR.Active := false
        return
    }
    HideTranslateIcon()

    if IsObject(TR.PopupGui) && TR.PopupGui.Hwnd {
        if (under != TR.PopupGui.Hwnd && !DllCall("IsChild", "ptr", TR.PopupGui.Hwnd, "ptr", under, "int"))
            CloseTranslatePopup()
        else {
            TR.Active := false
            return
        }
    }

    if !under || IsOwnTranslateOrAppWindow(under) || !IsManageableWindow(under) {
        TR.Active := false
        return
    }

    now := A_TickCount
    dblTime := DllCall("GetDoubleClickTime", "uint")
    TR.DoubleClick := (now - TR.LastUpTime <= dblTime)
        && (Abs(mx - TR.LastUpX) <= 6) && (Abs(my - TR.LastUpY) <= 6)
    TR.DownX := mx
    TR.DownY := my
    TR.DownTime := now
    TR.DownCursor := A_Cursor
    TR.DownHwnd := under
    try WinGetPos(&wx, &wy, , , under)
    TR.DownWinX := IsSet(wx) ? wx : 0
    TR.DownWinY := IsSet(wy) ? wy : 0
    TR.Active := true
}

TranslateOnMouseUp() {
    global TR
    if !TR.Active
        return
    TR.Active := false
    CoordMode("Mouse", "Screen")
    MouseGetPos(&mx, &my, &under)
    now := A_TickCount
    TR.LastUpTime := now
    TR.LastUpX := mx
    TR.LastUpY := my

    if !TR.DownHwnd || IsOwnTranslateOrAppWindow(under)
        return

    try {
        WinGetPos(&wx, &wy, , , TR.DownHwnd)
        if (Abs(wx - TR.DownWinX) > 2 || Abs(wy - TR.DownWinY) > 2)
            return
    }

    dist := Sqrt((mx - TR.DownX) ** 2 + (my - TR.DownY) ** 2)
    isDragSelect := (dist >= 8 && (now - TR.DownTime >= 60) && (TR.DownCursor = "IBeam" || A_Cursor = "IBeam"))
    isDblSelect := TR.DoubleClick && (TR.DownCursor = "IBeam" || A_Cursor = "IBeam")
    if !(isDragSelect || isDblSelect)
        return

    TR.SrcHwnd := TR.DownHwnd
    ShowTranslateIcon()
}

ShowTranslateIcon() {
    global TR
    HideTranslateIcon()
    build(g) {
        g.BackColor := "107C10"
        g.MarginX := 0, g.MarginY := 0
        g.SetFont("s10 Bold cWhite", "Microsoft YaHei UI")
        t := g.Add("Text", "x0 y0 w26 h26 Center +0x200", "译")
        t.OnEvent("Click", (*) => TranslateOnIconClick())
    }
    ; WS_EX_NOACTIVATE = 0x08000000 keeps the selection in the target window intact.
    TR.IconGui := NewAppGui("-Caption +ToolWindow +AlwaysOnTop +E0x08000000", "", build)
    ApplyPopupFrame(TR.IconGui.Hwnd, 0x107C10, 3)
    ShowPopupNearMouse(TR.IconGui, 26, 26, 10, 12)
    SetTimer(HideTranslateIcon, -3000)
}

HideTranslateIcon() {
    global TR
    SetTimer(HideTranslateIcon, 0)
    if IsObject(TR.IconGui) {
        g := TR.IconGui
        TR.IconGui := ""
        try g.Destroy()
    }
}

TranslateOnIconClick() {
    global TR
    srcHwnd := TR.SrcHwnd
    HideTranslateIcon()

    text := GetSelectedText(srcHwnd)
    text := Trim(text, " `t`r`n")
    if (text = "") {
        Tip("未获取到选中文字")
        return
    }
    if (StrLen(text) > 1000) {
        Tip("选中文字超过 1000 字，已截断")
        text := SubStr(text, 1, 1000)
    }

    from := GlobalConfig.Settings.TranslateFrom
    to := GlobalConfig.Settings.TranslateTo
    ShowTranslatePopup(text)
    TranslateAsync(text, from, to, (res) => UpdateTranslatePopup(res, to))
}

; Reads the selection via Ctrl+C while preserving the user's clipboard.
GetSelectedText(srcHwnd) {
    saved := ""
    try saved := ClipboardAll()
    try {
        A_Clipboard := ""
        if (srcHwnd && WinExist("ahk_id " srcHwnd) && WinExist("A") != srcHwnd) {
            WinActivate(srcHwnd)
            WinWaitActive(srcHwnd, , 0.25)
        }
        SendInput("^c")
        if !ClipWait(0.6)
            return ""
        return A_Clipboard
    } catch {
        return ""
    } finally {
        SetTimer(() => RestoreClipboard(saved), -80)
    }
}

RestoreClipboard(saved) {
    try A_Clipboard := saved
}

ShowTranslatePopup(sourceText) {
    global TR, GlobalConfig
    CloseTranslatePopup()
    TR.PopupAnchor := PopupAnchorFromMouse()
    TR.PopupSource := sourceText
    TR.LastTranslation := ""
    RenderTranslatePopup("loading", "正在翻译…", TranslateEngineName(GlobalConfig.Settings.TranslateEngine))
}

UpdateTranslatePopup(res, to) {
    global TR
    if !IsObject(TR.PopupGui) || !TR.PopupGui.Hwnd
        return
    if res.Ok {
        TR.LastTranslation := res.Text
        src := res.Detected != "" ? res.Detected : "auto"
        RenderTranslatePopup("ok", res.Text, res.Engine " · " src " → " to)
    } else {
        RenderTranslatePopup("error", res.Error, res.Engine " · 翻译失败")
    }
}

; Rebuilds the card so its height fits the text; the old window is destroyed after the new one shows.
RenderTranslatePopup(kind, body, meta) {
    global TR
    static W := 400, PAD := 16, BODY_Y := 78, MAX_BODY_H := 300
    summary := Trim(RegExReplace(TR.PopupSource, "\s+", " "))
    if (StrLen(summary) > 60)
        summary := SubStr(summary, 1, 58) "…"
    body := StrReplace(StrReplace(body, "`r`n", "`n"), "`n", "`r`n")
    state := { H: 0 }

    build(g) {
        g.BackColor := "FFFFFF"
        g.MarginX := 0, g.MarginY := 0

        g.SetFont("s9 Bold cWhite", "Microsoft YaHei UI")
        g.Add("Text", "x" PAD " y14 w20 h20 Center +0x200 Background107C10", "译")
        g.SetFont("s9 Norm c5F5F5F", "Microsoft YaHei UI")
        g.Add("Text", "x" (PAD + 28) " y15 w" (W - PAD - 28 - 110) " h18 +0xC", meta)

        TR.PopupCopy := ""
        if (kind = "ok") {
            g.SetFont("s9 Norm c107C10", "Microsoft YaHei UI")
            TR.PopupCopy := g.Add("Text", "x" (W - 100) " y15 w52 h18 Right", "复制")
            TR.PopupCopy.OnEvent("Click", (*) => TranslateCopyResult())
        }
        g.SetFont("s10 Norm c8A8A8A", "Segoe UI")
        btnClose := g.Add("Text", "x" (W - PAD - 22) " y12 w22 h22 Center +0x200", "✕")
        btnClose.OnEvent("Click", (*) => CloseTranslatePopup())

        g.SetFont("s9 Norm c8A8A8A", "Microsoft YaHei UI")
        g.Add("Text", "x" PAD " y44 w" (W - 2 * PAD) " h18 +0xC", summary)
        g.Add("Text", "x" PAD " y" (BODY_Y - 10) " w" (W - 2 * PAD) " h1 BackgroundEBEBEB")

        switch kind {
            case "ok": g.SetFont("s11 Norm c1A1A1A", "Microsoft YaHei UI")
            case "error": g.SetFont("s10 Norm cC42B1C", "Microsoft YaHei UI")
            default: g.SetFont("s10 Norm c8A8A8A", "Microsoft YaHei UI")
        }
        ; A hidden wrapping Text measures the height the body needs at this width.
        probe := g.Add("Text", "x" PAD " y" BODY_Y " w" (W - 2 * PAD - 2) " Hidden", body)
        probe.GetPos(, , , &needH)
        bodyH := Min(needH, MAX_BODY_H)
        TR.PopupEdit := g.Add("Edit", "x" PAD " y" BODY_Y " w" (W - 2 * PAD) " h" (bodyH + 2)
            " ReadOnly Multi -TabStop -E0x200 BackgroundFFFFFF " (needH > MAX_BODY_H ? "VScroll" : "-VScroll"), body)
        ; EM_SETMARGINS(EC_LEFTMARGIN | EC_RIGHTMARGIN, 0) so the text lines up with the labels above.
        SendMessage(0xD3, 3, 0, TR.PopupEdit)
        state.H := BODY_Y + bodyH + 2 + 16
    }

    old := TR.PopupGui
    g := NewAppGui("-Caption +ToolWindow +AlwaysOnTop +E0x08000000", "WindowManager 翻译", build)
    ApplyPopupFrame(g.Hwnd, 0xE0E0E0)
    TR.PopupGui := g
    ShowPopupAt(g, W, state.H, TR.PopupAnchor, 8, 10)
    if IsObject(old)
        try old.Destroy()
}

TranslateCopyResult() {
    global TR
    if (TR.LastTranslation = "")
        return
    A_Clipboard := TR.LastTranslation
    try TR.PopupCopy.Value := "已复制"
    SetTimer(ResetTranslateCopyLabel, -1200)
}

ResetTranslateCopyLabel() {
    global TR
    if IsObject(TR.PopupCopy)
        try TR.PopupCopy.Value := "复制"
}

CloseTranslatePopup(*) {
    global TR
    CancelTranslateRequest()
    TR.PopupCopy := ""
    if IsObject(TR.PopupGui) {
        g := TR.PopupGui
        TR.PopupGui := ""
        try g.Destroy()
    }
}

CancelTranslateRequest() {
    global TR
    if TR.ReqTick {
        SetTimer(TR.ReqTick, 0)
        TR.ReqTick := ""
    }
    if IsObject(TR.Req) {
        try TR.Req.Abort()
        TR.Req := ""
    }
}

; ---------------- Engines ----------------

TranslateEngines() {
    return [
        { Code: "google", Name: "Google", Label: "Google 翻译（免费；国内需开系统代理）" },
        { Code: "bing", Name: "微软翻译", Label: "微软翻译 Bing（免费；国内可直连）" }
    ]
}

TranslateEngineCode(labelOrCode) {
    for item in TranslateEngines()
        if (item.Label = labelOrCode || item.Code = labelOrCode)
            return item.Code
    return "google"
}

TranslateEngineLabel(code) {
    for item in TranslateEngines()
        if (item.Code = code)
            return item.Label
    return TranslateEngines()[1].Label
}

TranslateEngineName(code) {
    for item in TranslateEngines()
        if (item.Code = code)
            return item.Name
    return "Google"
}

; Language codes are stored in Google form; other engines use their own codes.
TranslateLangFor(engine, code) {
    static maps := Map(
        "bing", Map("auto", "auto-detect", "zh-CN", "zh-Hans", "zh-TW", "zh-Hant")
    )
    m := maps.Get(engine, "")
    return (IsObject(m) && m.Has(code)) ? m[code] : code
}

TranslateFail(msg) {
    return { Ok: false, Text: "", Detected: "", Error: msg }
}

; Calls callback({ Ok, Text, Detected, Engine, Error }).
; engine omitted = saved setting.
TranslateAsync(text, from, to, callback, engine := "") {
    global GlobalConfig
    CancelTranslateRequest()
    if (engine = "")
        engine := GlobalConfig.Settings.TranslateEngine
    if (from = "")
        from := "auto"
    if (to = "")
        to := "zh-CN"
    name := TranslateEngineName(engine)
    done(res) {
        res.Engine := name
        callback(res)
    }
    if (engine = "bing")
        BingTranslate(text, from, to, done)
    else
        GoogleTranslate(text, from, to, done)
}

TranslateNetError(name, r) {
    hint := (name = "Google") ? "直连不通时请开启系统代理，或改用微软翻译。" : "请检查网络。"
    return (r.Error = "timeout" ? "连接 " name " 超时" : "无法连接 " name) "（" TranslateRouteLabel() "）。" hint
}

; ---- Google (free gtx endpoint) ----

GoogleTranslate(text, from, to, done) {
    url := "https://translate.googleapis.com/translate_a/single?client=gtx"
        . "&sl=" UrlEncodeUtf8(from)
        . "&tl=" UrlEncodeUtf8(to)
        . "&dt=t&q=" UrlEncodeUtf8(text)
    TranslateHttp("GET", url, "", Map(), (r) => done(GoogleResult(r)))
}

GoogleResult(r) {
    if !r.Ok
        return TranslateFail(TranslateNetError("Google", r))
    if (r.Status = 429)
        return TranslateFail("Google 请求过于频繁（HTTP 429），请稍后再试，或改用微软翻译。")
    if (r.Status != 200)
        return TranslateFail("Google 返回 HTTP " r.Status)
    return ParseGoogleTranslateJson(r.Body)
}

; ---- Bing (bing.com/translator web endpoint; session token lives ~1h) ----
; cn.bing.com serves the same translator worldwide and is reachable from mainland China.

BingTranslate(text, from, to, done, retried := false) {
    global TR
    if !IsObject(TR.Bing) || A_TickCount >= TR.Bing.Expire {
        TranslateHttp("GET", "https://cn.bing.com/translator", "", Map(),
            (r) => BingOnSession(r, text, from, to, done, retried))
        return
    }
    b := TR.Bing
    b.Seq += 1
    url := "https://cn.bing.com/ttranslatev3?isVertical=1&IG=" b.IG "&IID=" b.IID "." b.Seq
    body := "fromLang=" UrlEncodeUtf8(TranslateLangFor("bing", from))
        . "&to=" UrlEncodeUtf8(TranslateLangFor("bing", to))
        . "&text=" UrlEncodeUtf8(text)
        . "&token=" UrlEncodeUtf8(b.Token)
        . "&key=" b.Key
    headers := Map("Content-Type", "application/x-www-form-urlencoded", "Referer", "https://cn.bing.com/translator")
    TranslateHttp("POST", url, body, headers, (r) => BingOnResult(r, text, from, to, done, retried))
}

BingOnSession(r, text, from, to, done, retried) {
    global TR
    if !r.Ok
        return done(TranslateFail(TranslateNetError("微软翻译", r)))
    html := r.Body
    if (r.Status != 200 || !RegExMatch(html, 'IG:"([^"]+)"', &ig)
        || !RegExMatch(html, 'params_AbusePreventionHelper\s*=\s*\[(\d+),"([^"]+)",(\d+)', &ap))
        return done(TranslateFail("微软翻译会话获取失败（HTTP " r.Status "）"))
    iid := RegExMatch(html, 'data-iid="([^"]+)"', &m) ? m[1] : "translator.5023"
    ttl := Min(Integer(ap[3]), 3600000)
    TR.Bing := { IG: ig[1], IID: iid, Key: ap[1], Token: ap[2], Expire: A_TickCount + ttl - 60000, Seq: 0 }
    BingTranslate(text, from, to, done, retried)
}

BingOnResult(r, text, from, to, done, retried) {
    global TR
    if !r.Ok
        return done(TranslateFail(TranslateNetError("微软翻译", r)))
    res := (r.Status = 200) ? ParseBingTranslateJson(r.Body) : ""
    if IsObject(res) && res.Ok
        return done(res)
    TR.Bing := ""
    if !retried
        return BingTranslate(text, from, to, done, true)
    done(IsObject(res) ? res : TranslateFail("微软翻译返回 HTTP " r.Status))
}

ParseBingTranslateJson(body) {
    try {
        data := JSON.parse(body)
        if !(data is Array) || data.Length < 1 || !(data[1] is Map)
            return TranslateFail("微软翻译返回格式无法解析")
        item := data[1]
        out := ""
        if item.Has("translations") && (item["translations"] is Array) && item["translations"].Length
            out := String(item["translations"][1].Get("text", ""))
        detected := ""
        if item.Has("detectedLanguage") && (item["detectedLanguage"] is Map)
            detected := String(item["detectedLanguage"].Get("language", ""))
        if (out = "")
            return TranslateFail("微软翻译返回译文为空")
        return { Ok: true, Text: out, Detected: detected, Error: "" }
    } catch Any as e {
        return TranslateFail("解析微软译文失败: " e.Message)
    }
}

; ---------------- HTTP ----------------

; Async WinHttp request (one at a time) through the system proxy; onDone({ Ok, Status, Body, Error }).
TranslateHttp(method, url, body, headers, onDone, timeoutMs := 8000) {
    global TR
    CancelTranslateRequest()
    try {
        req := ComObject("WinHttp.WinHttpRequest.5.1")
        proxy := SystemProxyServer()
        if (proxy != "")
            req.SetProxy(2, proxy)
        req.Open(method, url, true)
        req.SetRequestHeader("User-Agent", "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36 Edg/130.0.0.0")
        for k, v in headers
            req.SetRequestHeader(k, v)
        if (body = "")
            req.Send()
        else
            req.Send(body)
    } catch Any as e {
        onDone({ Ok: false, Status: 0, Body: "", Error: "无法发起请求: " e.Message })
        return
    }
    TR.Req := req
    TR.ReqStart := A_TickCount
    TR.ReqTimeout := timeoutMs
    TR.ReqCb := onDone
    TR.ReqTick := TranslatePollRequest
    SetTimer(TR.ReqTick, 60)
}

WinHttpUtf8Body(req) {
    arr := req.ResponseBody
    size := arr.MaxIndex() + 1
    if (size <= 0)
        return ""
    pData := NumGet(ComObjValue(arr), 8 + A_PtrSize, "ptr")
    return StrGet(pData, size, "UTF-8")
}

; WinHttp ignores the Windows proxy setting, so read it ourselves; empty = direct connection.
SystemProxyServer() {
    static regKey := "HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings"
    proxy := ""
    try {
        if RegRead(regKey, "ProxyEnable")
            proxy := RegRead(regKey, "ProxyServer")
    }
    proxy := Trim(RegExReplace(proxy, "i)^https?://"))
    if InStr(proxy, ";") {
        if RegExMatch(proxy, "i)(?:https|http)=([^;]+)", &m)
            proxy := m[1]
        else
            proxy := StrSplit(proxy, ";")[1]
    }
    return proxy
}

TranslateRouteLabel() {
    proxy := SystemProxyServer()
    return proxy != "" ? "系统代理 " proxy : "直连"
}

TranslatePollRequest() {
    global TR
    req := TR.Req
    cb := TR.ReqCb
    if !IsObject(req) {
        CancelTranslateRequest()
        return
    }
    if (A_TickCount - TR.ReqStart > TR.ReqTimeout) {
        CancelTranslateRequest()
        cb({ Ok: false, Status: 0, Body: "", Error: "timeout" })
        return
    }
    try {
        if !req.WaitForResponse(0)
            return
        status := req.Status
        body := WinHttpUtf8Body(req)
    } catch Any as e {
        CancelTranslateRequest()
        cb({ Ok: false, Status: 0, Body: "", Error: "connect" })
        return
    }
    CancelTranslateRequest()
    cb({ Ok: true, Status: status, Body: body, Error: "" })
}

ParseGoogleTranslateJson(body) {
    try {
        data := JSON.parse(body)
        if !(data is Array) || data.Length < 1 || !(data[1] is Array)
            return TranslateFail("Google 返回格式无法解析")
        out := ""
        for seg in data[1]
            if (seg is Array) && seg.Length >= 1 && seg[1] != ""
                out .= String(seg[1])
        detected := (data.Length >= 3 && !(data[3] is Array) && !(data[3] is Map)) ? String(data[3]) : ""
        if (out = "")
            return TranslateFail("Google 返回译文为空")
        return { Ok: true, Text: out, Detected: detected, Error: "" }
    } catch Any as e {
        return TranslateFail("解析 Google 译文失败: " e.Message)
    }
}

UrlEncodeUtf8(str) {
    if (str = "")
        return ""
    len := StrPut(str, "UTF-8") - 1
    if (len <= 0)
        return ""
    buf := Buffer(len)
    StrPut(str, buf, len, "UTF-8")
    out := ""
    loop len {
        b := NumGet(buf, A_Index - 1, "uchar")
        if ((b >= 0x30 && b <= 0x39) || (b >= 0x41 && b <= 0x5A) || (b >= 0x61 && b <= 0x7A)
            || b = 0x2D || b = 0x5F || b = 0x2E || b = 0x7E)
            out .= Chr(b)
        else
            out .= Format("%{:02X}", b)
    }
    return out
}
