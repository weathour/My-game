# 接手入口

先读[文档索引](docs/README_文档索引.md)、[当前设计共识](docs/00_当前设计共识.md)和[当前状态](docs/08_当前实现状态与后续重点.md)。状态集中维护在该页；代码与测试是运行行为的直接依据，接手时还应检查工作树和 Git 引用。日期记录描述各自的工作基线，不自动构成待办。

工程入口、依赖和检查方法见[开发说明](CONTRIBUTING.md)、[工程架构](docs/02_工程架构与代码入口.md)与[关键数据流](docs/09_脚本职责树与关键数据流.md)。正式战役页面、战斗、保存及人物关卡数据分别位于 `scripts/ui/chronicle/`、`scripts/battle/`、`scripts/campaign/`、`scripts/content/` 和 `assets/data/chronicle/`。

Chronicle 场景由 `chronicle_shell.gd` 协调。共享界面、页面、剧情、战斗视图和表现分别位于 `common/`、`pages/`、`story/`、`battle/` 和 `presentation/`。完整检查由 `scripts/check_project.sh` 运行，源码及包测试分别从 `scripts/tests/smoke/` 与 `scripts/tests/pack/` 执行。回归基线由 `scripts/tests/fixtures/` 持有，制作资料和原始验收记录由 `design/` 保留。

维护存档、设置与资源时遵循 [AGENTS.md](AGENTS.md)：保护现有玩家数据和兼容路径，保留游戏所需生产输入、许可与来源；变更后按影响范围验证。

## 当前交接基线（2026-12-10）

- **已完成里程碑**：仓库分层与测试解耦（`ce4e6fb`–`92dcfad`）→ 白门楼双样板纵切 `VS1/VS2/VF1`（`be618b1`–`cd49a13`，6 核心角色 + B12/B18 + 退役硬编码双人配方）→ 高频主动操作与 B12/B18 专属机制 `VS3A/VS3B/VF2`（`8772e7d`–`f8783cc`）→ 25 套 100 帧像素特效图集、3 支 GL Compatibility 着色器、双通道加法发光层与震屏节流 `VFX1/VFX2`（`2c98fce`–`dd79d1c`，独立盲审 0 Blocker / 0 High / 0 回归）。
- **隔离试玩入口**：运行 `scripts/tools/launch_vertical_slice.sh B12` 或 `B18` 直接试玩两关样板（存档隔离在 `~/.local/state/my-game/playtest-vertical-slice/`，不碰正式档）。
- **已记录但暂缓处理的后续重点（2026-12-10 实玩反馈）**：
  1. **战斗镜头仍然发晃**：震屏已压至 ≤2.6px 且 0.50s 节流，但实玩 B12 仍明显觉得镜头晃动；下轮优先排查 `scripts/ui/chronicle/battle/boss_camera.gd` 的动态缩放（`zoom`）与取景中心/危险框重算引起的连续漂移与拉扯，而非只调震屏参数。
  2. **技能特效与美术图仍需继续精修**：现有 25 套像素特效图集与场景表现需按后续实玩审美反馈进一步重绘与统一。
  3. **其余角色/关卡与中长期系统**：当前纵切聚焦核心 6 人与 B12/B18；其余 32 名人物、第一章其余关卡及中长期构筑系统待后续分批展开。
  4. **远端推送边界**：历史提交 `e38bd22` 含 17 首本地试玩用东方配乐（约 68 MB，见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)）；对外公开推送前须确认仓库改为私有或完成音频替换。
