# 接手入口

先读[文档索引](docs/README_文档索引.md)、[当前设计共识](docs/00_当前设计共识.md)和[当前状态](docs/08_当前实现状态与后续重点.md)。状态集中维护在该页；代码与测试是运行行为的直接依据，接手时还应检查工作树和 Git 引用。日期记录描述各自的工作基线，不自动构成待办。

工程入口、依赖和检查方法见[开发说明](CONTRIBUTING.md)、[工程架构](docs/02_工程架构与代码入口.md)与[关键数据流](docs/09_脚本职责树与关键数据流.md)。正式战役页面、战斗、保存及人物关卡数据分别位于 `scripts/ui/chronicle/`、`scripts/battle/`、`scripts/campaign/`、`scripts/content/` 和 `assets/data/chronicle/`。

Chronicle 场景由 `chronicle_shell.gd` 协调。共享界面、页面、剧情、战斗视图和表现分别位于 `common/`、`pages/`、`story/`、`battle/` 和 `presentation/`。完整检查由 `scripts/check_project.sh` 运行，源码及包测试分别从 `scripts/tests/smoke/` 与 `scripts/tests/pack/` 执行。回归基线由 `scripts/tests/fixtures/` 持有，制作资料和原始验收记录由 `design/` 保留。

维护存档、设置与资源时遵循 [AGENTS.md](AGENTS.md)：保护现有玩家数据和兼容路径，保留游戏所需生产输入、许可与来源；变更后按影响范围验证。
