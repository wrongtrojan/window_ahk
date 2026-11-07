# <img src="assets/icon.png" width="28" height="28" align="top" style="vertical-align: -4px;"> WindowManager

AutoHotkey v2 窗口效率工具：应用热键、窗口贴边、文件模板、多屏工作区。配置存于 `Config.json`，可在设置窗口中编辑。

## 运行

| 方式 | 读取的配置 |
| --- | --- |
| `dist\WindowManager.exe` | `dist\Config.json` |
| `WindowManager.ahk`（需 [AutoHotkey v2](https://www.autohotkey.com/)） | 根目录 `Config.json` |

- 只运行其中一个，两者同时运行会抢热键。重复启动同一个会替换旧实例。
- 首次启动自动打开设置窗口的「帮助」页。
- 构建：`build.bat`。会结束运行中的 exe，不覆盖已有的 `dist\Config.json`；两份配置不一致时输出 `[WARN]`。`dist\` 不纳入 git。旁边没有 `Config.json` 时，exe 首次启动会生成一份默认配置。

## 文件

```text
WindowManager.ahk   入口：启动流程与热键表
build.bat           编译到 dist\
Config.json         配置
assets\             图标
lib\
  ConfigStore.ahk   配置读写（先写临时文件再替换）
  Hotkeys.ahk       热键绑定、校验、冲突检测
  WindowActions.ahk 应用激活、贴边、居中、置顶、窗口轮换
  Monitor.ahk       多屏与 DPI、窗口几何
  Templates.ahk     新建文件模板
  Workspace.ahk     工作区摆放 / 隐藏 / 关闭、窗口采集
  Translate.ahk     划词翻译（译按钮 + 浮窗；Google / 微软）
  Gui.ahk           GUI 公共件（DPI、居中、对话框）
  SettingsUI.ahk    设置窗口
  HelpText.ahk      帮助页正文
  JSON.ahk          第三方 JSON 库
tools\              Ahk2Exe 与基础 exe
```

## 内置热键

| 热键 | 作用 |
| --- | --- |
| `Alt+↑` | 最大化 |
| `Alt+↓` | 居中，大小 = `CenterRatio` |
| `Alt+←` / `Alt+→` | 贴左 / 贴右，连按在 `SnapRatios` 间轮换 |
| `Alt+A` | 置顶切换 |
| `Alt+X` | 关闭当前窗口 |
| `Alt+F` | 在可见窗口间轮换（间隔超过 `SwitchThreshold` 重新计数） |
| `Ctrl+Alt+,` | 设置窗口（托盘图标双击同效） |
| `Ctrl+Alt+W` | 设置窗口 > 工作区 |
| `Ctrl+Alt+X` | 关闭最近一个工作区 |
| `Ctrl+Alt+Shift+W` | 复制当前窗口布局为 JSON |
| `Ctrl+Alt+T` | 划词翻译开 / 关（同托盘菜单「划词翻译」） |
| ``Alt+` `` | 重载 |

配置中的热键不能与上表重复，保存时校验。写法：`!` Alt，`^` Ctrl，`+` Shift，`#` Win，如 `^!m` = Ctrl+Alt+M。

### Caps 导航层（`Settings.CapsNav`）

| 热键 | 作用 |
| --- | --- |
| `Caps+H/J/K/L` | ← ↓ ↑ → |
| `Caps+U` / `O` / `P` | 退格 / End / Home |
| `Shift+Caps` | 切换大小写 |

开启时单按 Caps 不切换大小写；按住 Caps 时未列出的字母被屏蔽。关闭（`false`）后 CapsLock 恢复系统默认。

## 设置窗口

五页：应用、模板、工作区、设置、帮助。修改先存于窗口，「保存并重载」时统一写入。

- **保存校验：** 热键合法性、重复、与内置键冲突、扩展名、模板文件。错误阻止保存；提醒（如路径不存在）可选择仍然保存。工作区窗口缺启动路径时，可点「自动补全路径」，从正在运行的程序补全。
- **写入方式：** 先写临时文件，校验通过后再整体替换 `Config.json`。不保留 `.bak`。
- **显示位置：** 窗口出现在鼠标所在屏幕；缩放与主屏不同的外接屏由系统缩放。

## 应用（`Apps[]`）

| 字段 | 说明 |
| --- | --- |
| `Key` | 热键 |
| `ID` | 窗口匹配，如 `ahk_exe chrome.exe` |
| `Path` | 无窗口时启动的程序、快捷方式或 URL |

按下热键时的行为：

1. 没有窗口：启动 `Path`。
2. 已在前台：最小化。窗口置顶且有多个时，改为切到下一个。
3. 其余情况：激活或轮换该程序的窗口。
4. 按住 `N` 再按热键：新开一个实例。

设置窗口的「从窗口拾取」会自动填写 `ID` 和 `Path`。

### ID 写法

| 写法 | 匹配 |
| --- | --- |
| `ahk_exe Cursor.exe` | 进程名（推荐） |
| `ahk_class CASCADIA_HOSTING_WINDOW_CLASS` | 窗口类 |
| `- Article - Obsidian ahk_exe Obsidian.exe` | 标题片段 + 进程，标题片段在前 |

`.lnk` 只能填在 `Path`，`ID` 必须写真实进程名。可以用 Window Spy 或任务管理器的「详细信息」页查看。

## 模板（`Templates[]`）

在资源管理器或桌面按热键，输入文件名，在当前文件夹新建文件（Win11 多标签时为当前标签）。不会覆盖同名文件。

| 字段 | 说明 |
| --- | --- |
| `Key` | 热键 |
| `Ext` | 扩展名，带点 |
| `Kind` | `text` 文本 / `file` 复制文件 / `shellnew` 系统空白文档（同右键「新建」） |
| `Tpl` | `text` 内容，`{{Name}}` 文件名，`{{Time}}` `yyyy-MM-dd HH:mm` |
| `Source` | `file` 的模板路径，支持环境变量 |
| `Open` | `code`（VS Code）/ `default`（系统默认）；省略时文本用 `code`，其余用 `default` |

例：`{ "Key": "^!d", "Ext": ".docx", "Kind": "shellnew" }`。Office 的 docx、pptx 空白模板本身为 0 字节，Word、PowerPoint 能正常打开。

## 工作区（`Workspaces[]`）

按热键时：按 `ID` 复用已开窗口，没有则用 `Path` 启动并等待（`Timeout`），然后按 `Monitor` 和 `Rect` / `State` 摆放，最后激活第 `Focus` 个窗口。

- 再按一次：隐藏（最小化）；隐藏状态下再按：重新摆放。
- `Ctrl+Alt+X`：工作区启动的窗口直接关闭；原本已开的窗口会先询问关闭、最小化或保留。

**编排步骤：**

1. 按 `Ctrl+Alt+W` 打开工作区页，选择或新增工作区。
2. 点「点选添加」，单击目标窗口；或点「下层窗口」，添加设置窗口下面的那个窗口。
3. 根据需要调整屏幕、布局、比例、顺序。
4. 点「测试布局」预览，再点「保存并重载」。

| 字段 | 说明 |
| --- | --- |
| `Key` / `Name` | 热键 / 名称 |
| `Windows[]` | `ID`、`Path`、`Monitor`、`Rect` 或 `State`、可选 `Args` |
| `Focus` | 完成后激活第几个窗口，`0` 不激活 |
| `Timeout` | 等待新窗口的毫秒数，默认 15000 |
| `Monitor` | `primary` / `left` / `right` / 从左数第 N 块；不存在时回落主屏 |
| `Rect` | `[x, y, w, h]`，相对屏幕工作区的比例，如 `[0.5, 0, 0.5, 1]` 为右半屏 |
| `State` | `max` / `min`，填写后忽略 `Rect` |

## 划词翻译

拖选或双击选中文字后，鼠标右下角出现绿色「译」按钮（3 秒后自动消失）。点击后通过 `Ctrl+C` 读取选中文本（原剪贴板内容自动恢复），请求所选引擎并在浮窗显示译文（单次最多 1000 字）。点击别处或按 `Esc` 关闭浮窗。按 `Ctrl+Alt+T` 随时开关该功能。

| 引擎 | 网络 |
| --- | --- |
| Google | 国内需系统代理 |
| 微软翻译（Bing） | 国内可直连 |

两者均免费、无需账号。

- 可在「设置」页或托盘菜单随时开关，并选择引擎、原语言、目标语言；「测试」按钮用当前选择发一次请求。
- 无需配置网络：Windows 开了系统代理（如 Clash）就走代理，否则直连。

## 设置（`Settings`）

| 字段 | 默认 | 说明 |
| --- | --- | --- |
| `SwitchThreshold` | `800` | `Alt+F` 连按判定间隔（ms） |
| `SnapRatios` | `[0.618, 0.5, 0.382]` | 贴边宽度轮换 |
| `CenterRatio` | `0.7` | 居中窗口占比 |
| `CapsNav` | `true` | Caps 导航层开关 |
| `Translate` | `true` | 划词翻译开关 |
| `TranslateFrom` | `"auto"` | 原语言代码（`auto` 自动检测） |
| `TranslateTo` | `"zh-CN"` | 目标语言代码 |
| `TranslateEngine` | `"google"` | `google` / `bing` |
| `FirstRunDone` | `false` | 首次启动引导是否已显示 |

## 常见问题

- **热键无反应：** 多半被其它软件占用，或同时运行了 exe 和 `.ahk`。配置中写错的热键会被跳过，并在托盘气泡中列出。
- **JSON 写错：** 本次以默认配置运行，设置窗口不会打开（避免覆盖文件）。修正后按 ``Alt+` `` 重载。
- **管理员窗口无法移动：** 以管理员身份运行本程序。
