# Window Manager 工具包

这是一个基于 AutoHotkey v2 的轻量级窗口效率工具，主要功能包括：

- 通过热键激活应用 / 启动应用实例
- 窗口布局操作（贴边、居中、最大化、关闭）
- 循环切换任务窗口
- 在资源管理器中按模板创建文件
- 基于 CapsLock 的导航层（类似 Vim 的光标移动）

## 运行要求

- Windows 10/11
- 运行脚本或 exe 的同目录下存在 `Config.json`

## 内置热键

- `Alt + x`：关闭当前窗口
- `Alt + Up`：最大化当前窗口
- `Alt + Down`：居中当前窗口
- `Alt + Left / Right`：按比例循环贴边到左/右侧
- `Alt + a`：切换窗口置顶状态
- `Alt + f`：循环切换可切换窗口
- `Alt + 反引号`（美式键盘：数字行左侧、与 `~` 同物理键；源码热键为 `!vkC0`）：**重启本脚本或编译后的 exe**（`Reload()`，无额外弹窗；触发时会短鸣一声便于确认已执行）

Caps 导航层：

- `Caps + h/j/k/l`：左/下/上/右
- `Caps + u`：退格（Backspace）
- `Caps + o`：End
- `Caps + p`：Home
- `Shift + Caps`：切换 CapsLock 大小写状态
- 按住 Caps 时，未映射的字母键会被拦截（不输出字符）

应用激活行为：

- 每个 `Apps[].Key` 会绑定到 `SmartActivate(ID, Path)`
- 如果该 `ID` 匹配到窗口：
  - 按热键会激活或在同组窗口中轮换
- 如果没有匹配窗口：
  - 会通过 `Path` 启动应用
- 按应用热键时如果同时按住 `n`，会强制新开实例

模板创建行为：

- 每个 `Templates[].Key` 会在当前活动资源管理器路径中创建文件
- 支持占位符：
  - `{{Name}}`：用户输入的文件名
  - `{{Time}}`：当前时间（`yyyy-MM-dd HH:mm`）

## Config 字段说明

`Config.json` 根对象支持：

- `Apps`（数组）
- `Templates`（数组）
- `Settings`（对象）

### Apps[]

每个项包含：

- `Key`（字符串）：AutoHotkey 热键字符串，例如 `!v`、`^!g`
- `ID`（字符串）：窗口匹配表达式（WinTitle 语法）
- `Path`（字符串）：当无匹配窗口时用于启动的路径或命令

`ID` 常见写法：

- `ahk_exe Code.exe`
- `ahk_class CASCADIA_HOSTING_WINDOW_CLASS`
- `ahk_pid 12345`
- `ahk_id 0x001F0A2E`
- 直接写标题关键字，例如 `Visual Studio Code`

#### 如何获取 `ID`

`ID` 建议优先填写 `ahk_exe xxx.exe` 或 `ahk_class xxx`，稳定性更好。可用以下方式获取：

- 任务管理器（最简单）：
  - 打开任务管理器 -> `详细信息` -> 查看 `名称` 列
  - 例如看到 `Code.exe`，则可写 `ahk_exe Code.exe`
- AutoHotkey Window Spy（最准确）：
  - 打开 Window Spy，把鼠标放到目标窗口上
  - 直接读取并填入 `ahk_exe` / `ahk_class`
- PowerShell（批量查看）：
  - 运行：`Get-Process | Sort-Object ProcessName | Select-Object ProcessName`
  - 输出是无后缀名（如 `Code`），配置里写成 `Code.exe`

注意：

- 快捷方式名不一定等于真实进程名（`.lnk` 名称仅供参考）
- 某些应用更适合用 `ahk_class` 匹配
- 用标题关键字也可匹配，但容易受标题变化影响

### Templates[]

每个项包含：

- `Key`（字符串）：触发热键
- `Ext`（字符串）：文件扩展名（需包含前导点），例如 `.md`
- `Tpl`（字符串）：文件模板内容（JSON 中使用 `\n` 表示换行）

### Settings

- `SwitchThreshold`（数字，毫秒）：
  - 两次 `Alt+f` 间隔超过该值时，窗口轮换索引会重置
- `SnapRatios`（数字数组）：
  - `Alt+Left/Right` 贴边时使用的宽度比例列表
- `CenterRatio`（数字，0-1）：
  - 居中窗口时使用的宽高缩放比例


