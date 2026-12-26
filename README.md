<div align="center">

<img src="web/assets/normal/arrow-128.png" alt="常服，眨眼微笑" width="118"> &nbsp; <img src="web/assets/summer/arrow-128.png" alt="夏日，眨眼微笑" width="118">

# 羽毛笔 · La Pluma Cursor Studio

**Windows Q 版鼠标指针** · 常服与夏日双皮肤 · 17 种系统状态 · 5 档尺寸

[下载 V2.2 指针包](https://github.com/fypklanfanqie/La-Pluma-mouse-cursor/releases/download/v2.2.0/La-Pluma-Cursors-v2.2.0.zip)　·　[查看发布说明](https://github.com/fypklanfanqie/La-Pluma-mouse-cursor/releases/latest)　·　[真机测试记录](docs/windows-test.md)

</div>

把鼠标移到输入框、链接或窗口边缘，羽毛笔会跟着系统指针切换姿势。正常选择保留眨眼微笑的表情，点击位置由黑白功能图标指示。每款均为静态 CUR，角色表情不会循环播放。

## 从 64 px 试起

1. 下载上面的 ZIP，在资源管理器中选 **全部解压**。保留文件夹结构。
2. 双击 **`Start Cursor Studio.cmd`**。保持终端打开，在浏览器里确认标题含 **V2.2**，右上角显示 **Windows 本地连接**。
3. 点击 **64**，再点 **常服** 或 **夏日**。每次选择都会立即更新当前用户的系统指针。想看更显眼的效果，切换到 **128**。
4. 查看按钮下方的实测值。例如「系统箭头实测 128 px，17/17 项与源文件一致」。把鼠标移到桌面或资源管理器，检查正常选择。

| 常服 · 64 px | 夏日 · 128 px |
| :---: | :---: |
| [![常服皮肤和五档尺寸按钮](docs/control.png)](docs/control.png) | [![夏日皮肤和五档尺寸按钮](docs/summer-control.png)](docs/summer-control.png) |

以上为离线预览截图，点击可放大。直接打开 `web/index.html` 时，全局应用与恢复按钮会置灰。双击 CMD 启动后才可修改 Windows 设置。

## 五档尺寸对照

每一格都直接引用对应尺寸的透明 PNG。浏览器缩放和屏幕 DPI 会影响页面显示。尺寸是包含透明边缘的整张光标位图宽高，实际点击点在箭头尖端。

| 皮肤 | 32 | 48 | 64 | 128 | 256 |
| :--- | :---: | :---: | :---: | :---: | :---: |
| 常服 | <img src="web/assets/normal/arrow-32.png" width="32" alt="常服 32 px"> | <img src="web/assets/normal/arrow-48.png" width="48" alt="常服 48 px"> | <img src="web/assets/normal/arrow-64.png" width="64" alt="常服 64 px"> | <img src="web/assets/normal/arrow-128.png" width="128" alt="常服 128 px"> | <img src="web/assets/normal/arrow-256.png" width="256" alt="常服 256 px"> |
| 夏日 | <img src="web/assets/summer/arrow-32.png" width="32" alt="夏日 32 px"> | <img src="web/assets/summer/arrow-48.png" width="48" alt="夏日 48 px"> | <img src="web/assets/summer/arrow-64.png" width="64" alt="夏日 64 px"> | <img src="web/assets/summer/arrow-128.png" width="128" alt="夏日 128 px"> | <img src="web/assets/summer/arrow-256.png" width="256" alt="夏日 256 px"> |

**32 / 48** 适合希望少遮挡文字的场景。**64 / 128** 能更清楚地看到人物。**256** 便于演示，可能遮挡小按钮附近的内容。

## 认识 17 种指针

### 常服 · 战术

[![常服图鉴，展示正常、文本、链接、后台运行、窗口调整等全部 17 种状态](docs/normal.png)](docs/normal.png)

### 夏日 · 晴空

[![夏日图鉴，展示全部 17 种系统状态](docs/summer.png)](docs/summer.png)

### 怎么看点击位置

在控制台下方选择状态，勾选 **显示点击热点**。红色十字代表实际点击位置，坐标从图片左上角开始计算。下图中夏日 128 px 的「链接选择」热点为 **(20, 6)**，位于食指尖。点击图鉴卡片只切换预览，使用时由 Windows 或应用决定当前角色。

[![夏日链接选择，右侧红十字标出食指尖的点击热点](docs/hotspot.png)](docs/hotspot.png)

## 保留、恢复与排查

- **保留**　点击页面底部的「关闭本地助手（保留当前指针）」，再关闭标签页。单独关标签页可能留下终端进程。
- **恢复**　点击「恢复原指针」或双击 **`Restore Previous.cmd`**。首次备份位于 `%LOCALAPPDATA%\LaPlumaCursorStudio\previous.json`。恢复会保留该文件，重复恢复仍以首次备份为准。
- **移除**　先恢复，核实原指针后再移除解压目录。助手将正在使用的 CUR 另存于 `%LOCALAPPDATA%\LaPlumaCursorStudio\cursors`。请保留备份。

![页面底部关闭助手按钮的位置](docs/stop.png)

| 现象 | 处理 |
| --- | --- |
| 网页显示「仅预览」或「连接失败」 | 关闭旧标签页，重新运行本版本的启动脚本。避免同时使用 V2.1。 |
| 选了 128，实测仍是 32 | 确认打开的是 V2.2，点击「立即应用到整个桌面」。若 Windows 切换了主题或重新载入指针，也可这样重新应用。 |
| 显示不足 17/17 | 查看页面列出的角色和 `CursorStudio-log.txt`。双击 `Check Cursor Files.cmd` 只读检查 170 个文件。 |
| 某个程序中样式没变 | 先在桌面和资源管理器复核。游戏、绘图工具和网页可能提供自己的光标。 |
| 备份校验未通过 | 保留原文件，不要删除或用当前配置覆盖它。确认使用 V2.2 的完整文件夹。 |

## 工作原理与边界

控制台仅监听 `127.0.0.1` 随机端口。每次启动生成新的令牌，接口检查 Host、来源、令牌、主题和尺寸。运行期间无需外网、管理员权限或开机启动。请勿把含令牌的地址或个人日志发到公开问题区。

- `CursorStudio.ps1` 负责当前用户注册表备份、应用、回读、恢复及本地 HTTP 服务。
- `CursorProbe.cs` 在启动时由 Windows PowerShell 编译。它检查 CUR 文件头、实际位图与热点，按尺寸加载并替换系统角色，再对比宽高、热点与像素摘要。
- `cursors/{normal,summer}/{32,48,64,128,256}` 含 170 个独立 CUR。透明预览及[热点清单](web/assets/manifest.json)在 `web/assets`。
- 本机已测 Windows 11 26H2、96 DPI、Windows PowerShell 5.1。两套五档均通过 17/17 回读。注销、重启、其他 DPI 与远程会话未测试，重新登录后可能需要再次应用。

## 许可

本项目是《明日方舟》羽毛笔的非官方同人作品，角色图使用 AI 辅助生成。**[MIT](LICENSE) 仅适用于程序代码**。光标、角色图和配图不纳入代码许可，详见 [NOTICE](NOTICE.md)。
