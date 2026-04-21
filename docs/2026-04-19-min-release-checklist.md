# Lil Mao Agent 最小发布清单（2026-04-19）

## 一、当前已完成

- 已支持一键构建 `universal` 产物（`x86_64 + arm64`）：
  - 脚本：`scripts/release/build_release.sh`
  - 命令：`bash scripts/release/build_release.sh --arch universal`
- 已产出可上传到 GitHub Release 的文件：
  - `dist/release/MaoAgents-1.2.2-6-universal-macos.zip`
  - `dist/release/MaoAgents-1.2.2-6-universal-macos.dmg`
  - 对应 `sha256` 文件各 1 份
- 已验证架构：
  - 可执行文件架构为 `x86_64 arm64`
- 已完成基础品牌清理：
  - app 对外显示名已改为 `Mao Agents`
  - 默认 Bundle ID 已改为 `com.maoagents.app`
  - Release 产物名与 DMG 卷名已收敛到 `MaoAgents`
  - Sparkle 自动更新入口已从 app 主路径中移除

## 二、当前签名状态

- 目前是本地 ad-hoc 签名（`Sign to Run Locally`），用于开发分发可行。
- 若公开给更广泛用户，建议下一步接入：
  - Developer ID `codesign`
  - Apple notarization

## 三、给用户的最小使用路径

- 普通用户不需要 Xcode：
  - 去 GitHub 仓库的 Releases 页面下载 `zip` 或 `dmg`
  - 解压/挂载后拖到 `Applications` 即可运行
- 开发者如果要从源码构建，才需要 Xcode 或 Xcode 工具链。

## 四、当前公开分发策略

- GitHub 仓库存源码
- GitHub Releases 提供 `dmg` / `zip`
- 暂不把 Apple Developer Program / Developer ID / notarization 作为当前前置条件
- 接受不同 macOS 机器上可能出现“未知开发者 / 右键打开”的额外步骤

## 五、开源前剩余待办

- README：
  - 后续补英文版
  - 等用户提供 demo 图 / GIF 后嵌入 GitHub 可显示素材
- GitHub：
  - 等用户创建新仓库后，对接最终上传前检查
- 可选后续项：
  - 若未来想提升安装体验，再评估 Developer ID 与 notarization
