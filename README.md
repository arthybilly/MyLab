<p align="center"><img src="docs/assets/mark.svg" width="86" alt="MyLab 标志"></p>
<h1 align="center">MyLab</h1>
<p align="center">FPS 瞄准训练器　·　Windows x64　·　V1.0<br>开发者　瞄准的男人</p>

MyLab 是一款免费的单机 FPS 瞄准训练器。可以直接练习跟枪、定位和目标切换，也可以在三维工坊里摆放掩体、修改目标运动轨迹，搭建自己的训练场。

**[下载 Windows 安装版](https://github.com/arthybilly/MyLab/releases/download/v1.0/MyLab_Setup_V1.0.exe)**　·　[免安装版](https://github.com/arthybilly/MyLab/releases/download/v1.0/MyLab.exe)　·　[项目源码](https://github.com/arthybilly/MyLab/releases/download/v1.0/MyLab-V1.0-source.zip)　·　[校验清单](https://github.com/arthybilly/MyLab/releases/download/v1.0/SHA256SUMS.txt)

> [MyLab 官网](https://arthybilly.github.io/MyLab/) · [版本发布记录](https://github.com/arthybilly/MyLab/releases)

![MyLab 主页](docs/assets/home.png)

## 安装与第一局

1. **安装版**　运行 `MyLab_Setup_V1.0.exe`，选择目录并按中文向导安装。**免安装版**　把 `MyLab.exe` 放到固定目录后直接运行。两者任选其一，无需安装 Godot。
2. 打开「游戏设置 → 鼠标设置」，选择灵敏度模式，填写游戏腰射灵敏度和鼠标 DPI。DPI 用于估算转身距离。三角洲行动还可填写游戏内 FOV 和屏幕距离系数，结果为 PC 腰射估算，不包括开镜和载具。
3. 在「视角设置」中调整训练视野。水平范围为 80°–110°，新配置默认 103°。修改后点「保存并应用」。
4. 在「项目选择」中选「水平跟枪」，先试入门难度和 30 秒训练。保持准星覆盖目标。若启用按住跟枪，请同时按住鼠标左键。
5. 在结算页查看每 5 秒的表现。点「训练回放」查看本局，关闭回放可再看。**进入历史成绩、重新训练或返回主页都会清除本局回放。**

Windows 版目前没有数字签名。可在下载目录打开 PowerShell，运行 `Get-FileHash .\MyLab_Setup_V1.0.exe -Algorithm SHA256`，与 SHA256SUMS.txt 对应行核对。其他文件请替换文件名。哈希只用于核对文件内容。

## 训练与工坊

| 训练方式 | 可选项目举例 | 练习重点 |
| --- | --- | --- |
| 跟枪 | 水平、垂直、随机、横移跳跃、遮挡跟枪 | 持续覆盖移动目标 |
| 定位 | 6目标定位、微调定位、大角度定位、360° 定位 | 看准后单击，减少空枪 |
| 反应与切换 | 反应速度、目标切换 | 控制抢跑，连续命中后换目标 |

共有 15 项内置训练，提供入门、简单、普通、困难四档和自定义参数。限时训练可选 30 秒或 60 秒。无限时间不计分、不写成绩。

| 项目选择 | 六目标定位 |
| --- | --- |
| ![内置项目](docs/assets/projects.png) | ![六目标定位训练](docs/assets/training.png) |

进入「创意工坊 → 新建项目」，从素材库放置一个玩家出生点和至少一个训练目标。普通几何体可用作场景物件。选中目标后按 5，设置直线、随机或抛物线运动，按 F5 试练，再用 Ctrl + S 保存。已保存地图可在「项目选择 → 自定义项目」中训练。

| 创意工坊示例 | 鼠标灵敏度设置 |
| --- | --- |
| ![工坊示例场景](docs/assets/workshop.png) | ![三角洲行动参数](docs/assets/settings.png) |

## 成绩与回放

从项目卡片打开「成绩」，按时长和配置查看趋势、导出 CSV 或用历史参数重练。内置限时训练的回放只存在于本次结算，橙线表示瞄准轨迹，蓝线表示目标轨迹。工坊训练和无限时长没有回放。下图使用模拟训练数据。

| 分段表现 | 第一人称回放 |
| --- | --- |
| ![结算统计](docs/assets/results.png) | ![回放界面](docs/assets/playback.png) |

## 默认快捷键

| 场景 | 按键 | 操作 |
| --- | --- | --- |
| 训练 | Esc / R | 暂停或继续 / 重新训练 |
| 训练 | 按住 Alt | 释放鼠标 |
| 训练 | F11 / F3 | 切换全屏 / 显示帧率 |
| 工坊 | WASD、Q / E、右键拖动 | 水平移动、下降 / 上升、旋转视角 |
| 工坊 | 1 / 2 / 3 / 4 / 5 | 选择 / 移动 / 旋转 / 缩放 / 运动设置 |
| 工坊 | F / Home / End | 聚焦选中物体 / 重置视角 / 贴地 |
| 工坊 | Ctrl + Z / Ctrl + Y | 撤销 / 重做 |
| 工坊 | Ctrl + S / F5 | 保存地图 / 测试训练 |

## 本地数据与联网

安装版和免安装版共用本机用户数据。按 Win + R，输入 `%APPDATA%\Godot\app_userdata\MyLab` 后回车即可查看。退出程序后复制该目录可备份设置、成绩和地图。旧成绩文件中原有的回放不会被主动删除。

训练无需登录。默认启动时向 GitHub 查询正式版本，可在「游戏设置 → 软件更新」关闭。检查更新不会上传地图和成绩，也不会自动安装。关于页的微信赞赏完全自愿。

## 从源码运行与构建

使用 **Godot 4.8 Stable 标准版**，渲染方式为 Forward+。打开 Godot 项目管理器，导入解压目录中的 `project.godot`，等待资源导入完成，按 F5 运行主场景。无需 .NET。

要导出 Windows x64 独立程序，请先安装与编辑器版本匹配的导出模板。以下 PowerShell 命令从项目根目录运行，假设 Godot 控制台程序已加入 PATH 并可通过 godot 调用。

~~~powershell
New-Item -ItemType Directory -Force builds/V1.0
godot --headless --import
godot --headless --export-release "Windows Desktop" builds/V1.0/MyLab.exe
~~~

要生成中文安装包，请另外安装 Inno Setup 7 和简体中文语言文件。在 ISCC 已加入 PATH 的环境中运行以下命令。

~~~powershell
Set-Location builds/installer
ISCC.exe /DRelease=1.0 MyLab.iss
~~~

安装包输出至 `builds/installer/dist/`。源码包包含图标和安装脚本，不含引擎、导出模板和安装包编译器。

| 目录 | 内容 |
| --- | --- |
| scripts | 训练目标、成绩、回放采样和更新检查 |
| ui | 主页、项目、设置与结算 |
| workshop | 场景编辑器和自定义训练 |
| scenes、materials、branding | 场景、材质和品牌资源 |
| builds | 开发测试脚本、模拟样本和打包脚本 |

## 授权状态

MyLab 免费使用，计划开源。项目许可证尚未确定，当前版本不授予额外的源码再分发权限。Logo、微信赞赏码及其头像的授权范围需单独确认。Godot 和第三方组件声明可在「游戏设置 → 关于 MyLab → 第三方组件声明」中查看。

献给每一位热爱 FPS 的玩家。
