# 旧宿主迁移排障记录

只在旧会话、重复唤醒或图像兼容问题出现时查阅。本页记录旧版 DeepSeek Harness 的行为，不是当前执行步骤。技能只使用 MCP，旧调度、附件适配与应用提权代码均已移除。

## 旧任务与重复提醒

原插件先异步受理，每 15 秒检查状态，结束后约 1 秒投递唤醒。另排一次性检查点作为重载、失联兜底。kidou 首查 2 分钟，daily 和其他任务 5 分钟，battle 按每场 1 分钟，后续按进度事件剩余场次计算。后期非 battle 正常时每次增加 5 分钟。提醒投向发起会话，空闲后才投递。两条唤醒路径可能重复，多个配置分别跟踪。旧版只在结束后补查终态。

新版由宿主后台执行阻塞调用，任务进行中也能重挂。不要恢复旧调度。迁移时遇到旧提醒，按配置与轮次核实是否已处置，避免重复启动。旧版 status 可能匿名可用而其他调用报 401；新版局域网模式整个端点都要求令牌。

## 旧版图像和调度故障

旧截图使用 JPEG（质量 75，失败回退 PNG），宿主经附件库保存图像，按模型能力缩放。附件服务不可用时退化到临时目录 mooncancer-shots。当前 MCP 返回原生 PNG，不保证宿主持久化附件或写入该临时目录。

1. **图像引用必须来自附件库**。宿主序列化时无条件读 `block.attachment.attachmentId`——自造 `{type:'image', source:{base64}}` 形状的块会让宿主读 `undefined.attachmentId`，TypeError 崩掉整轮。历史里已持久化非法块的会话无法修复，只能弃用。
2. **canonical value 必须是 lossless JSON**。宿主 `snapshotJsonValue` 遍历全部自有可枚举键，值为 `undefined` 的键判为有损并拒绝（报「value is not lossless JSON」）。返回对象一律条件展开：`...(x !== undefined ? { x } : {})`。
3. **模块缓存**。宿主进程启动时按 ESM 加载插件模块一次；修改代码后必须热重载（插件管理器禁用/重启用）或重启应用，重开会话无效。
4. `attachmentId` 是内容寻址持久引用（sha256）；宿主附件库无自动 GC，上下文层面的 image offload 只是不再发给模型，不删文件。
5. **未注入的服务须经 `ctx.get(name)` 取**。插件只 inject 了 `tools`/`systemPrompt`，直接读 `ctx.schedule` 会抛 `cannot get property "schedule" without inject`（cordis 只沿父级作用域链找已注入/已提供的服务，兄弟插件提供的不算）。终态轮询的第一版正是栽在这里：轮询器查到任务结束、把自己停掉、排提醒时抛错，只 `console.warn` 了一行，会话一次都没被唤醒过。
6. **唤醒只建一次性 `after` 任务，不要 `create` 后再 `run`**。宿主 `schedule.run` 的语义是「立即投递但不消耗原定触发点」，同一条提醒会在投递间隔下限（60s）之后再投一次；`create` 本身就会驱动调度器在 `after_seconds` 后投递并终结任务。`create` 的入参用蛇形选择器：`timing: {kind:'after', after_seconds: 1}`（写成 `afterSeconds` 会被 `invalid_rule` 拒绝；存下来的记录才是 `afterSeconds`）。`actorSessionId` 要传发起会话 id——不传的话宿主会往目标会话（即本会话）额外注入一条 `[SCHEDULE CHANGE]` 通告。以上三条均经宿主真实 `dsh-schedule` 代码跑桩验证。

## 启动与退出

旧版按 appDir 找打包版 MoonCancer.exe 或源码虚拟环境，使用 Windows 提权并最小化启动，共享并发启动请求，最多等 60 秒就绪。常见失败为程序路径不符、UAC 被拒、服务未启用、用 pythonw 导致无控制台静默退出，或 detached 启动提权失败。新技能没有启动器、退出工具或独立配置页。需先启动 MoonCancer，在宿主配置 MCP，退出用托盘。
