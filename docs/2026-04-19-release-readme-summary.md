# Mao Agents README 与发布清理摘要

## 一、当前结论

`Mao Agents` 现在已经具备：

- 一套基本通过验收的功能实现
- 可构建的 macOS `universal` 安装包流程
- 已完成基础品牌清理与公开分发侧收口
- 适合继续整理为公开 GitHub 仓库的代码基础

但当前方向已经调整为：

- 优先尽快把仓库开源出去
- 优先让 GitHub Releases 能提供“可下载、可安装尝试”的产物
- 暂时不走 Apple Developer Program / Developer ID / notarization

这意味着公开分发策略要从“正式 Apple 分发链路”改成“GitHub 源码 + GitHub Release 安装包”，同时接受它不是最丝滑安装体验的现实。

## 二、README 定位

README 的主叙事已经确定为：

- 它是一个运行在 macOS Dock 上方的桌面 companion
- 主价值是：
  - 金句提醒
  - 情绪陪伴
  - 自定义第二形象
- 原版 AI terminal 入口被保留，但不再是主卖点

## 三、发布前还缺什么

### 1. 品牌清理

这一项已经完成基础版本：

- 产品对外显示名已改为 `Mao Agents`
- Bundle ID 已改为 `com.maoagents.app`
- Release 产物名已改为 `MaoAgents-...`
- Sparkle 自动更新入口已从 app 主路径中移除

这里的“品牌清理”并不是为了 Apple Developer 签名服务，而是为了：

- 避免公开仓库和安装包继续看起来像原项目官方版本
- 避免安装包名字、应用名字、Bundle ID、更新源都还指向 `lil-agents`
- 避免未来用户装上后，产品认知和更新链路仍混到原项目上

### 2. 正式签名

当前产物是 ad-hoc 签名，仅适合：

- 本地开发
- 小范围自测
- 暂时性分发验证

若要公开给更多用户下载，最稳的方案仍然是：

- Developer ID Application 签名

Apple 官方说明：

- Developer ID 概览：
  https://developer.apple.com/support/developer-id/
- 在 Mac App Store 外分发 macOS 软件：
  https://developer.apple.com/macos/distribution/

### 3. notarization

Apple 官方仍建议对外分发的 macOS 软件做 notarization。

官方文档：

- Xcode Distribution 文档入口：
  https://developer.apple.com/documentation/xcode/distribution
- Notarization 自定义流程：
  https://developer.apple.com/documentation/security/customizing-the-notarization-workflow

## 四、当前已确认的不走路线

用户当前已明确：

- 不打算支付 Apple Developer Program 年费
- 不打算现在进入 Developer ID / notarization 流程
- 优先目标是尽快把项目发到 GitHub，并让用户尽量能直接下载尝试

因此，现阶段不再把“Apple 正式分发链路”当作发布前置条件。

## 五、用户后续需要自己参与的部分

下面这些步骤，我可以继续替你把文档和脚本准备好，但账号与证书动作需要你自己在 Apple 体系里完成：

1. 加入 Apple Developer Program
2. 在 Apple Developer 账号里创建或下载 `Developer ID Application` 证书
3. 在本机登录对应 Apple 账号 / 团队
4. 在钥匙串或 Xcode 中确认签名身份可用
5. 后续由我配合你把构建脚本切到正式签名
6. 再由我配合你接入 notarization

## 六、建议执行顺序

### 阶段 1：先做仓库侧可公开整理

- 定稿中文 README
- 后续补英文 README
- 清理产品名
- 清理 Bundle ID
- 处理 Sparkle 更新源
- 统一 Release 文件命名

### 阶段 2：如果未来再做正式分发

- 配置 Developer ID 签名
- 构建正式签名的 `.app`
- 导出 `.dmg` / `.zip`
- 提交 notarization
- 验证 stapler / Gatekeeper 路径
- 上传到 GitHub Releases

## 七、对用户最重要的实际结论

如果你的目标是：

### 目标 A：先把仓库开源

可以开始准备了。

### 目标 B：让普通用户下载后直接安装使用

现在也可以做到一部分，但需要接受以下现实：

- 可以在 GitHub Releases 放 `dmg` / `zip`
- 用户有机会直接安装并运行
- 但不同机器上可能会遇到 Gatekeeper、未知开发者、右键打开等额外步骤
- 体验不如正式签名 + notarization 的版本稳定

如果以后要把这条路做顺，再补：

- 品牌清理
- Developer ID 签名
- notarization

## 八、关于“能不能继续用原作者签名”

不能这么理解。

- 当前我们构建出来的产物已经是 `adhoc` 签名
- `TeamIdentifier` 为空
- 也就是说，现在并没有“继续沿用原作者正式签名”

只要你改了代码、重新构建，原作者如果曾经签过名，那份签名也不会自动继承到你的新产物上。

因此：

- 不能把“保留原形象”理解成“还能继续借原作者签名”
- 不能把“删掉原形象”理解成“签名就自动失效”
- 签名与否，取决于你自己如何构建和签名，不取决于是否保留原角色

## 九、关于公开版本是否要和原项目进一步切割

从工程风险、叙事统一性和产品定位看，当前更推荐的方向是：

- 品牌彻底改成 `Mao Agents`
- README 主叙事只写：
  - 毛选金句陪伴
  - 火柴人自定义头像
  - 可导入自己的金句库
- 原版 AI terminal 与原版角色，不再作为公开发行版首页卖点

如果未来你想把风险再压低，可以进一步考虑：

- 默认公开发行版只保留火柴人模式
- 原版角色与 AI terminal 入口改成非主路径，甚至单独移除

## 十、后续我可以继续做什么

- 把 README 中文稿继续打磨到可发布水平
- 再补英文 README
- 继续做 GitHub 上传前检查与收尾
- 把发布脚本整理成“GitHub Release 版”和“未来签名版”两条路径
- 如果你决定和原项目进一步切割，可以继续推动“公开版只主打火柴人”这条线

## 十一、当前 To Do 拆分

### 用户侧

- 准备 README 里要放的 demo 截图 / GIF
- 在自己的 GitHub 账号下创建新仓库
- 后续把仓库链接给我，用于对接上传前检查

### Codex 侧

- 继续收尾上传前准备
- 把需要沉淀的对齐信息写进项目文档
- 处理品牌清理：
  - 产品名
  - Release 命名
  - Bundle ID
  - Sparkle 更新源
- 检查仓库当前状态是否已经 ready for GitHub 上传
