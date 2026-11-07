; Config-driven hotkey binding, validation, and conflict detection.

; Hotkeys defined directly in window.ahk. Config entries must not reuse these.
ReservedHotkeys() {
    static list := Map(
        "!x", "关闭当前窗口",
        "!Up", "最大化",
        "!Down", "居中",
        "!a", "置顶切换",
        "!Left", "左侧吸附",
        "!Right", "右侧吸附",
        "!vkC0", "重载脚本",
        "!f", "任务窗口轮换",
        "^+!w", "复制窗口布局",
        "^!w", "工作区编排",
        "^!x", "关闭工作区",
        "^!t", "划词翻译开关",
        "^!vkBC", "打开设置",
        "CapsLock", "Caps 层",
        "+CapsLock", "切换大小写"
    )
    return list
}

; Canonical form for comparing hotkeys: modifiers sorted, key lower-cased.
CanonicalHotkey(key) {
    key := Trim(key)
    mods := ""
    while (key != "" && InStr("^!+#<>*~$", SubStr(key, 1, 1)) && StrLen(key) > 1) {
        ch := SubStr(key, 1, 1)
        if InStr("^!+#", ch) && !InStr(mods, ch)
            mods .= ch
        key := SubStr(key, 2)
    }
    sorted := ""
    for m in ["#", "^", "!", "+"]
        if InStr(mods, m)
            sorted .= m
    return sorted . StrLower(key)
}

HotkeyNoop(*) {
}

HotkeyValidateContext(*) {
    return false
}

; True when AutoHotkey accepts the key name. Uses a never-active #HotIf context so
; validating a key that is already bound does not touch the live hotkey.
ValidateHotkey(key) {
    if (Trim(key) = "")
        return false
    HotIf(HotkeyValidateContext)
    try {
        Hotkey(key, HotkeyNoop, "Off")
        ok := true
    } catch {
        ok := false
    }
    HotIf()
    return ok
}

; Returns an array of { Section, Index, Key, Message } describing invalid or conflicting keys.
; cfg is a normalized config Map.
CollectHotkeyProblems(cfg) {
    problems := []
    seen := Map()
    reserved := Map()
    for k, desc in ReservedHotkeys()
        reserved[CanonicalHotkey(k)] := desc

    check(section, label, list) {
        for i, item in list {
            key := Trim(item.Get("Key", ""))
            if (key = "") {
                problems.Push({ Section: section, Index: i, Key: key, Message: label " 第 " i " 行没有热键" })
                continue
            }
            if !ValidateHotkey(key) {
                problems.Push({ Section: section, Index: i, Key: key, Message: label " 第 " i " 行热键无效: " key })
                continue
            }
            c := CanonicalHotkey(key)
            if reserved.Has(c) {
                problems.Push({ Section: section, Index: i, Key: key, Message: label " 第 " i " 行 " key " 与内置功能「" reserved[c] "」冲突" })
                continue
            }
            if seen.Has(c) {
                problems.Push({ Section: section, Index: i, Key: key, Message: label " 第 " i " 行 " key " 与 " seen[c] " 重复" })
                continue
            }
            seen[c] := label " 第 " i " 行"
        }
    }
    check("Apps", "应用", cfg["Apps"])
    check("Templates", "模板", cfg["Templates"])
    check("Workspaces", "工作区", cfg["Workspaces"])
    return problems
}

; Binds Apps / Templates / Workspaces from GlobalConfig. Bad entries are skipped and reported once.
BindAllConfigHotkeys() {
    global GlobalConfig
    failures := []
    reserved := Map()
    for k, desc in ReservedHotkeys()
        reserved[CanonicalHotkey(k)] := desc

    bind(key, fn, label) {
        if (key = "")
            return
        if reserved.Has(CanonicalHotkey(key)) {
            failures.Push(label " " key "（与内置功能冲突）")
            return
        }
        try
            Hotkey(key, fn, "On")
        catch Any as e
            failures.Push(label " " key "（" e.Message "）")
    }

    for app in GlobalConfig.Apps
        bind(app.Key, MakeAppHandler(app), "应用")
    for tpl in GlobalConfig.Templates
        bind(tpl.Key, MakeTemplateHandler(tpl), "模板")
    for ws in GlobalConfig.Workspaces
        if ws.HasProp("Windows") && ws.Windows.Length > 0
            bind(ws.Key, MakeWorkspaceHandler(ws), "工作区")

    if (failures.Length > 0) {
        msg := ""
        for f in failures
            msg .= f "`n"
        TrayTip("以下热键未绑定：`n" msg, "WindowManager", 2)
    }
}

MakeAppHandler(app) {
    return (*) => GetKeyState("n", "P") ? RunNewInstance(app.Path) : SmartActivate(app.ID, app.Path)
}

MakeTemplateHandler(tpl) {
    return (*) => NewFileFromTemplate(tpl)
}

MakeWorkspaceHandler(ws) {
    return (*) => ToggleWorkspace(ws)
}
