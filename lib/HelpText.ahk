; Help tab text. Keep it a reference card: one line per key or rule.

HelpText() {
    caps := (IsObject(GlobalConfig) && GlobalConfig.Settings.CapsNav) ? "开" : "关"
    tr := (IsObject(GlobalConfig) && GlobalConfig.Settings.Translate) ? "开" : "关"
    lines := [
        "窗口",
        "  Alt+↑            最大化",
        "  Alt+↓            居中（大小见 设置 > 居中比例）",
        "  Alt+← / Alt+→    贴左 / 贴右，连按轮换宽度",
        "  Alt+A            置顶 / 取消置顶",
        "  Alt+X            关闭当前窗口",
        "  Alt+F            在可见窗口间轮换",
        "",
        "应用（应用页）",
        "  热键             激活 / 轮换该程序窗口；已在前台则最小化；无窗口则按路径启动",
        "  N + 热键         强制新开一个实例",
        "",
        "模板（模板页，在资源管理器或桌面按热键）",
        "  文本内容         写入文本，{{Name}} = 文件名，{{Time}} = 当前时间",
        "  复制文件         复制指定模板文件",
        "  系统空白文档     同右键「新建」，用于 docx / pptx / xlsx",
        "",
        "工作区（工作区页）",
        "  热键             摆放 ↔ 隐藏",
        "  Ctrl+Alt+X       关闭最近一个工作区（原本已开的窗口会先询问）",
        "  Ctrl+Alt+Shift+W 复制当前窗口布局为 JSON",
        "  编排             选工作区 → 点选添加 → 单击目标窗口 → 保存并重载",
        "  比例             x,y,w,h 相对屏幕工作区，0.5,0,0.5,1 = 右半屏",
        "  屏幕             primary / left / right / 从左数第 N 块",
        "",
        "Caps 导航（设置页开关，当前：" caps "）",
        "  Caps+H/J/K/L     ← ↓ ↑ →",
        "  Caps+U / O / P   退格 / End / Home",
        "  Shift+Caps       切换大小写",
        "",
        "划词翻译（Ctrl+Alt+T / 托盘 / 设置页开关，当前：" tr "）",
        "  拖选或双击文字 → 点「译」→ 浮窗显示译文；Esc 或点别处关闭",
        "  引擎             Google（国内需系统代理）/ 微软 Bing（国内可直连）",
        "",
        "系统",
        "  Ctrl+Alt+,       设置",
        "  Ctrl+Alt+W       设置 > 工作区",
        "  Alt+``            重载脚本",
        "  配置文件         " ConfigPath(),
        "  热键无效         检查是否与其它软件冲突；保存时会校验重复与内置冲突",
        "  管理员窗口       需以管理员身份运行本程序才能控制"
    ]
    out := ""
    for line in lines
        out .= line "`r`n"
    return out
}
