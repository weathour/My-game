# 生产资料与历史证据索引

这里汇总 `design/` 下 33 个目录的主要用途和保留依据。制作脚本继续使用此处的母版、来源记录和历史证据。当前回归读取 [测试夹具](../scripts/tests/fixtures/)，美术检查在制作目录可用时核对原始母版与清单。游戏从 `assets/` 读取显示和播放资源，[导出配置](../export_presets.cfg)排除制作资料和测试夹具。

主要用途中的“生产”表示制作脚本仍使用或写入，“旧生产”表示历史制作链仍有引用；“来源”与“证据”分别指素材出处和当时的验证记录。多个用途可以同时成立。

| 目录 | 主要用途 | 保留依据 |
| --- | --- | --- |
| [audio-settings-20261104](audio-settings-20261104/) | 证据 | 声音设置的历史截图、报告和对照；[实施记录](../docs/implementation/2026-11-04_战斗暂停与分类音量设置.md)固定引用。 |
| [baimen-enemies-20261028](baimen-enemies-20261028/) | 母版／生产／核验 | 敌人及特效源图、提示词、测量和导出清单；[敌人导入](../scripts/tools/import_baimen_enemy_art.lua)和[特效导入](../scripts/tools/import_baimen_enemy_fx.lua)使用。敌人素材验收沿 `assets/` 清单的来源链间接核对这里；默认检查会报告缺失，`--final-art` 才将缺失作为失败。 |
| [baimen-women-20261028](baimen-women-20261028/) | 母版／生产／核验 | 九位女性人物的立绘、动作母版及导出测量。[制作导入](../scripts/tools/import_baimen_women_art.lua)使用源文件，[人物肖像测试](../scripts/tests/smoke/baimen_women_portraits_smoke.gd)核对原始立绘及其游戏副本。 |
| [balance-20261117](balance-20261117/) | 证据 | 战斗试调的冻结输入、前后比较、两条路线及验证证据。数值专项和人物数据检查使用[测试夹具中的基线副本](../scripts/tests/fixtures/balance/)。 |
| [boss-forms-20261029](boss-forms-20261029/) | 母版／生产／核验 | 六套人形母版、来源、测量和导出；[制作导入](../scripts/tools/import_boss_forms_art.lua)与本目录准备、整理、审计脚本使用，敌人最终素材核验也沿来源链读取。 |
| [camera-mob-framing-20261106](camera-mob-framing-20261106/) | 证据 | 普通怪镜头修复的冻结输入、专项结果和正式包验收；当前常规测试在[镜头专项](../scripts/tests/smoke/chronicle_camera_mob_framing_smoke.gd)。 |
| [camera-mob-jitter-20261106](camera-mob-jitter-20261106/) | 证据 | 镜头修复前的探针、JSONL 和分析；用于追溯用户反馈与诊断，不代表修复后的表现。 |
| [card-rarity-20261027](card-rarity-20261027/) | 来源 | 现用透明人物卡图集的来源、提示词与导出清单；运行贴图位于 `assets/`，素材说明及第三方声明引用这里的来源链。 |
| [combat-feedback-20261030](combat-feedback-20261030/) | 生产／来源／证据 | 保留许可文本和历史地面对照；[音效](../assets/sfx/chronicle-feedback/source-license-manifest.json)及[地面](../assets/maps/baimen-feedback-20261030/generation.json)清单记录来源，现用音效与地面在 `assets/`。[音效制作脚本](../scripts/tools/prepare_chronicle_feedback_audio.py)使用证据路径；网页 HTML 快照与已替换的旧路面候选图目前缺失。 |
| [danmaku-pressure-20261103](danmaku-pressure-20261103/) | 旧生产／证据 | 怪群与预警升级的冻结对照、验证和历史打包脚本；实施记录固定引用，旧音乐打包链会调用该目录，其打包脚本再调用技能音效打包链。 |
| [hurtbox-center-20261105](hurtbox-center-20261105/) | 证据 | 受击中心调整的截图、结果和检查日志；当前受击计算不从这里加载。 |
| [imagegen26-gif-20261106](imagegen26-gif-20261106/) | 研究／证据 | 一次图像生成能力探针的输入、结果与技术记录；[对应研究](../docs/design-reviews/2026-11-06_ImageGen2.6动画生成能力核查.md)引用，不据输出推断底层模型身份。 |
| [jia-combat-20261027](jia-combat-20261027/) | 母版／生产／来源 | 主角起家战斗素材的源图、提示词及身份／风格参考；[制作导入](../scripts/tools/import_jia_art.lua)使用 `source/`，运行纹理在 `assets/`。 |
| [jia-lord-combat-20261105](jia-lord-combat-20261105/) | 母版／生产／核验 | 已确认的亲征 v2 母版、动作与头像源、测量和导出。[专项检查](../scripts/tests/checks/check_jia_campaign_art.py)核对现有母版和导出文件，[制作导入](../scripts/tools/import_jia_campaign_art.lua)读取源素材。 |
| [jia-lord-epilogue-20261106](jia-lord-epilogue-20261106/) | 母版／证据 | S14 背景原稿、提示词、导出和剧本文稿。[尾声范围检查](../scripts/tests/checks/check_jia_lord_epilogue_scope.py)读取[冻结基线副本](../scripts/tests/fixtures/jia_lord_epilogue/)，运行背景在 `assets/`。 |
| [jia-weisuo-20261027](jia-weisuo-20261027/) | 母版／核验／来源 | 主角身份母版、诸侯／日常立绘及提示词；四张变体已接入剧情，其原图也用于尾声范围与背景审计。 |
| [music-20261030](music-20261030/) | 旧生产／来源 | 历史原创配乐的谱面、引擎、音源清单和许可；后续 MIDI 制作工具仍导入其中的 `audio_engine.py`，并非现用配乐。 |
| [music-20261103-midi-test](music-20261103-midi-test/) | 旧生产／测试／来源 | 历史十二首冻结 MIDI、实验锁、报告和来源许可；后续 D2 工具、节拍研究及独立测试仍按固定路径读取，并非现用配乐。 |
| [music-20261104-chinese-12](music-20261104-chinese-12/) | 旧生产／测试／来源 | 历史十二首 D1／D2 MIDI、制作计划和许可；节拍研究与独立测试仍读取，旧游戏 OGG 已移除，现用配乐另见[音乐目录](../assets/data/audio/music_catalog.json)。 |
| [music-20261104-chinese-trial](music-20261104-chinese-trial/) | 旧生产／来源 | 首轮三曲 MIDI、分部计划及音源许可；[十二首编排工具](music-20261104-chinese-12/tools/arrange_all.py)固定读取并校验首轮复用，并非现用配乐。 |
| [party-inspection-20261029](party-inspection-20261029/) | 研究 | 整备拖卡与原位检视的参考模式、对比度资料，由设计评审记录引用。 |
| [performance-20261105](performance-20261105/) | 基线／证据 | 固定场景的历史基线、优化后结果与截图；保留用于同输入对照。当前[性能测试](../scripts/tests/tools/chronicle_live_performance_bench.gd)默认输出到 `artifacts/test-captures/live-performance-bench/`，可用 `--out=` 指定位置；张辽目录中的[冻结历史副本](zhang-liao-summons-20261106/verification/live_performance_base.gd)默认仍指向本目录的旧基线，不能直接运行覆盖它。 |
| [rance10-main-ui-20261029](rance10-main-ui-20261029/) | 研究／来源 | 主页面参考模块、坐标和来源研究；商业参考不是运行资源或使用许可。 |
| [rance10-ui-research-20261027](rance10-ui-research-20261027/) | 研究／来源 | 交互对照、截图出处与研究；整备和主页面研究中的历史参考路径指向这里，外部参考图不等于运行许可。 |
| [rhythm-combat-research-20261104](rhythm-combat-research-20261104/) | 暂缓研究／证据 | 用户暂缓的节奏研究、按键记录与冻结验证，CSV 原字节由 `.gitattributes` 保护。独立[节拍测试器](../tools/rhythm_tester/app.py)仍筛选旧 `midi_test_` ID，现用目录已改名，内置曲目列表为空；仍可导入外部 MIDI 和音频。历史脚本中的旧 OGG 路径已不再是现用资源。 |
| [skill-audio-20261103](skill-audio-20261103/) | 生产／来源 | 现用技能音效的生产源、CC0 来源、许可及制作脚本。[音效专项](../scripts/tests/smoke/chronicle_skill_audio_smoke.gd)读取[测试夹具中的基线副本](../scripts/tests/fixtures/skill_audio/combat-content-baseline.json)，播放数据位于 `assets/`。 |
| [skill-information-20261106](skill-information-20261106/) | 文案契约／证据 | 人物技能文案契约、历史画面与冻结验证；现用文案和测试分别在 `assets/data/` 与 `scripts/tests/`。 |
| [skill-presentation-20261105](skill-presentation-20261105/) | 母版／生产／核验 | 22 人战斗模型母版、动作与导出。[人物素材检查](../scripts/tests/checks/check_chronicle_cast_art.py)核对实际母版、测量和导出清单。[表现专项](../scripts/tests/smoke/chronicle_skill_presentation_smoke.gd)读取[测试夹具中的方案和基线](../scripts/tests/fixtures/skill_presentation/)，报告默认写入 `artifacts/test-captures/skill-presentation-results.json`。 |
| [story-20261212](story-20261212/) | 来源与核验 | 白门楼六幕的 12 幅场景和三组人物神态。保留生成提示词、参考图路径与哈希，运行原图在 `assets/story/chronicle/white-gate/`。 |
| [story-20261028](story-20261028/) | 来源 | 现用荒道、鬼市和寨中背景的提示词与生成清单；实际背景在 `assets/story/`，素材说明保留引用。 |
| [ui-direction-20261027](ui-direction-20261027/) | 来源 | 现用地图、艾玛等界面图的生成清单与提示词；风格研究中的商业参考不作为运行素材。 |
| [ui-reflow-20261027](ui-reflow-20261027/) | 来源 | 现用三张人物卡图集原图的生成清单、提示词及参考来源；与 `card-rarity-20261027` 的透明导出共同构成来源链。 |
| [ui-simplification-20261029](ui-simplification-20261029/) | 来源／研究 | 敌情背景的提示词、来源和历史参考；当前资源在 `assets/ui/chronicle/codex/`。 |
| [zhang-liao-summons-20261106](zhang-liao-summons-20261106/) | 母版／生产／证据 | 保留张辽协同召唤的动作、特效母版及验证证据。[专项检查](../scripts/tests/checks/check_zhang_liao_summon_art.py)核对制作记录、选定母版和导出文件。[导入](zhang-liao-summons-20261106/art/import_summon_art.lua)、[导出审计](zhang-liao-summons-20261106/art/audit_exports.py)和[旧输入审计](zhang-liao-summons-20261106/art/audit_legacy_inputs.py)沿用制作路径。 |

游戏现状、仍需确认的问题和验证范围见[当前状态](../docs/08_当前实现状态与后续重点.md)；具体的引用及适用范围应以源码、清单和各目录记录为准。
