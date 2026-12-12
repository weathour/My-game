# 白门楼剧情场景

[六幕演出与验证](../../../docs/implementation/2026-12-12_白门楼六幕与行军见闻.md)说明这些画面在阅读器中的用途。图片由本项目使用内置 ImageGen 生成。游戏分层叠加背景、人物与对白。

| 原图 | 用处 | 制作记录 |
| --- | --- | --- |
| `road.png`、`market.png`、`camp.png` | 荒道、街巷和营地，1672 × 941 RGB | [最初的提示词](../../../design/story-20261028/background-prompts.json)和[清单](../../../design/story-20261028/background-manifest.json) |
| `lord-hall.png`、`lord-chamber.png` | 外署正堂与内室，1536 × 864 RGB | [战后背景清单](../../../design/jia-lord-epilogue-20261106/backgrounds/manifest.json)和[换装记录](../../../docs/implementation/2026-11-06_白门楼战后拥立与诸侯日常.md) |
| `white-gate/` 下的 12 幅场景 | 持续背景、单句插画与风物志配图，1672 × 941 RGB | [生成提示词](../../../design/story-20261212/prompts.json)和[文件清单](../../../design/story-20261212/manifest.json) |
| `white-gate/JIA.png`、`F11.png`、`F01.png` | 贾苇索、艾玛、吕玲绮的近景，每人两格，1774 × 887 RGBA | 上述生成记录列出各自的参考图与哈希。[分格顺序和朝向](../../../scripts/content/chapters/white_gate/story_poses.gd)由内容目录定义 |

`white-gate/market.png` 是有纸马的鬼市，和上一级目录的街巷图分开。场景文件名与实际用途如下。

- 鬼市与山寨用 `market`、`pass`、`night`。山寨门前的两碗热饭是跨到旧寨生活的第一幕。
- 官印、宅门、断轴的粮车分别用 `seal`、`courtyard`、`refuge`。宅院段只显示关上的门。
- 守城和追击用 `gate`、`river`、`stairs`。古泉用 `spring`。
- 战后拥立和深夜独饮用 `pledge` 与 `nightcap`。切回说话人时仍沿用正堂或内室。
