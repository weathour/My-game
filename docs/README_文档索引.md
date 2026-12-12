# 文档索引

先读[当前设计共识](00_当前设计共识.md)与[当前状态](08_当前实现状态与后续重点.md)。前者记录已确定的规则，后者集中维护实现范围、待确认事项与验证入口；运行行为以代码、数据和测试为准。日期记录保存当时的结果与依据，不是当前任务清单。

首次接手可按[开发交接](../HANDOFF.md)从源码启动隔离试玩，复现分路、续读与章末领奖。

## 游戏规则与内容

- [项目定位](01_项目定位与核心理念.md)；[战斗与角色](03_战斗系统与角色机制.md)；[人物卡、成长与装备](04_人物卡_成长与装备.md)。
- [角色技能循环与十类流派研究](design-reviews/2026-11-25_角色技能循环与十类流派.md)：存档的两轮共 20 套双辅助设计。当前人物配合规则见[战斗与角色](03_战斗系统与角色机制.md)。
- [敌人、Boss 与关卡](05_敌人_Boss_关卡_难度.md)；[主线战役与路线](10_主线战役与路线.md)；[白门楼敌人图鉴](18_白门楼敌人图鉴与战斗规格.md)。
- [世界背景与风格](16_世界背景与风格.md)；[人物档案](17_人物档案.md)；[界面、存档与音频](06_UI_菜单_存档_音频.md)。

## 工程、制作与来源

- [工程架构](02_工程架构与代码入口.md)；[关键数据流](09_脚本职责树与关键数据流.md)；[工程风险](11_技术债_风险点_重构建议.md)；[开发说明](../CONTRIBUTING.md)；[生产资料与保留依据](../design/README.md)。
- [资源、美术与特效](07_资源_美术_特效规范.md)；[角色战斗美术流程](art/角色战斗美术制作流程.md)；[ImageGen 2.6 动画能力核查](design-reviews/2026-11-06_ImageGen2.6动画生成能力核查.md)。
- [现用配乐目录](../assets/data/audio/music_catalog.json)：曲目、场景、来源和哈希；[已知问题](KNOWN_ISSUES.md)；[发布检查](RELEASE_CHECKLIST.md)；[许可](../LICENSE.md)与[第三方许可和来源](../THIRD_PARTY_NOTICES.md)。

## 实施与验证记录

- [白门楼六幕与行军见闻](implementation/2026-12-12_白门楼六幕与行军见闻.md)记录三处分路、剧情与人物的联系、插画来源和旧包存档复测。

- [白门楼双关样板与全章验收记录](implementation/2026-12-12_白门楼双关样板与全章验收记录.md)保留 VS1 至 VFX2、旧回放和首轮验收。工程升级后的结果见[当前状态](08_当前实现状态与后续重点.md)。

- 战斗与表现：[2026-11-17 战斗压力与人物分工试调](implementation/2026-11-17_战斗压力与人物分工试调.md)、[普通小怪镜头修复](implementation/2026-11-06_普通小怪镜头取景修复.md)及[修复前诊断](../design/camera-mob-jitter-20261106/README.md)、[动态战斗卡顿优化](implementation/2026-11-05_动态战斗卡顿优化.md)及[同输入对照](../design/performance-20261105/README.md)、[受击中心调整](implementation/2026-11-05_角色受击中心调整.md)、[怪群压力与 Boss 弹幕升级](implementation/2026-11-03_怪群压力与Boss弹幕升级.md)及[战斗升级资料](../design/danmaku-pressure-20261103/README.md)。
- 人物与剧情：[人物技能说明与战斗查阅](implementation/2026-11-06_人物技能说明与战斗查阅.md)及[调研](design-reviews/2026-11-06_人物特性与技能说明调研.md)、[全人物技能表现升级](implementation/2026-11-05_全人物技能表现力与战斗模型升级.md)及[执行资料](../design/skill-presentation-20261105/README.md)、[张辽双协同召唤](implementation/2026-11-06_张辽双协同召唤演出升级.md)及[制作资料](../design/zhang-liao-summons-20261106/README.md)、[贾苇索亲征形态](implementation/2026-11-05_贾苇索诸侯亲征战斗形态.md)、[战后拥立与诸侯日常](implementation/2026-11-06_白门楼战后拥立与诸侯日常.md)及[剧本文稿](../design/jia-lord-epilogue-20261106/剧本文稿.md)、[整章剧情与文本](implementation/2026-10-30_白门楼整章剧情与文本.md)。
- 音频：[早期音乐制作](../design/music-20261030/README.md)、[十二首 MIDI 效果测试](implementation/2026-11-03_十二首MIDI原曲换音色效果测试目标.md)及[制作目录](../design/music-20261103-midi-test/README.md)、[第一章旧音乐对应表](implementation/2026-11-03_第一章音乐对应表.md)、[三首中国器乐试听](implementation/2026-11-04_三首中国器乐与调式试听.md)及[制作目录](../design/music-20261104-chinese-trial/README.md)、[全十二首试听](implementation/2026-11-04_全十二首中国器乐与调式试听.md)及[制作目录](../design/music-20261104-chinese-12/README.md)、[D2 游戏接入](implementation/2026-11-04_中国器乐D2游戏接入.md)、[角色与怪物技能音效](implementation/2026-11-03_角色与怪物技能音效更新.md)及[制作目录](../design/skill-audio-20261103/README.md)、[暂停与分类音量设置](implementation/2026-11-04_战斗暂停与分类音量设置.md)。这些记录描述当时的制作和接入，现用音乐以当前状态和运行数据为准。
- 工程维护：[仓库整理与提交前校验](implementation/2026-11-06_仓库整理与提交前校验.md)、[内部清理](implementation/2026-10-31_当前工程内部遗留清理.md)、[标题与行军菜单调整](implementation/2026-10-31_标题与行军菜单调整.md)、[本地收敛方案](design-reviews/2026-10-31_老版本遗留全局审计与清理方案.md)、[迁移验证](verification/local-migration.json)及[来源记录](verification/repository-origin.json)。

## 暂缓的研究

[自动 MIDI 节奏战斗研究](design-reviews/2026-11-04_节奏战斗与角色体系研究.md)、[独立测试器记录](implementation/2026-11-04_MIDI节拍测试器.md)及[工具说明](../tools/rhythm_tester/README.md)保留为历史资料。用户实玩后暂缓该方案；它不是当前玩法或任务。
