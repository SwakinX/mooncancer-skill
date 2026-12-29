# 观察、战斗和卡关处理

## 先确认当前画面

1. 需要画面时核对设备已连接。首次判断位置时用 `detect_catalog` 取得当前版本的可查谓词、区域、模板和返回类型，会话内复用，catalog_version 变化时刷新。`query_state` 的 names 可传数组或逗号分隔字符串，with_meta=false 可简化输出。需要额外参数的 getOrdealCall、findGrandClass、getFieldServantHp 无参时可能返回 null，不能当作否定。
2. 位置可查 isMenu、isTerminal、isQuestList、isDetails、isBattleFormation、isChooseFriend、isTurnBegin、isAttackBack；结算查 isNext、isBattleFinished、isBattleContinue；弹窗查 isPopClose、isCloseTips、isUpdate、isAppUpdate。只传目录里存在的名称。
3. `battle_state` 的 screen 与其他字段来自同一帧。in_battle=false 时战斗数据为空。核对 turn、stage、total_stage、双方名字、等级、HP 和人数。OCR 失败的 null 不等于零。ap 是当前值和上限，qp、event_point 看结算，storm_canisters 取决于页面。
4. 文字定位用 `ocr`，rect 为 [x1,y1,x2,y2]，items 的 box、center 都是 0 到 1 的相对坐标。核实 confidence、画面和按钮语义后再用 center。看不清时用 `screenshot`。MCP 直接返回 PNG，宿主不显示图片时改查谓词与 OCR，不能声称已看到图像。
5. FUSED 复发且画面看似正常时检查分辨率、区域和 UI 变化。`templates` 查尺寸、引用和占位标记，`template` 传 ref（如 base/MENU、cn/TERMINAL）取图比对。可用分组为 base、cn、jp、reisou、grandduel。不要因一次识别失败直接更改识别规则。

## 操作及按键

任务仍在运行时先暂停并确认。优先语义工具，每个操作后核对结果。`tap` 传 pos，`swipe` 传 begin、end 和以秒计的 duration，`press` 传 key；wait 为按键或点击后的毫秒数。响应丢失不直接重试。以下按键视当前页面而定。

- F1 至 F10 选编队；1 至 5 对应指令卡、技能目标或苹果；6 至 8 对应宝具、剧情选项或首关。
- Q W E R 为御主技能；A S D F G H J K L 为从者技能，F 兼取消、K 兼确认或铜苹果；T Y U I O P 为换人位，Z 确认或关闭。
- X 不加好友，C 撤退，V 展开苹果列表，B N M 对应御主任务、每周任务、十连召唤。避免误触消耗。
- ESC 返回，SPACE 下一步、选卡或菜单，BACK 跳剧情或商店。PLUS 保持，SEMICOLON 刷新助战，QUOTE 自动编队，BACKSLASH 无限池，COMMA/PERIOD 左右，SLASH 切地图。方向键 LEFT、UP、RIGHT、DOWN，NUM4 至 NUM9 选敌，NUM7 兼返回。
- `battle_tap_card` 的 index 为 0 至 4 指令卡、5 至 7 宝具；`battle_cast_skill` 的 slot 用对应字母，target 为 1 至 3。进入换人界面后用 `battle_order_change`，out 与 swap_in 都是 1 至 6，自动按 Z。`battle_select_enemy` 的 pos 为 1 至 3。对照响应 keys 核实实际按键。

### 手动战斗操作要点

- **选卡前必须先点攻击按钮**，屏幕上没出现卡片时 `battle_tap_card` 无效。
- `battle_tap_card` 偶发误开从者/宝具详情页，点右上角 X 关闭；**F 键只能取消带「确定/取消」两个按钮的弹窗**，单 X 关闭钮的详情页按 F 无效。
- 选敌：pos 1/2/3 对应 NUM4/5/6。
- **用户已授权战斗辅助时，可在手动打之前先强化**：一般直接用默认值即可——默认值同时抬高攻击和生命，不修改的话弱队既容易死也打不动敌人。
- `cheat_kill_all` 一般不会误杀自己人，但可能**少杀**（编号推算不准时部分敌人清不掉），需要彻底清场时注意核对战场。

## 战斗辅助

仅在用户明确要求使用战斗辅助时直接调用修改类工具。先用 `cheat_status` 核对 attached、pid、valid、patterns_found 和候选归属。运行中先暂停。未获授权时使用普通战斗操作。

- `cheat_enhance_from_screen` 按画面识别我方，免手填人数。`cheat_enhance` 的 count 仅表示我方人数，范围 1 到 64；atk、hp、hpul、npl 缺省分别为 8000000、10000000、10000000、0。人数识别失败时先确认是否在战斗界面。
- `cheat_kill_all` 默认检测 enemy_count 和 servant_count，手填时各为 1 到 64。编号不确定时先核实，不猜测。辅助全失败时核对缓存、进程、模拟器版本及游戏更新。

- **位置编号**：我方 1~N，敌人编号接在我方之后；敌人同场从右往左递增，非同场按出场顺序；未出场敌人可检测，跨面数据需进入下一面才加载。
- `servant_count` 设小于己方从者数会**误杀自己人**——不要低估；一般关卡最多上6名从者，奥尔加玛丽本除外；跨面场景 = 上场从者数 + 之前面敌人总数。
- `cheat_kill_all` 一次只清当前面；多血条敌人一次只破一管，血条刷新后可再次执行。
- 数值勿超上限（默认 800 万攻 / 1000 万血是安全区），超限会导致错误或伤害归零；`npl=0` 表示 NP 直接满。
- 敌人 HP→0 = 不战而胜；**特殊机制关可能因 buff 结算出错导致无法通关**——换策略，不要无脑重试同一修改。
- **地址缓存**：每场战斗地址不通用；战斗中先查明修改失败原因，确认缓存失效才用 `cheat_clean`（战斗中直接清可能误清本场标志）；新战斗开始前清理 是安全时机。
- 一号位特征码可能被遮挡改不到——改其他位即可。
- 修改定位按「等级+攻击力」（我方）/「等级+生命值」（敌方），OCR 有误时改失败——先 `battle_state` 核对屏幕识别值，识别数字可能有误。
- 出现闪退等异常：重启游戏或模拟器；重新进入战斗前**清空记录**。

## 陌生关卡的资料查询

先用 getQuestTitle（目录支持时）、敌方信息和 quest_notes 确认关卡。允许联网时按下列旧实战查询路径核实，按区服替换 CN，编码参数。接口和活动内容可能变化。不要把账号信息或本地连接数据发给外站。

1. Atlas Academy DB（结构化游戏数据，支持 CN 区）。反查关卡：GET https://api.atlasacademy.io/basic/CN/quest/phase/search?enemyName=<敌名>——亦支持 enemyTrait / enemyClassName / enemyNoblePhantasmId / enemyScript / spotName / warId / name（"哪些关有某特性的敌人"类问题一查即得）。拿 questId+phase 后 GET https://api.atlasacademy.io/nice/CN/quest/<id>/<phase> 读相位全量：敌人配置（名/职阶/HP/特性/技能）、AP 消耗 consume、推荐等级、drops、phaseScripts（关卡机关脚本全文，static.atlasacademy.io 的 txt 直读）、restrictions。从者/NP/buff/技能用 basic|nice/{region}/servant|NP|buff|function/search。

2. Mooncell 中文攻略（MediaWiki API）：页面源码 GET https://fgo.wiki/api.php?action=parse&page=<页名>&format=json&prop=wikitext；全站搜索 GET https://fgo.wiki/api.php?action=query&list=search&srsearch=<关键词>。高价值页：自由关卡一览（AP/掉落表）、活动页（机制说明/加成/商店）、从者与礼装页。

3. 两边都查不到（新活动、叙事内容）→ 网络搜索。原则：先用 query_state 的 getQuestTitle / 敌人信息确定要查什么；查到的机关结论用于卡点处置（QUEST_STUCK/STALL 时先查机制再按授权操作），不要因此改识别层。
