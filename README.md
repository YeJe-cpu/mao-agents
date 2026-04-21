# Mao Agents

![Mao Agents](hero-thumbnail.png)

让毛主席、毛教员那些有力量的话，常伴你左右。

`Mao Agents` 是一个住在 macOS Dock 上方的小 companion。  
它会在桌面边缘走来走去，在你疲惫、emo、想泄气的时候，突然弹出一句《毛泽东选集》里的话，把人往回拽一下。

你也可以把它切成“火柴人 + 自定义头像”模式，让熟悉的人替你把这些话说出来。  
如果你不想只用默认语录，也可以自己导入别的金句库，比如纳瓦尔、王阳明，或者任何你真正相信的话。

> English README will be added later.

## Demo

这里后续会补充实际截图和 GIF：

- 金句弹窗演示
- 火柴人头像模式演示
- 导入金句库演示

## 项目现状

- 当前仓库包含：
  - 完整源码
  - 可本地构建的 Xcode 工程
  - 可生成的通用安装包流程（`Intel + Apple Silicon`）
- 当前发布目标：
  - GitHub 仓库存源码
  - GitHub Releases 提供用户可直接下载的 `dmg` / `zip`
- 当前发布状态：
  - 功能层面已基本可用
  - 已完成基础品牌清理与 Release 命名收口
  - 当前采用“先 GitHub 开源 + GitHub Releases 分发”的策略

## 核心特性

- 金句系统
  - 点击角色直接弹出金句
  - 支持按分钟配置自动弹出
  - 气泡内支持“再抽一条”
  - 抽取逻辑尽量减少重复，保留“盲盒感”
- 金句库维护
  - 支持从菜单栏导入一大段文本
  - 内置轻量清洗逻辑，可处理常见“金句整理帖”样式文本
  - 支持恢复内置金句库
- 第二形象系统
  - 每个角色可独立切换为“头像火柴人”
  - 上传图片时直接进入圆形取景编辑
  - 支持拖拽位置、调整缩放、应用后直接生效
  - 支持重置回默认 emoji
- 原版角色模式
  - 默认仍保留原项目的两个视频角色
  - 原版角色同样可以弹出金句
  - 若你喜欢原项目的可爱风格，也可以继续直接使用
- 不挡操作的交互
  - 角色支持沿 Dock 拖拽挪开
  - 避免默认自动避让导致“点不到角色”
- 低存在感保留原能力
  - 原项目 AI terminal 相关能力没有被暴力拆掉
  - 但不再是主交互，只保留为低存在感的可选入口

## 为什么不是原版 lil-agents

原版 `lil-agents` 的主叙事是“一个住在 Dock 上方、能打开 AI 终端的小角色”。

这个 fork 的主叙事已经改成：

- 更像一个桌面上的陪伴型角色
- 更强调鼓舞提醒，而不是命令行入口
- 更强调可玩性、自定义头像和情绪价值

换句话说，这不是在原项目上“加一个小 feature”，而是把同一套桌面角色机制，转向了一个不同的使用场景。

## 安装

### 普通用户

后续请直接前往 GitHub Releases 下载：

- `MaoAgents-...-universal-macos.dmg`
- 或 `MaoAgents-...-universal-macos.zip`

下载后：

1. 打开 `dmg` 或解压 `zip`
2. 把 `.app` 拖到 `Applications`
3. 启动应用

普通用户不需要打开 Xcode。

### 如果 macOS 提示“无法打开”或“来自身份不明的开发者”

在当前发布策略下，部分机器上可能会遇到系统拦截。常见解决方式：

1. 在 Finder 里找到应用
2. 右键应用，选择“打开”
3. 再次确认“打开”

如果还是被拦住，可以尝试：

1. 打开“系统设置”
2. 进入“隐私与安全性”
3. 在最近的安全提示区域里允许该应用打开

这不是应用本身损坏，而是因为当前公开版本暂未走 Apple Developer Program 的正式签名与 notarization 流程。

### 当前状态说明

目前仓库已经可以构建出 `universal` 安装包。

当前公开发布策略会优先采用：

- GitHub 仓库存源码
- GitHub Releases 提供 `dmg` / `zip`
- 不把 Apple Developer Program / Developer ID / notarization 作为当前前置条件

这也意味着：

- 普通用户有机会直接安装并运行
- 但不同机器上，仍可能遇到“未知开发者”“右键打开”等额外步骤
- 后续如果要把安装体验做得更丝滑，再补正式签名与 notarization

## 运行环境

- macOS Sonoma 14.0 及以上
- 支持 Intel 与 Apple Silicon
- 若你要使用原项目保留的 AI terminal 能力，仍需要自行安装对应 CLI

## 从源码构建

1. 使用 Xcode 打开 `lil-agents.xcodeproj`
2. 选择 `LilAgents` scheme
3. 直接运行

如果你无法直接运行 Release 安装包，也可以通过源码方式自行构建。

若你要生成通用安装包，可以使用：

```bash
bash scripts/release/build_release.sh --arch universal
```

当前脚本会产出：

- `dist/release/*.dmg`
- `dist/release/*.zip`
- 对应的 `sha256` 文件

## 路线图

- [x] 金句点击触发
- [x] 自动定时弹句
- [x] 气泡内“再抽一条”
- [x] 文本导入与基础清洗
- [x] 头像火柴人模式
- [x] 上传时直接编辑圆形头像
- [x] reset 回默认 emoji
- [x] 角色可拖拽挪开
- [x] 品牌与发布清理
- [ ] 英文 README
- [ ] demo 素材补充

## 隐私

`Mao Agents` 的桌面角色、金句弹窗、头像素材和本地金句库都以本地运行逻辑为主。

- 金句库文件存放在本地
- 头像素材与裁切结果存放在本地
- 应用本身不以云端账号系统为前提

如果你启用原项目保留的 AI terminal 能力，那么与对应 AI 提供方的交互，仍受对应 CLI 与服务商规则约束。

## 致谢

本项目基于原项目 `lil-agents` 演化而来。

- 原项目仓库：`ryanstephen/lil-agents`
- 本项目的改造重点是产品定位与交互场景，而不是否认原项目本身的价值

## License

沿用原项目许可证，详见 [LICENSE](LICENSE)。
