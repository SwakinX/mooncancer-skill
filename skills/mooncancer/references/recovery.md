# 设备、多开与故障恢复

## 服务和连接

- MCP 服务关闭或应用退出时，技能不能用 MCP 启动 MoonCancer 自身。核对应用、设置开关、实际监听端口、宿主连接和防火墙。应用最小化到托盘后服务仍可用。`launch_app` 拉起游戏应用，`kidou` 是任务类型，两者都不能启动 MoonCancer。退出 MoonCancer 用托盘。
- 本地只监听回环，局域网模式连本机也需鉴权。401 包括握手失败，检查 Bearer 头和令牌是否已轮换。403 检查是否为私有地址、实际接收连接的网卡 IPv4、端口和同源 Origin。切换模式会重启服务，重连后核对任务。
- `device_connect` 被动连接，最多等待 connection_timeout 秒。检查 connected、in_game 和 ce.pid。`device_disconnect` 清连接和进程句柄，运行中默认拒绝；force=true 会停任务。`device_reconnect` 会先停止对应任务再重建连接，不要用它试探任务状态。
- 版本相关的修复方案需先核实安装环境。重启、卸载和覆盖文件会影响已有工作，先确认范围和授权，覆盖前备份。

### 模拟器环境经验

- MuMu 后台保活必须**关闭**，否则截图异常；旧版实测安卓 15 上战斗辅助可能失效；分辨率 16:9、1280×720 起步。
- 连接慢且报 `socket connection broken`：卸载模拟器内的 `yosemite` 应用；同时使用 BBChannel 时，把 `MoonCancer\assets\static` 覆盖到 BBChannel 的 `dist\BBchannel64\airtest\core\android\static` 曾解决两边的连接问题，需先核实版本兼容性。
- 高速连接（MuMu/雷电）出问题可切 `other` 用 adb 默认连接。
- 自动搜索成功后不要改「模拟器位置」「虚拟机进程名称」，除非明确知道自己在做什么。
- 连接超时（自动启动模拟器没连上）：调大方案 `connection_timeout`。

## 多开

- 同一模拟器实例同时只被一个配置占用，撞实例任务会被终止（看 `reason` 字段，不是 PRECHECK_FAIL）。
- 多个同名模拟器进程：按配置绑定的实例自动解析（两条独立依据：VM 进程命令行里的实例号 `cmdline`、监听配置 ADB 端口的进程 `adb_port`——`status` 的 `device.process.resolved_by` 取其一），无需处理（已实测生效）。两条依据矛盾（配置的实例号与连接地址指向不同实例）时不自动选定，提示用户核对配置。仅歧义或需固定实例时：`cheat_status` 看 candidates 的 pid、owner、start、last_used、enabled → `device_connect` 带 pid 预登记（优先级最高）。API 启动的任务遇到无法自动解析的歧义以 `CE_AMBIGUOUS` 结束并自带候选，不会弹人工窗。`start`（启动时间）是辨认进程归属的关键。

### 多开进程歧义处置（CE_AMBIGUOUS）

- 附加进程按序自动判定：显式预登记 → 配置绑定的实例号（MuMu）→ 上次附加的进程 → 单候选/唯一空闲直选。**API 启动的任务永不弹人工选择窗**——都定不了时触发即停。
- 任务以 `kind=CE_AMBIGUOUS` 结束（task_run 和 task_wait 终态与 `task.finished` 自带 `candidates`）= 多个空闲同名进程且无法自动解析：从候选选 pid → `device_connect` 预登记 → `task_restart`（全参重放）。直接调用战斗辅助工具遇同样歧义返回工具错误，`detail` 带 `candidates` 与 `hint`——预登记后原地重试，不必停任务。
- 确定目标实例 pid（需要时）：`netstat -ano | findstr <adb端口>` 找占用该端口的 LISTENING pid（比 MuMuManager 显示的 player pid 准，后者是另一进程）；或直接用候选里的 `start` 启动时间辨认。**模拟器重启后 pid 会变**：失效的预登记会被自动忽略并落回实例解析，不强制重新连接。
- 观察与战斗前检查：`device.connected == true`、（battle/first 类）游戏在前台 `in_game`。`device.pending_dialog` 存在 = **界面启动**的任务卡在 MoonCancer 自己的人工弹窗上（Agent 看不见该窗口）：`device_connect` 带候选 pid 代答，或 `task_stop` 结束它。
- `task_stop` 返回 `exited: false` = 等待超时任务线程仍未退出（卡在不经检查点的等待里）：如实上报并查日志，不要重复盲调。

## 等待中断和终态核对

- 宿主超时、取消或仅显示 `[object Object]` 时，提交可能已成功。先查 `status`，再用 cfg 和 run_id 在后台重挂 `task_wait`（DSH 用技能脚本）。任务已结束会直接返回最近记录；仍在执行就继续阻塞。不要再次启动同一轮。多个配置分别记录标识，同一终态只处置一次。
- 查询、暂停和恢复可在确认目标未变化后重试。停止前再次核对轮次，避免误停下一轮。点击、滑动、导航、选卡、强化和清敌等操作都会重复生效。响应丢失先观察现场。
- `log_tail` 取目标配置日志，公共日志传 source=main，n 上限 500。保留任务前 status.last_event_seq，故障时用 `events` 的 since 补查，筛选目标配置和时间。省略 since 只建立新基线。环形缓冲最多 1000 条，EVENTS_TRUNCATED 时从 detail.oldest_seq 减一补读，或用新的 last_event_seq 重新起算，说明缺失范围。
- task.started 带临时覆盖；task.progress 有场次和掉落增量及累计；task.paused、task.resumed 区分 api 和 idle；task.finished 带消息、状态码和停止原因。quest.stuck 还有战斗快照和 QUEST_STUCK 现场。用 `shot_get` 的 shot_id 读取引用，注意终态 shots 按时间筛选，配置并行时可能混入其他任务的图片。
- kind 为空也可能是异常或预期结束。结合 code、reason、日志与任务目标判断。维护和数据更新不要循环重启。手动暂停后长期无请求可能自动恢复，默认 10 分钟，0 关闭。用户自己暂停的任务不应自动恢复。

## MuMu IPC 断连

- 特征：日志连续 `Failed to call nemu_connect, result=0` + `Connection failed, please check if nemu_folder is correct`，任务以「执行错误」结束（kind=null、无 shots 存档）。
- 核查配置中的 ADB 端口是否仍在 LISTENING，排除端口填错和安装路径问题，缺少监听是实例崩溃的线索。MuMuManager 的 `is_android_started: true` 可能是残影，以 netstat 为准。
- 恢复流程：`MuMuManager control -v <实例编号> shutdown` → 等 30s → `control -v <实例编号> launch`（实例编号按目标模拟器选，命令通用于所有实例；首次 launch 可能报 -502，再试一次）→ `device_connect` 重新预登记新 pid → `kidou` 拉起游戏。
