# <img src="assets/icon.png" width="28" height="28" align="top" style="vertical-align: -4px;"> WindowManager

Windows 快捷键驱动的桌面效率工具。基于 AutoHotkey v2，提供窗口平铺与居中、应用快速切换、多显示器工作区编排、资源管理器新建文件模板、CapsLock 导航层与划词翻译。

## 快速开始

- 直接运行 [Releases](https://github.com/wrongtrojan/window_ahk/releases) 中的 `WindowManager.exe`，或使用 [AutoHotkey v2](https://www.autohotkey.com/) 运行 `WindowManager.ahk`（两者不要同时运行）。
- 首次启动会在同目录生成默认 `Config.json` 并打开帮助页。
- 按 `Ctrl+Alt+,` 或双击托盘图标打开设置窗口，所有热键与参数均可直接编辑。

## 默认快捷键

### 窗口控制

| 热键 | 作用 |
| --- | --- |
| `Alt+↑` | 最大化当前窗口 |
| `Alt+↓` | 居中当前窗口（默认占屏 `0.7`） |
| `Alt+←` / `Alt+→` | 贴左 / 贴右，连续按下在 `0.618 / 0.5 / 0.382` 宽度间轮换 |
| `Alt+A` | 切换当前窗口置顶 |
| `Alt+X` | 关闭当前窗口 |
| `Alt+F` | 在可见窗口间轮换 |

### 工作区、翻译与系统

| 热键 | 作用 |
| --- | --- |
| `Ctrl+Alt+,` | 打开设置窗口 |
| `Ctrl+Alt+W` | 打开设置窗口「工作区」页 |
| `Ctrl+Alt+X` | 关闭最近激活的工作区 |
| `Ctrl+Alt+Shift+W` | 采集当前窗口布局并复制为 JSON |
| `Ctrl+Alt+T` | 划词翻译开 / 关（同托盘菜单「划词翻译」） |
| ``Alt+` `` | 重载配置与脚本 |

### CapsLock 导航层

在「设置」页可独立开关。开启时单按 `CapsLock` 不切换大小写，按住 `CapsLock` 组合以下按键：

| 热键 | 作用 |
| --- | --- |
| `Caps+H / J / K / L` | `←` `↓` `↑` `→` |
| `Caps+U / O / P` | `Backspace` / `End` / `Home` |
| `Shift+Caps` | 切换大小写锁定 |

## 核心功能

### 应用切换

为常用程序绑定全局热键，单键完成三种状态切换：

1. **未运行**：按配置的 `Path` 启动程序、快捷方式或 URL。
2. **在后台**：激活窗口；同一程序有多个窗口时依次轮换。
3. **已在前台**：最小化窗口（若窗口处于置顶状态且存在多个实例，则切到下一个）。
4. **强制新开**：按住 `N` 再按热键，直接启动新实例。

在设置窗口可通过「从窗口拾取」点击目标窗口自动填入进程识别符与启动路径。

### 多屏工作区

将一组窗口的所属屏幕（`primary` / `left` / `right` / 屏幕序号）与位置比例（`[x, y, w, h]` 或 `max` / `min`）保存为一个工作区：

- **一键就位**：按工作区热键复用已有窗口并启动缺失程序，按比例摆放后聚焦指定窗口。
- **再次按下**：一键最小化隐藏该工作区所有窗口；隐藏状态下再按恢复。
- **关闭工作区（`Ctrl+Alt+X`）**：由工作区新启动的窗口直接关闭；打开工作区前就已存在的窗口会弹窗询问一并关闭、最小化或保留。

### 文件模板

在资源管理器当前目录（支持 Win11 多标签）或桌面按下模板热键，输入文件名即可新建文件（同名文件不覆盖）：

- **文本内容（`text`）**：写入预设文本，支持 `{{Name}}`（文件名）与 `{{Time}}`（当前时间）占位符。
- **复制文件（`file`）**：复制指定模板文件（如带排版的 `.docx`）。
- **系统空白文档（`shellnew`）**：调用系统右键「新建」机制生成空白文档，适合 `.docx` / `.pptx` / `.xlsx`。

### 划词翻译

鼠标拖选或双击选中文本后，光标右下角浮出「译」按钮（3 秒无操作自动收起）。点击后读取选中文本（自动保护并恢复原剪贴板内容），在浮窗内展示译文（单次上限 1000 字符），按 `Esc` 或点击外部关闭。

- **引擎**：内置 Google 翻译（国内需系统代理）与微软 Bing 翻译（国内可直连），均免费且无需配置密钥。
- **网络**：自动检测并使用 Windows 系统代理设置，无代理时直连。

## 配置与构建

所有配置保存在程序同目录的 `Config.json` 中。通过设置界面保存时会先校验热键合法性、重复项与内置键冲突，写入临时文件验证通过后再原子替换原文件。

运行 `build.bat` 可将脚本编译为 `dist\WindowManager.exe`（构建脚本会自动停止运行中的旧进程，且不覆盖已有的 `dist\Config.json`）。

<details>
<summary>Config.json 字段与项目结构参考</summary>

### 窗口 ID 匹配写法

| 写法 | 匹配规则 |
| --- | --- |
| `ahk_exe Cursor.exe` | 按进程名匹配（推荐，注意 `.lnk` 只能填在 `Path`） |
| `ahk_class CASCADIA_HOSTING_WINDOW_CLASS` | 按窗口类名匹配 |
| `- Obsidian ahk_exe Obsidian.exe` | 标题片段 + 进程名组合（标题片段在前） |

### Config.json 顶层结构

| 节点 | 主要字段 |
| --- | --- |
| `Settings` | `SwitchThreshold`（`800`）、`SnapRatios`（`[0.618, 0.5, 0.382]`）、`CenterRatio`（`0.7`）、`CapsNav`（`true`）、`Translate`（`true`）、`TranslateFrom`（`"auto"`）、`TranslateTo`（`"zh-CN"`）、`TranslateEngine`（`"google"` / `"bing"`） |
| `Apps[]` | `Key`（热键，如 `"!t"`）、`ID`（窗口匹配符）、`Path`（启动路径） |
| `Templates[]` | `Key`、`Ext`（带点扩展名）、`Kind`（`text` / `file` / `shellnew`）、`Tpl`、`Source`、`Open`（`code` / `default`） |
| `Workspaces[]` | `Key`、`Name`、`Focus`（聚焦序号）、`Timeout`（默认 `15000`）、`Windows[]`（含 `ID`、`Path`、`Monitor`、`Rect` 或 `State`、`Args`） |

热键修饰符写法：`!` Alt，`^` Ctrl，`+` Shift，`#` Win（例如 `^!m` 表示 `Ctrl+Alt+M`）。

### 目录结构

```text
WindowManager.ahk   入口与内置热键绑定
build.bat           编译脚本（输出至 dist\）
Config.json         配置文件
lib\
  Gui.ahk           无边框窗口、卡片、对话框与多屏 DPI 适配
  SettingsUI.ahk    设置界面
  WindowActions.ahk 窗口平铺、居中、置顶、轮换与应用激活
  Workspace.ahk     工作区编排、隐藏与关闭
  Templates.ahk     资源管理器新建文件模板
  Translate.ahk     划词翻译（Google / 微软 Bing）
  ConfigStore.ahk   配置读写与归一化
  Hotkeys.ahk       热键注册与冲突校验
  Monitor.ahk       多显示器工作区与坐标换算
  HelpText.ahk      内置帮助页文本
  JSON.ahk          JSON 解析与序列化
```

</details>

## 常见问题

- **热键无反应**：通常被其他软件占用，或同时运行了 `.exe` 与 `.ahk`。格式有误的热键会在启动时跳过并提示。
- **无法操作管理员权限窗口**：将 `WindowManager.exe` 以管理员身份运行即可。
- **手改 `Config.json` 出现语法错误**：程序会回退至默认配置运行，并禁止打开设置窗口以防覆盖原文件；修正 JSON 后按 ``Alt+` `` 重载即可。
