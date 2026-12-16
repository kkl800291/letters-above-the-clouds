# 云上来信（Letters Above the Clouds）

使用 **Godot 4.8（Forward+）** 开发的第三人称浮空群岛邮差探索游戏。

你将在漂浮于云海之上的群岛间担任邮递员：从清晨的白帆邮局分信室出发，漫步于风铃原野、远风风车岛与翡翠森林，驾驶「白云号」小型飞空艇穿云前往远方岛屿，替岛民递送信件、收集邮票，感受昼夜、四季与自然小动物的陪伴。

## 主要特性

- **开放浮空群岛**：包含风铃原野（白帆邮局）、远风风车岛、翡翠森林以及灯塔、梯田、温泉、观星遗迹等多座远岛。
- **飞空艇自由航行**：可在码头登艇起飞、穿云航行，靠近岛屿码头自动触发柔和泊岸。
- **信件与岛民日常**：跨岛送信与邮票图鉴存档，岛民随时间与季节活动并触发不同对话。
- **昼夜与四季交替**：清晨、白昼、黄昏、星夜光照与音乐自然交叉淡入，春夏秋冬地貌与飘落物随日历轮转。
- **自然生态与互动**：海鸥、信鸽、野兔、梅花鹿、绵羊、橘猫、温泉猕猴以及麻雀、蝴蝶、跃鱼、萤火虫等生态细节。
- **自定义卡通渲染**：基于 Godot Shader 的风格化着色、冷暖阴影联动、风吹草浪、水体与多层流动云海。

## 快速开始

### 环境要求

- [Godot Engine 4.8](https://godotengine.org/)（Forward+ 渲染后端）

### 运行项目

```bash
git clone https://github.com/kkl800291/letters-above-the-clouds.git
cd letters-above-the-clouds
godot --path .
```

也可以在 Godot 4.8 编辑器中导入 `project.godot` 后按 `F5` 运行。首次运行若需预热导入缓存，可执行：

```bash
godot --headless --path . --import
```

## 基本操作

| 按键 / 操作 | 功能 |
| --- | --- |
| `WASD` / 方向键 | 移动（按住 `Shift` 奔跑） |
| `Space` | 跳跃 / 启程 |
| `E` / 点击交互提示 | 读信、与岛民或动物互动、登艇与泊岸 |
| 鼠标拖动 / `I J K L` | 自由旋转视角 |
| 滚轮 / `+` `-` | 调整视角远近 |
| `V` / `R` | 切换自由视角与全景视角 / 重置视角 |
| `T` / `Y` | 快速切换时段 / 切换季节（体验用） |
| `F1` | 显示或隐藏操作提示 |

## 离线测试与导出

项目附带无头回归测试套件与桌面端导出脚本：

```bash
# 运行全部 headless 回归测试（需确保 godot 与 python3 在 PATH 中）
./tools/verify_headless.sh

# 导出 macOS / Windows 发行包到 ./build（需提前安装对应 Godot 4.8 导出模板）
./tools/export_release.sh
```

## 目录结构

```text
.
├── project.godot          # Godot 4.8 项目配置
├── scenes/                # 主场景与入口场景（title_room.tscn / main.tscn）
├── scripts/               # 玩法、角色、飞艇、群岛构建、系统与 UI 脚本
├── shaders/               # 卡通着色器、地形、草海、水体与云海 Shader
├── assets/                # 3D 模型（.glb）、贴图、音频与界面素材
├── docs/                  # 游戏设计文档（GDD.md）与文案规范（WRITING.md）
├── tests/                 # Godot headless 自动化回归测试
└── tools/                 # 测试与导出辅助脚本
```

## 许可协议

本项目采用**代码与美术资产分离授权**，详见 [LICENSE](LICENSE)：

- **源代码与着色器**（`scripts/`、`shaders/`、`scenes/`、`tests/`、`tools/`）：采用 [MIT License](LICENSE)。
- **美术、3D 模型与音频资产**（`assets/`）：版权所有（All Rights Reserved），仅限学习与运行本项目，未经许可不得单独提取、二次分发或用于商业用途。
