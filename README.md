# Window Manager 工具包

这是一个基于 AutoHotkey v2 的窗口效率工具。配置写在同目录的 `Config.json` 里，脚本启动时读入并绑定热键。没有图形设置界面。

它做这些事：

- 用热键唤起、轮换或新开常用软件
- 把当前窗口贴边、居中、最大化、置顶或关闭
- 在多个任务窗口之间循环切换
- 在资源管理器里按模板新建文件
- 按住 CapsLock，用 `hjkl` 移动光标（类似 Vim）
- 用热键拉起一整套 Workspace，把多个软件摆到一块或多块屏幕上

## 怎么开始用

1. 安装 [AutoHotkey v2](https://www.autohotkey.com/)，双击 `window.ahk`。也可以运行编译好的 `WindowManager.exe`。
2. `Config.json` 必须和正在运行的脚本或 exe 放在同一个文件夹。改的是别的副本时，热键不会变。
3. 改完 `Config.json` 后，按 `Alt + 反引号` 重启。反引号是美式键盘数字行最左边、和 `~` 同一颗键。重启没有窗口，只会短鸣一声。鸣声没出现，说明热键没触发，多半是当前软件先吃掉了这个组合。
4. 托盘里只保留一份。开着两份时，热键会抢来抢去。

热键字符和键盘的对应关系：

| 写法 | 含义 | 例子 |
| --- | --- | --- |
| `!` | Alt | `!v` = Alt+V |
| `^` | Ctrl | `^!1` = Ctrl+Alt+1 |
| `+` | Shift | `+CapsLock` = Shift+CapsLock |
| `#` | Win | `#e` = Win+E |

## 每天会用到的热键

这些热键写死在脚本里，不在 `Config.json` 中。

### 摆放当前窗口

- `Alt + Up`：最大化。
- `Alt + Down`：按 `CenterRatio` 缩小后放到当前屏幕正中。窗口如果是最大化或最小化，会先还原。
- `Alt + Left` / `Alt + Right`：贴到当前屏幕的左缘或右缘，高度铺满工作区。每按一次，宽度在 `SnapRatios` 里循环，默认是 61.8%、50%、38.2%。左右两边各自记次数，互不影响。
- `Alt + A`：切换「总在最前」。屏幕上会短暂显示已置顶或已取消。
- `Alt + X`：关闭当前窗口。这是单个窗口，不是整个 Workspace。

贴边和居中都按**当前窗口所在屏幕的工作区**计算（避开任务栏），并补偿窗口四周的隐形边框。窗口被挪到另一块分辨率或缩放不同的屏幕时，会再量一次边框，避免外接屏上偏大、偏小或留缝。

### 在已打开的窗口之间切换

`Alt + F` 在当前任务窗口之间轮换：有标题、可见、不是工具窗口、也没有最小化的窗口。桌面、任务栏和搜索界面会被跳过。

连续按才算同一次轮换。两次按键间隔超过 `SwitchThreshold`（默认 800 毫秒）后，从头再数。

### 重启

`Alt + 反引号` 重新加载本脚本或本 exe，并重新读取 `Config.json`。

## Caps 导航层

CapsLock 的系统功能被关掉了：单按不会切换大小写，指示灯也不会因为这个键亮起。

按住 Caps 不放：

| 按键 | 效果 |
| --- | --- |
| `H` `J` `K` `L` | 左、下、上、右 |
| `U` | 退格 |
| `O` | End |
| `P` | Home |
| 其它字母 | 被吃掉，不会打进文本框 |

`Shift + Caps` 才是切换大小写。大写锁定已经开着时，再按 Caps 组合键不会来回拨动大小写状态，因此不会弹出系统的大小写提示。

## 用热键打开软件

`Config.json` 的 `Apps` 里每一项是一个软件。`Key` 是热键，`ID` 用来找已经打开的窗口，`Path` 是找不到窗口时用来启动的程序或快捷方式。

按这个热键时：

1. 一个窗口都没有：用 `Path` 启动。
2. 当前窗口就是这个软件：再按一次会把它最小化。如果这个窗口已经置顶，并且同软件还有别的窗口，则改为切到下一个，不会最小化。只剩一个且已置顶时，只提示「只有一个窗口」。
3. 当前窗口是别的软件：激活这个软件最近用过的下一个窗口。窗口若是最小化的，会先还原。
4. 按住 `N` 再按这个热键：忽略已有窗口，再开一个新实例。

例如配置里的 `!v` 是 Alt+V 打开 VS Code，`!g` 是 Alt+G 打开 Chrome。这些键以你自己的 `Config.json` 为准。

## 在资源管理器里新建文件

`Templates` 里每一项是一种新文件。热键**只在资源管理器窗口里有效**。焦点在桌面或其它程序上时会提示你先切到资源管理器。

流程：

1. 按下模板热键，例如 `Ctrl+Alt+M`（`^!m`）新建 Markdown。
2. 输入文件名，不要带扩展名。留空则用 `NewFile`。名字里不能有 `\ / : * ? " < > |`。
3. 文件出现在资源管理器当前打开的那个文件夹。已存在同名文件时不会覆盖。
4. 模板里的 `{{Name}}` 换成文件名，`{{Time}}` 换成当时的 `yyyy-MM-dd HH:mm`。
5. 写完后优先用 `code -r` 在 VS Code 里打开；本机没有 `code` 命令时，交给系统默认程序。

JSON 里的换行写成 `\n`。反斜杠要写成 `\\`。

## Workspace：一套屏幕布局

一个 Workspace 是一组窗口和它们该待的位置。按下它的 `Key` 后：

1. 每个条目先按 `ID` 找已经打开的窗口。同一个 `ID` 写了多次（例如两个 Chrome）时，每个条目分到不同窗口，不会抢同一个。
2. 找不到就用 `Path` 启动，然后在后台等窗口出现。这段时间其它热键仍然能用。屏幕上会显示进度，例如 `Workspace Research: 2/3`。
3. 找到之后按 `Monitor` 和 `Rect` 摆放。超过 `Timeout`（默认 15 秒）还没出现的条目会在提示里标失败。
4. 全部完成后，激活 `Focus` 指定的第几个窗口。`Focus` 从 1 数，`1` 就是 `Windows` 数组的第一项。

当前这份配置里，`Ctrl+Alt+1`（`^!1`）是 Research：

- 主屏：Cursor 最大化
- 右屏左半：Zotero
- 右屏右半：Obsidian 的 `Article` 库
- 摆完后焦点回到 Cursor

### 隐藏、再打开、关闭

- **再按同一个热键**：这套窗口还在、而且至少有一个没有最小化时，会把它们全部最小化。这就是「隐藏工作区」。
- **再按一次**：窗口已最小化或已经被你关掉时，会重新摆放。缺的软件会再启动。
- **`Ctrl+Alt+X`**：关闭**最近一次拉起**的那个 Workspace 里的窗口。程序若有未保存内容，可能会先问你要不要保存。`Alt+X` 只关当前这一个窗口，两者不同。

隐藏状态只记在当前这次运行里。用 `Alt+反引号` 重启之后，第一次按 Workspace 热键是摆放，不是隐藏。

### 屏幕和位置怎么写

`Monitor`：

- `primary`：主屏
- `left`：最左边的屏
- `right`：最右边的屏
- `"1"`、`"2"`、`"3"`，或数字 `1`：按屏幕左边缘从左往右数的第 N 块

指定的屏不存在时退回主屏。只有一块屏幕时，`right` 也会落到这块屏幕上，窗口会叠在一起。

`Rect` 是 `[x, y, w, h]`，相对这块屏幕**工作区**的比例，一般在 0 到 1 之间：

- `[0, 0, 1, 1]`：铺满工作区（省略 `Rect` 时也是这样）
- `[0, 0, 0.5, 1]`：左半边
- `[0.5, 0, 0.5, 1]`：右半边
- `[0, 0, 0.618, 1]`：左侧约 61.8% 宽、上下铺满

`State` 可以是 `normal`（默认）、`max`、`min`。写了 `max` 或 `min` 时忽略 `Rect`，但会先把窗口挪到目标屏，再最大化或最小化，避免最大化到错误的屏幕上。

`Args` 可选，原样接在 `Path` 后面作为启动参数。

### 不想手算比例时

把窗口用鼠标摆到满意的位置，按 `Ctrl+Alt+Shift+W`。剪贴板里会出现一条 JSON，包含 `ahk_exe ...`、屏幕名和 `Rect`。补上 `Path`，贴进 `Windows` 数组，再按 `Alt+反引号` 重新加载。

最大化的窗口会记成 `"State": "max"`。最小化的窗口要先还原再采集。

### 同一个软件开着多个库或窗口

`ahk_exe Obsidian.exe` 会命中任意一个 Obsidian 窗口。要锁定某个库，把窗口标题里稳定的那一段和进程名写在一起。标题在前，进程名在后：

```json
{
  "ID": "- Article - Obsidian ahk_exe Obsidian.exe",
  "Path": "obsidian://open?vault=Article",
  "Monitor": "right",
  "Rect": [0.5, 0, 0.5, 1]
}
```

`Path` 用 `obsidian://open?vault=库名` 时，Obsidian 没开或开的是别的库，也会去打开这个库。库名要和 Obsidian 里显示的名字一致，区分大小写与空格。

## Config 字段

根对象有四块：`Apps`、`Templates`、`Workspaces`、`Settings`。某一块没写时，使用脚本内建的默认值。JSON 写错时会弹出 `Config Load Error`，热键保持上一次成功加载的状态，直到你改对并重启。

### Apps[]

- `Key`：热键，例如 `!v`
- `ID`：窗口匹配表达式，见下文
- `Path`：没有窗口时启动的 exe、快捷方式或命令

### ID 怎么写、从哪看

优先用进程名或窗口类名，比窗口标题稳。

- `ahk_exe Cursor.exe`：进程名，大小写按任务管理器里的「名称」
- `ahk_class CASCADIA_HOSTING_WINDOW_CLASS`：窗口类名。Windows Terminal 适合用这个，因为它的进程名不一定好认
- `ahk_pid 12345`：进程号，重启程序后会变，一般只用来临时试验
- `ahk_id 0x001F0A2E`：窗口句柄，关掉窗口就失效
- `Visual Studio Code`：标题里的一段文字。标题会变，例如带上文件名之后就可能对不上

可以组合。标题片段在前，条件在后，表示「标题里有这段，并且是这个进程」：

```text
- Article - Obsidian ahk_exe Obsidian.exe
```

查看办法：

- 任务管理器 →「详细信息」→「名称」。看到 `Cursor.exe` 就写 `ahk_exe Cursor.exe`。
- AutoHotkey 自带的 Window Spy：鼠标移到目标窗口上，直接抄 `ahk_exe` 和 `ahk_class`。
- PowerShell：`Get-Process | Sort-Object ProcessName | Select-Object ProcessName`。输出没有 `.exe`，配置里要自己加上。

快捷方式的名字不等于进程名。`Code.lnk` 只适合填进 `Path`；`ID` 仍要写真实的 `Code.exe` 或 `Cursor.exe`。

### Templates[]

- `Key`：热键，例如 `^!m`
- `Ext`：扩展名，必须带点，例如 `.md`
- `Tpl`：文件内容。`{{Name}}`、`{{Time}}` 会在创建时替换

### Settings

- `SwitchThreshold`：毫秒。两次 `Alt+F` 间隔超过它，窗口轮换从第一项重新开始。
- `SnapRatios`：`Alt+Left` / `Alt+Right` 循环使用的宽度比例，相对当前屏幕工作区宽度。
- `CenterRatio`：`Alt+Down` 居中时，窗口宽高占工作区的比例，0 到 1。

### Workspaces[]

- `Key`：拉起、以及再次按下时隐藏的热键
- `Name`：进度提示里显示的名字
- `Windows`：上面说的窗口列表
- `Focus`：可选，摆完后激活第几个，从 1 开始。省略或 `0` 则不额外抢焦点
- `Timeout`：可选，等待新窗口出现的毫秒数，默认 15000

`Windows[]` 的 `ID`、`Path` 与 `Apps` 相同。另外：

- `Monitor`：`primary` / `left` / `right` / 从左数的序号
- `Rect`：可选，`[x, y, w, h]` 比例
- `State`：可选，`normal` / `max` / `min`
- `Args`：可选，启动参数

一份最小例子：

```json
{
  "Key": "^!1",
  "Name": "Coding",
  "Windows": [
    { "ID": "ahk_exe Code.exe", "Path": "C:\\Apps\\Code.lnk", "Monitor": "primary", "Rect": [0, 0, 0.618, 1] },
    { "ID": "ahk_exe chrome.exe", "Path": "C:\\Apps\\Chrome.lnk", "Monitor": "right", "State": "max" }
  ],
  "Focus": 1,
  "Timeout": 15000
}
```
