; Single owner of Config.json: load, normalize, save (atomic replace).
; The UI edits a Map draft; runtime code reads GlobalConfig (plain objects).

ConfigPath() {
    return A_ScriptDir . "\Config.json"
}

DefaultConfigMap() {
    return Map(
        "Apps", [
            Map("Key", "!t", "ID", "ahk_class CASCADIA_HOSTING_WINDOW_CLASS", "Path", "wt.exe")
        ],
        "Templates", [
            Map("Key", "^!m", "Ext", ".md", "Tpl", "# {{Name}}`n`nCreated: {{Time}}`n`n"),
            Map("Key", "^!d", "Ext", ".docx", "Open", "default")
        ],
        "Settings", Map(
            "SwitchThreshold", 800,
            "SnapRatios", [0.618, 0.5, 0.382],
            "CenterRatio", 0.7,
            "CapsNav", 1,
            "Translate", 1,
            "TranslateFrom", "auto",
            "TranslateTo", "zh-CN",
            "TranslateEngine", "google",
            "FirstRunDone", 0
        ),
        "Workspaces", []
    )
}

; Returns a normalized Map. Missing file is created from defaults.
; Throws on unreadable / malformed JSON so callers never save over a broken file.
LoadConfigMap() {
    path := ConfigPath()
    if !FileExist(path) {
        cfg := NormalizeConfigMap(DefaultConfigMap())
        WriteConfigFile(cfg)
        return cfg
    }
    text := FileRead(path, "UTF-8")
    if (Trim(text, " `t`r`n") = "")
        return NormalizeConfigMap(DefaultConfigMap())
    data := JSON.parse(text)
    if !(data is Map)
        throw Error("Config root must be an object")
    return NormalizeConfigMap(data)
}

; Fills GlobalConfig from disk. Falls back to defaults on error.
LoadConfig() {
    global GlobalConfig
    try {
        cfg := LoadConfigMap()
    } catch Any as e {
        GuiMsgBox("", "Config.json 读取失败，本次使用默认配置。`n`n" e.Message, "读取配置失败")
        cfg := NormalizeConfigMap(DefaultConfigMap())
    }
    GlobalConfig := MapToObj(cfg)
    return cfg
}

NormalizeConfigMap(cfg) {
    defaults := DefaultConfigMap()
    out := Map()
    for k, v in cfg
        out[k] := v

    for listKey in ["Apps", "Templates", "Workspaces"] {
        src := (out.Has(listKey) && out[listKey] is Array) ? out[listKey] : []
        items := []
        for item in src
            if (item is Map)
                items.Push(item)
        out[listKey] := items
    }

    settings := (out.Has("Settings") && out["Settings"] is Map) ? out["Settings"] : Map()
    defSet := defaults["Settings"]
    settings["SwitchThreshold"] := ToNumberOr(settings.Get("SwitchThreshold", ""), defSet["SwitchThreshold"])
    settings["CenterRatio"] := ToNumberOr(settings.Get("CenterRatio", ""), defSet["CenterRatio"])
    ratios := []
    if settings.Has("SnapRatios") && settings["SnapRatios"] is Array
        for r in settings["SnapRatios"]
            if IsNumber(r)
                ratios.Push(r + 0)
    settings["SnapRatios"] := ratios.Length ? ratios : defSet["SnapRatios"]
    for key in ConfigBoolSettings()
        settings[key] := ToBool(settings.Get(key, defSet[key]))
    for key in ["TranslateFrom", "TranslateTo", "TranslateEngine"] {
        val := Trim(String(settings.Get(key, defSet[key])))
        settings[key] := (val = "") ? defSet[key] : val
    }
    if !RegExMatch(settings["TranslateEngine"], "^(google|bing)$")
        settings["TranslateEngine"] := defSet["TranslateEngine"]
    if settings.Has("TranslateProxy")
        settings.Delete("TranslateProxy")
    out["Settings"] := settings

    for app in out["Apps"]
        for f in ["Key", "ID", "Path"]
            app[f] := String(app.Get(f, ""))

    for tpl in out["Templates"] {
        tpl["Key"] := String(tpl.Get("Key", ""))
        tpl["Ext"] := String(tpl.Get("Ext", ""))
    }

    for ws in out["Workspaces"] {
        ws["Key"] := String(ws.Get("Key", ""))
        ws["Name"] := String(ws.Get("Name", ws["Key"]))
        ws["Focus"] := ToNumberOr(ws.Get("Focus", ""), 1)
        ws["Timeout"] := ToNumberOr(ws.Get("Timeout", ""), 15000)
        wins := []
        if ws.Has("Windows") && ws["Windows"] is Array
            for w in ws["Windows"]
                if (w is Map)
                    wins.Push(NormalizeWindowEntryMap(w))
        ws["Windows"] := wins
    }
    return out
}

NormalizeWindowEntryMap(w) {
    m := Map(
        "ID", String(w.Get("ID", "")),
        "Path", String(w.Get("Path", "")),
        "Monitor", String(w.Get("Monitor", "primary"))
    )
    if w.Has("Args") && w["Args"] != ""
        m["Args"] := String(w["Args"])
    st := StrLower(String(w.Get("State", "")))
    if (st != "" && st != "normal") {
        m["State"] := st
        return m
    }
    rect := w.Get("Rect", "")
    if (rect is Array) && rect.Length >= 4 {
        r := []
        loop 4
            r.Push(ToNumberOr(rect[A_Index], A_Index <= 2 ? 0 : 1))
        m["Rect"] := r
    } else
        m["Rect"] := [0, 0, 1, 1]
    return m
}

ToNumberOr(v, fallback) {
    return IsNumber(v) ? v + 0 : fallback
}

ConfigBoolSettings() {
    return ["CapsNav", "Translate", "FirstRunDone"]
}

; Accepts 1/0, "true"/"false" and JSON.true/JSON.false; returns 1 or 0.
ToBool(v) {
    if IsObject(v)
        return (v == JSON.true) ? 1 : 0
    if IsNumber(v)
        return v ? 1 : 0
    return (StrLower(Trim(String(v))) = "true") ? 1 : 0
}

; Converts a captured entry object ({ID, Path, Monitor, State|Rect}) to a config Map.
WindowEntryToMap(entry) {
    if (entry is Map)
        return NormalizeWindowEntryMap(entry)
    m := Map()
    for k in ["ID", "Path", "Monitor", "State", "Rect", "Args"]
        if entry.HasProp(k)
            m[k] := entry.%k%
    return NormalizeWindowEntryMap(m)
}

; Writes Config.json via temp file + move. The previous file is replaced, not copied to .bak.
WriteConfigFile(cfg) {
    path := ConfigPath()
    tmp := path . ".tmp"
    data := NormalizeConfigMap(cfg)
    ; Write booleans as JSON true/false on a copy; the in-memory config keeps 1/0.
    data["Settings"] := DeepCloneMap(data["Settings"])
    for key in ConfigBoolSettings()
        data["Settings"][key] := data["Settings"][key] ? JSON.true : JSON.false
    out := JSON.stringify(data, , "  ")
    if FileExist(tmp)
        FileDelete(tmp)
    FileAppend(out, tmp, "UTF-8")
    ; Re-parse what we wrote so a serializer bug can never replace a good config.
    JSON.parse(FileRead(tmp, "UTF-8"))
    FileMove(tmp, path, true)
}

; Saves and reloads the script. Returns false (and shows why) on failure.
SaveConfigAndReload(cfg) {
    try {
        WriteConfigFile(cfg)
    } catch Any as e {
        GuiMsgBox(IsObject(SUI) ? SUI.Gui : "", "保存 Config.json 失败：`n`n" e.Message, "保存失败")
        return false
    }
    Tip("配置已保存，正在重载…", 800)
    Sleep(300)
    Reload()
    return true
}

; Persists Settings.FirstRunDone without reloading. Silently skips a broken config.
MarkFirstRunDone() {
    global GlobalConfig
    try {
        cfg := LoadConfigMap()
        cfg["Settings"]["FirstRunDone"] := 1
        WriteConfigFile(cfg)
        GlobalConfig.Settings.FirstRunDone := 1
    }
}

; Persists Settings.Translate without reloading and updates in-memory GlobalConfig.
SaveTranslateEnabled(enabled) {
    global GlobalConfig
    val := enabled ? 1 : 0
    if IsObject(GlobalConfig)
        GlobalConfig.Settings.Translate := val
    try {
        cfg := LoadConfigMap()
        cfg["Settings"]["Translate"] := val
        WriteConfigFile(cfg)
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

DeepCloneMap(value) {
    if (value is Map) {
        m := Map()
        for k, v in value
            m[k] := DeepCloneMap(v)
        return m
    }
    if (value is Array) {
        arr := []
        for item in value
            arr.Push(DeepCloneMap(item))
        return arr
    }
    return value
}
