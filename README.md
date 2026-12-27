# 位面入侵保卫战 · R5.7 核心源码

本分支记录《位面入侵保卫战》R5.7 的 Godot 主工程代码，支持单人游玩和最多五人的合作战局。原版《回响之城》保留在 [master](https://github.com/octppusisgood/testgame/tree/master)。

**这是源码快照。** 贴图、声音、模型和预烘焙资源未随代码公开。只克隆本分支无法直接运行完整游戏。对应资源的相对路径和 SHA-256 见 [ASSETS.sha256](ASSETS.sha256)。

## 从哪里读起

| 入口 | 负责内容 |
| --- | --- |
| [project.godot](project.godot) · [main.tscn](main.tscn) · [coop/game.gd](coop/game.gd) | 工程选项、启动场景与单人、联机入口 |
| [main.gd](main.gd) · [world.gd](world.gd) · [progress.gd](progress.gd) | 操作、世界模拟、战局进程与结算 |
| [swarm.gd](swarm.gd) · [rift](rift/) · [senses](senses/) | 怪群、入侵者、光照、声响与警戒 |
| [armament.gd](armament.gd) · [ballistics.gd](ballistics.gd) · [trait_hooks.gd](trait_hooks.gd) | 武器、弹道和触发特性 |
| [city](city/) · [camp](camp/) · [supply](supply/) | 城市、车辆、队员、营地、物资与生产 |
| [hero](hero/) · [ui](ui/) · [painter.gd](painter.gd) | 干员、动作、界面与绘制 |
| [coop](coop/) · [data](data/) | 联机协议 9、同步和游戏规则配置 |
| [tests](tests/) · [tools](tools/) | 功能检查、场景试验与资源生成脚本 |

## 有配套资源时运行

1. 使用 Godot 4.7.2，检出 `r5.7-core`。建议使用独立目录，保留现有工程和存档。
2. 从自己保留的同版 `EchoCity-Campaign` 资源备份中，按清单的相对路径放回 409 个资源文件及对应的 368 个 `.import` 导入配置。不要用其他版本的源码覆盖本分支。
3. 用 Godot 打开根目录的 `project.godot`，等待资源导入。可用下面的命令从工程目录启动，按本机安装情况替换可执行文件名。

```sh
godot --path . -- --play
```

在主菜单按 F11 进入联机大厅，按 F12 进入独立警戒试验。联机各端需要使用相同的版本和内容配置。

完整导入资源后，可用无窗口模式检查内容。

```sh
godot --headless --path . -- --audit-studio
```

Windows 导出预设指向同级目录 `../EchoCity-Check-R5.7-Windows/`。导出前请检查目标路径，避免覆盖本地已有的发布版。独立内容工作台、旧版对照程序、交互设定集与 Windows 发行包单独维护。
