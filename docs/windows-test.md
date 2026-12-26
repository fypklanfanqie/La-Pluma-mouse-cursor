# V2.2 改动与 Windows 真机验收

测试环境为 Windows 11 26H2（26300.10248），Windows PowerShell 5.1，Edge，系统 DPI 96，SM_CXCURSOR = 32，辅助功能 CursorSize = 1、CursorType = 0。测试前后辅助功能注册表导出内容一致。

## 为什么 128 看起来还是 32

V2.1 在 SPI_SETCURSORS 成功时直接报告 17 项生效，跳过了按尺寸替换。对照实验逐档写入对应 CUR 路径及 CursorBaseSize。flags 0 和 2 均返回成功，flags 3 在本机失败。每档通过 LoadCursorW 取得系统箭头并用 GetIconInfo、GetObjectW 检查。

| 目标 | LoadImageW | SPI 刷新后箭头 | 逐项替换后箭头 | 常服匹配 | 夏日匹配 |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 32 | 32×32 | 32×32 | 32×32 | 17/17 | 17/17 |
| 48 | 48×48 | 32×32 | 48×48 | 17/17 | 17/17 |
| 64 | 64×64 | 32×32 | 64×64 | 17/17 | 17/17 |
| 128 | 128×128 | 32×32 | 128×128 | 17/17 | 17/17 |
| 256 | 256×256 | 32×32 | 256×256 | 17/17 | 17/17 |

SPI 对照在常服下完成。这个实验能定位到刷新路径，无法单独证明 Windows 内部缓存机制。V2.2 对每个角色显式加载目标尺寸，通过 SetSystemCursor 替换，不再在应用后调用 SPI 覆盖结果。比较系统和文件的尺寸、热点、颜色位图 SHA-256。GetIconInfo 返回的颜色和遮罩位图在 finally 中释放。共享系统句柄只读取，不转交给 SetSystemCursor。

## 真机操作

1. 运行 Check Cursor Files.cmd。两套五档共 170/170 个 CUR 通过目录尺寸、DIB、热点清单与原生解码检查。
2. 运行 Start Cursor Studio.cmd。通过 Windows UI Automation 操作 Edge 网页中的按钮，核对服务端收到的主题、尺寸、源文件目录与 17 个系统角色。
3. 在资源管理器和桌面分别定位鼠标。用 WindowFromPoint 确认窗口，用 GetCursorInfo 读取当前显示的 HCURSOR。以下为实际箭头的结果。摘要只显示前 12 位，测试比较完整值。

| 皮肤 | 尺寸 | 桌面 Progman | 资源管理器 CabinetWClass | 热点 | 像素摘要 |
| --- | ---: | --- | --- | --- | --- |
| 常服 | 64 | 64×64 | 64×64 | 2, 2 | 93B108510547 |
| 常服 | 128 | 128×128 | 128×128 | 5, 5 | 66A3F9197D15 |
| 夏日 | 64 | 64×64 | 64×64 | 2, 2 | 94024FA1EEA8 |
| 夏日 | 128 | 128×128 | 128×128 | 5, 5 | 52DA3361DCC7 |

4. 关闭网页和助手后，在独立进程复测常服 128，17/17 保持一致。
5. 分别测试网页恢复与 Restore Previous.cmd。SPI 在本机漏掉 Person，增加了仅对可核对的静态原文件重试。两种恢复均通过 17/17，当前用户的 17 个角色与 CursorBaseSize 的存在性、类型、未展开原值通过 18/18。首次 previous.json 的 SHA-256 保持不变。修正了 PowerShell 5.1 读取 JSON 数组时的嵌套问题。
6. 接口实际监听 127.0.0.1。缺少令牌和错误 Origin 均返回 403，携带有效令牌的非法尺寸返回 400。

## 限制

17 项核验覆盖系统句柄。没有逐一在应用中触发手写、位置选择、个人选择等所有交互。桌面与资源管理器的活动箭头实测覆盖上表四组。其他系统版本、缩放、远程桌面和重新登录后的大小尚未验证。部分角色使用扩展资源 ID，其他 Windows 版本可能不支持。原方案若为默认空值或动画，恢复时可能无法逐像素确认，界面会单列未核实的角色。

## Microsoft Win32 参考

[LoadImageW](https://learn.microsoft.com/windows/win32/api/winuser/nf-winuser-loadimagew) · [SetSystemCursor](https://learn.microsoft.com/windows/win32/api/winuser/nf-winuser-setsystemcursor) · [GetCursorInfo](https://learn.microsoft.com/windows/win32/api/winuser/nf-winuser-getcursorinfo) · [GetIconInfo](https://learn.microsoft.com/windows/win32/api/winuser/nf-winuser-geticoninfo) · [SystemParametersInfoW](https://learn.microsoft.com/windows/win32/api/winuser/nf-winuser-systemparametersinfow)
