; New-file templates: text, copy-from-file, or the system "New > ..." (ShellNew) document.
; Template fields: Key, Ext, Kind ("text" | "file" | "shellnew", optional),
; Tpl (text) | Source (file to copy), Open ("code" | "default", optional).

TemplateTextExtensions() {
    static exts := ".md .txt .py .cpp .c .h .hpp .js .ts .json .ahk .ps1 .bat .html .css .tex .yaml .yml .xml .csv .ini"
    return exts
}

TemplateKind(tpl) {
    kind := StrLower(TemplateField(tpl, "Kind"))
    if (kind = "text" || kind = "file" || kind = "shellnew")
        return kind
    if (TemplateField(tpl, "Source") != "")
        return "file"
    if (TemplateField(tpl, "Tpl") != "")
        return "text"
    ext := StrLower(TemplateField(tpl, "Ext"))
    return InStr(" " TemplateTextExtensions() " ", " " ext " ") ? "text" : "shellnew"
}

TemplateOpenMode(tpl) {
    mode := StrLower(TemplateField(tpl, "Open"))
    if (mode = "code" || mode = "default")
        return mode
    return TemplateKind(tpl) = "text" ? "code" : "default"
}

TemplateField(tpl, name) {
    if (tpl is Map)
        return String(tpl.Get(name, ""))
    return tpl.HasProp(name) ? String(tpl.%name%) : ""
}

NewFileFromTemplate(tpl) {
    try {
        ext := TemplateField(tpl, "Ext")
        if (SubStr(ext, 1, 1) != ".")
            ext := "." ext
        targetDir := GetActiveExplorerFolder()
        if (targetDir = "") {
            MsgBox("请在资源管理器窗口或桌面中使用此快捷键。", "新建文件", 48)
            return
        }

        answer := InputBox("文件名（不含扩展名）:", "新建 " ext, "w320 h130")
        if (answer.Result = "Cancel")
            return
        name := Trim(answer.Value) = "" ? "NewFile" : Trim(answer.Value)
        if (name ~= '[\\/:*?"<>|]') || (name ~= "i)^(CON|PRN|AUX|NUL|COM\d|LPT\d)$") {
            MsgBox("文件名包含非法字符或是系统保留名。", "新建文件", 16)
            return
        }
        fullPath := targetDir "\" name ext
        if FileExist(fullPath) {
            MsgBox("文件已存在：`n" fullPath, "新建文件", 48)
            return
        }

        switch TemplateKind(tpl) {
            case "text":
                content := TemplateField(tpl, "Tpl")
                content := StrReplace(content, "{{Name}}", name)
                content := StrReplace(content, "{{Time}}", FormatTime(, "yyyy-MM-dd HH:mm"))
                FileAppend(content, fullPath, "UTF-8")
            case "file":
                src := ExpandEnvVars(TemplateField(tpl, "Source"))
                if !FileExist(src)
                    throw Error("模板文件不存在: " src)
                FileCopy(src, fullPath)
            default:
                CreateShellNewFile(ext, fullPath)
        }
        OpenCreatedFile(fullPath, TemplateOpenMode(tpl))
    } catch Any as e {
        NotifyError("新建文件失败: " e.Message)
    }
}

OpenCreatedFile(path, mode) {
    if (mode = "code") {
        try {
            Run('code -r "' path '"', , "Hide")
            return
        }
    }
    Run('"' path '"')
}

; Uses the same registry data Explorer's "New" menu uses (HKCR\.ext[\ProgID]\ShellNew).
CreateShellNewFile(ext, fullPath) {
    keys := []
    progId := ""
    try progId := RegRead("HKCR\" ext)
    if (progId != "")
        keys.Push("HKCR\" ext "\" progId "\ShellNew")
    keys.Push("HKCR\" ext "\ShellNew")
    loop reg "HKCR\" ext, "K" {
        if (A_LoopRegName != progId)
            keys.Push("HKCR\" ext "\" A_LoopRegName "\ShellNew")
    }

    for key in keys {
        fileName := ""
        try fileName := RegRead(key, "FileName")
        if (fileName != "") {
            src := ResolveShellNewTemplate(ExpandEnvVars(fileName))
            if (src != "") {
                FileCopy(src, fullPath)
                return
            }
        }
        isNull := false
        try {
            RegRead(key, "NullFile")
            isNull := true
        }
        if isNull {
            FileAppend("", fullPath)
            return
        }
    }
    throw Error("系统没有 " ext " 的空白文档模板，请在设置里为该模板指定「复制文件」。")
}

ResolveShellNewTemplate(fileName) {
    if FileExist(fileName)
        return fileName
    for dir in [A_AppData "\Microsoft\Windows\Templates", A_WinDir "\ShellNew"] {
        p := dir "\" fileName
        if FileExist(p)
            return p
    }
    return ""
}

ExpandEnvVars(s) {
    buf := Buffer(4096 * 2, 0)
    if DllCall("ExpandEnvironmentStringsW", "str", s, "ptr", buf, "uint", 4096)
        return StrGet(buf)
    return s
}

; Folder of the active Explorer window (tab-aware on Windows 11), or the desktop.
GetActiveExplorerFolder() {
    hwnd := WinExist("A")
    if !hwnd
        return ""
    cls := WinGetClass(hwnd)
    if (cls = "Progman" || cls = "WorkerW")
        return A_Desktop
    if (cls != "CabinetWClass" && cls != "ExploreWClass")
        return ""

    activeTab := 0
    try activeTab := ControlGetHwnd("ShellTabWindowClass1", hwnd)
    static IID_IShellBrowser := "{000214E2-0000-0000-C000-000000000046}"
    for w in ComObject("Shell.Application").Windows {
        try {
            if (w.HWND != hwnd)
                continue
            if activeTab {
                sb := ComObjQuery(w, IID_IShellBrowser, IID_IShellBrowser)
                ComCall(3, sb, "uint*", &thisTab := 0)
                if (thisTab != activeTab)
                    continue
            }
            path := w.Document.Folder.Self.Path
            return DirExist(path) ? path : ""
        }
    }
    return ""
}
