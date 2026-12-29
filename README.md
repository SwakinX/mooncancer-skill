# mooncancer-skill

用自然语言配置和监督 MoonCancer 的 FGO 任务。技能提供操作规则和排障经验，宿主通过内置 MCP 客户端直接调用 MoonCancer。无需 Node.js、插件设置页或独立客户端。

## 安装

1. 在支持 Agent Skills 和 Streamable HTTP MCP 的宿主中加载 [skills/mooncancer](skills/mooncancer/SKILL.md)。复制时保留整个 `mooncancer` 目录及其中的 `references`。
2. 启动带 MCP 服务的 MoonCancer，在设置中开启服务，点击「复制地址」。在宿主中添加名为 `MoonCancer` 的 MCP 服务。
3. 迁移旧配置时禁用原 DSH 插件，检查并取消仍会触发的旧任务提醒，避免重复执行。若已有游戏任务正在运行，先查状态，再按运行标识重挂。

支持 `mcpServers` 格式的宿主可参考以下本机配置。

```json
{
  "mcpServers": {
    "MoonCancer": {
      "url": "http://127.0.0.1:18765/mcp"
    }
  }
}
```

本机默认免鉴权。开启局域网访问后，请使用实际网卡地址，并在宿主的凭据设置中配置 `Authorization: Bearer <令牌>`，本机也需要令牌。仅在可信网络使用明文 HTTP。获得访问权的客户端可以修改模拟器启动命令、操作设备和读取截图，切勿公开令牌。

## 使用

先试一次只读检查，确认宿主已发现工具。

> 用 MoonCancer 列出方案和设备连接状态，不要启动任务。

> 检查默认方案能否连接第二个模拟器实例，先告诉我需要改哪些参数。

> 用默认方案只刷 30 场，不清空剩余体力，不用圣晶石。任务结束后报告实际场次。

> 检查刚才的首通任务是否真的完成，结合日志和现场截图判断，不要直接重跑。

长任务建议由宿主在后台执行，调用一直等待到对应线程退出。后台运行、超时和图片展示取决于宿主。技能不代管令牌，也不会提权启动 MoonCancer。

## 技能内容

- [任务监督与操作边界](skills/mooncancer/SKILL.md)
- [任务选择、资源预算、主线与首通经验](skills/mooncancer/references/gameplay.md)
- [画面判断、战斗操作与攻略查询](skills/mooncancer/references/battle.md)
- [多开、断线重挂与故障恢复](skills/mooncancer/references/recovery.md)
- [旧版宿主的兼容性记录](skills/mooncancer/references/migration.md)

[MIT 许可](LICENSE)
