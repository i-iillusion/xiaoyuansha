# 校园杀

## 当前试玩范围

本地选将和联机大厅均开放 30 名正式武将，另有稻草人测试占位。安迪·沃费尔暂缓开放。支持以下 15 种模式与人数配置。

| 模式 | 人数 |
| --- | --- |
| 无身份乱斗 | 2 至 10 人 |
| 经典身份局 | 5、7、9 人 |
| 奸雄身份局 | 6、8、10 人 |

联机协议为 `campus-lan-33`，房主与加入者请使用同一提交的试玩源码。行动日志可回看或复制最近 2000 条公开记录。在战报面板可关闭或快进动画，联机各座位只会播放自己可见的事件。本地 AI 有慢、标准、快三档，默认为标准。联机房主在开局前设置节奏。[联机试玩说明](Docs/HumanAgent/局域网试玩说明.md)

## 规则与讨论

动态面板/响应式呈现见[H01记录](Docs/HumanAgent/H01执行与验收-2026-10-13.md)。随机选将不重复；已实现池不足只补所缺资料武将，并明确其技能尚未实装。人工视觉与多电脑跨城另验，不以自动测试保证所有组合无漏洞。

- [当前开发交接与下一任务](Docs/Agent/开发交接.md) · [唯一开发执行计划](Docs/HumanAgent/开发执行计划.md) · [现行裁决索引](Docs/HumanAgent/现行裁决索引.md)
- [首版开发前检查：预大习最终顺序、远端同步与首批修复门槛](Docs/HumanAgent/首版开发前检查-2026-09-12.md)
- [历史合并记录：PR #7 基线与当时局部阻塞](Docs/HumanAgent/合并dev后开发交接.md)
- [待裁决具体案例：按编号讨论，不阻塞无关开发](Docs/HumanAgent/待裁决具体案例.md)
- [校园杀完全知识手册：规则正文、游戏模式和武将说明](Docs/Original/校园杀完全知识手册.md)
- [开发 QA：问题编号、待讨论事项、确认答案及实现状态](Docs/HumanAgent/QA.md)
- [规则确认与待讨论记录](Docs/HumanAgent/规则确认与待讨论.md)
- [里程碑计划与短期目标](Docs/HumanAgent/里程碑计划.md) · [开发看板](https://github.com/i-iillusion/xiaoyuansha/issues/5)
- [项目架构设计：代码模块、三阶段与规则时序](Docs/HumanAgent/项目架构设计.md)

仓库中的《校园杀完全知识手册》Markdown 文档为规则正文；负责人明确补充的裁定优先于手册中的相应旧文字，详见规则确认记录与开发 QA。

## 项目目录

- `Scenes/`：游戏和 UI 场景。
- `Scripts/`：游戏规则、数据和 UI 脚本。
- `Test/`：规则断言测试、UI 冒烟测试和诊断脚本，附带对应 `.gd.uid`。
- `Docs/`：[文档分类索引](Docs/README.md)，分为 `Original/` 原始文档、`Agent/` Agent 内部文档、`HumanAgent/` 人与 Agent 的交互记录。

移动 Godot 脚本时应同时保留对应 `.uid` 文件。测试仍属于项目资源，不在 `Test/` 中添加 `.gdignore`。

## 运行与测试

[源码试玩基础包：下载、启动、操作与人工验收清单](Docs/HumanAgent/试玩基础包.md)为历史G03说明。当前源码需要 Godot 4.7.2，既支持单人控制玩家0、其余AI，也支持IP/ENet联机；不是免安装 EXE。跨城市仍通过可信私有虚拟局域网复用同一联机入口，不开放无认证公网端口。

使用 Godot 4.7.x 导入 `project.godot`，运行主场景。已开放的人数/模式见本文开头；美术资源当前不在开发范围内。

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script Test/test_rule_settlement.gd
godot --headless --path . --script Test/test_confirmed_rules.gd
godot --headless --path . --script Test/test_bill.gd
godot --headless --path . --script Test/test_hand_payment.gd
godot --headless --path . --script Test/test_card_transfer.gd
godot --headless --path . --script Test/test_identity_victory.gd
godot --headless --path . --script Test/test_free_for_all_victory.gd
```

以上命令在项目根目录执行，`--path .` 始终指向包含 `project.godot` 的目录。Windows 可将 `godot` 换成 Godot 控制台程序的完整路径。`Test/test_*.gd` 包含规则断言测试和部分诊断脚本；只有出现完整 `RESULT` 汇总、失败为零且没有脚本错误，才可计为对应断言测试通过。

## GitHub Actions CI

[Godot CI](.github/workflows/ci.yml) 在推送、Pull Request 和手动触发时运行，使用 Ubuntu 24.04 与 Godot 4.7.2 标准版（不安装 .NET 或导出模板）。

七个验证作业覆盖核心规则、两组武将及牌权专项、历史 ENet 场景、全部 15 种联机配置及两组武将自然开局联机用例。验收时逐项核对结果。当前 CI 在核心与两个专项作业通过后即可生成 `playtest-source`，网络作业可能仍在执行。

工作流保留验证日志 7 天、源码试玩包 14 天。请从同一次成功运行下载源码包，并用 Godot 4.7.2 导入其中的 `project.godot`。
