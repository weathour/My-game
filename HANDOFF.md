# 接手入口

先读[文档索引](docs/README_文档索引.md)、[当前设计共识](docs/00_当前设计共识.md)和[当前状态](docs/08_当前实现状态与后续重点.md)。状态集中维护在该页；代码与测试是运行行为的直接依据，接手时还应检查工作树和 Git 引用。日期记录描述各自的工作基线，不自动构成待办。

工程入口、依赖和检查方法见[开发说明](CONTRIBUTING.md)、[工程架构](docs/02_工程架构与代码入口.md)与[关键数据流](docs/09_脚本职责树与关键数据流.md)。正式战役页面、战斗、保存及人物关卡数据分别位于 `scripts/ui/chronicle/`、`scripts/battle/`、`scripts/campaign/`、`scripts/content/` 和 `assets/data/chronicle/`。

Chronicle 场景由 `chronicle_shell.gd` 协调。共享界面、页面、剧情、战斗视图和表现分别位于 `common/`、`pages/`、`story/`、`battle/` 和 `presentation/`。完整检查由 `scripts/check_project.sh` 运行，源码及包测试分别从 `scripts/tests/smoke/` 与 `scripts/tests/pack/` 执行。回归基线由 `scripts/tests/fixtures/` 持有，制作资料和原始验收记录由 `design/` 保留。

维护存档、设置与资源时遵循 [AGENTS.md](AGENTS.md)：保护现有玩家数据和兼容路径，保留游戏所需生产输入、许可与来源；变更后按影响范围验证。

## 白门楼全章（2026-12-12）

本地实现从 `7a3f17b` 继续，原两关样板的改动已推广到 38 人和 18 关。当前玩法、对白、验证结果与剩余体验问题见[当前状态](docs/08_当前实现状态与后续重点.md)。镜头与 HUD 对照见[取景测试](scripts/tests/smoke/chronicle_camera_stability_render_smoke.gd)。

用 Godot 4.6.2 从项目根目录启动完整战役。两关固定阵容对照仍可用 `scripts/tools/launch_vertical_slice.sh B12` 或 `B18`，每次在 `~/.local/state/my-game/playtest-vertical-slice/` 创建隔离档。

Linux 上可从项目根目录运行 [全章练习脚本](scripts/tools/launch_chapter_practice.sh)，例如 `./scripts/tools/launch_chapter_practice.sh B17`。将关号换成 B01 至 B18 即可直接进入相应整备页。38 人均已解锁，默认由艾玛、行脚郎中随行，可更换辅助。练习档退出即清理，不改变正式战役。

当前 17 首配乐保留作本机试玩。公开分发前须按[第三方声明](THIRD_PARTY_NOTICES.md)处理录音授权或替换曲目。
