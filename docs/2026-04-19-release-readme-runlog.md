# Mao Agents 发布与 README Runlog

## 任务目标

- 产出一版中文 README 初稿，作为未来开源仓库首页说明
- 把“发布清理”从口头共识沉淀为可执行清单
- 明确用户后续需要自己参与的 Apple Developer / 签名 / notarization 步骤

## 本轮输入

- 用户确认：
  - 先写中文版 README，再在其基础上出英文版
  - 最终公开仓库希望同时具备：
    - 源码
    - 用户可直接下载的安装包
  - 品牌不再沿用 `lil agents`，而是收敛到 `Mao Agents`
- 已有工程事实：
  - 已能构建 `universal` 安装包
  - 当前 app 仍使用原项目产品名、Bundle ID、Sparkle 更新源
  - 当前签名仍是 ad-hoc，仅适合本地运行与开发分发

## 本轮动作

1. 回看现有 README、项目上下文、设计文档、最小发布清单。
2. 核对工程中的发布关键事实：
   - 产品名仍为 `lil agents`
   - Bundle ID 仍为 `com.lilagents.app`
   - Sparkle 仍指向原项目 feed
   - 构建产物为 `universal`
   - 签名仍为 ad-hoc
3. 将 README 改写为中文首稿，主叙事从 AI terminal 转向：
   - 金句系统
   - 第二形象系统
   - 拖拽挪开
   - 从 GitHub Releases 直接安装
4. 将“发布清理 + 签名/notarization”沉淀为文档，便于后续逐步执行。

## 当前判断

- 仓库层面：已接近可公开整理阶段
- 产品层面：功能开发已基本通过验收
- 发布层面：还差一轮“品牌与分发清理”

## 下一步

- 先让用户审 README 中文稿
- 然后执行品牌清理：
  - 产品名
  - Bundle ID
  - Sparkle
  - Release 产物命名
- 再进入 Developer ID 签名与 notarization

## 验收映射

- 验收项 A：README 能让外部用户快速理解“这是什么、和原项目有什么不同”
  - 对应产物：`README.md`
- 验收项 B：发布前还缺什么，不再散落在聊天里
  - 对应产物：`docs/2026-04-19-release-readme-summary.md`
- 验收项 C：后续签名/notarization 需要用户做什么，有清晰步骤
  - 对应产物：`docs/2026-04-19-release-readme-summary.md`
