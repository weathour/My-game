# 白门楼战役原型

Godot 4.6.2 实时肉鸽游戏。玩家操作贾苇索，携带至多两名可切换的辅助，在三国覆亡后的鬼怪世界中征战、收集人物并培养队伍。游戏正式名称尚未确定。

白门楼是首个战役：区域路线有 36 个节点、18 个战斗节点，单次路线经过 12—15 场战斗。角色、剧情及其他已实现内容见[当前状态](docs/08_当前实现状态与后续重点.md)。

## 获取和运行

从 [GitHub 仓库](https://github.com/weathour/My-game)获取项目，或[下载 main 分支 ZIP](https://github.com/weathour/My-game/archive/refs/heads/main.zip)。在仓库根目录用 Godot 4.6.2 打开 `project.godot` 并运行，标题页选择“启程白门楼”。首次打开需要导入资源；本机测试包和导入缓存不随仓库分发。

菜单用 Tab／方向键、Enter 和 Esc；战斗用 WASD／方向键移动、Q／E 切人、J／K 使用当前人物的关键技能、Esc 暂停。普攻、常规技能和攻击方向自动处理。

正式进度使用 `user://chronicle_campaign_v1/`；项目保留 `survivor_like` 兼容标识和现有设置路径。清理工程时不要删除玩家数据或让已有存档不可见。

## 项目资料

- [当前设计共识](docs/00_当前设计共识.md)：已确定的方向与规则。
- [当前状态](docs/08_当前实现状态与后续重点.md)：实现范围、尚待确认的问题与验证入口。
- [文档索引](docs/README_文档索引.md)：系统说明、开发资料及历史记录。
- [开发与检查](CONTRIBUTING.md)：运行依赖、检查方式和本机归档说明。
- [许可](LICENSE.md)与[第三方来源](THIRD_PARTY_NOTICES.md)。
