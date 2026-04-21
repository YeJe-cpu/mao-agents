# 2026-04-20 上传前准备 Runlog

## 本轮目标

- 不再讨论，直接把上传 GitHub 前的工程侧准备推进
- 优先处理会影响公开仓库与 GitHub Releases 的问题

## 本轮已执行

1. 完成基础品牌清理：
   - `PRODUCT_NAME` 改为 `Mao Agents`
   - `CFBundleDisplayName` 改为 `Mao Agents`
   - `PRODUCT_BUNDLE_IDENTIFIER` 改为 `com.maoagents.app`
2. 关闭 Sparkle 的公开更新入口：
   - 从 app 主代码里移除 “检查更新” 菜单入口
   - 去掉 `Info.plist` 中的 Sparkle feed / 公钥配置
   - 将 `appcast.xml` 清成占位说明，避免继续指向原项目 release
3. 收敛用户可见品牌文案：
   - 菜单栏 accessibility 名称改为 `Mao Agents`
   - 终端 `/help` 标题改为 `Mao Agents`
   - OpenClaw 设置说明与默认前缀同步改名
4. 收敛 Release 产物命名：
   - `scripts/release/build_release.sh` 改为生成：
     - `MaoAgents-<version>-<build>-<arch>-macos.zip`
     - `MaoAgents-<version>-<build>-<arch>-macos.dmg`
   - DMG 卷名改为 `MaoAgents`
5. 构建验证：
   - `xcodebuild -project projects/lil-mao-agent/lil-agents.xcodeproj -scheme LilAgents -configuration Release -destination 'generic/platform=macOS' build`
   - 结果：`BUILD SUCCEEDED`
6. Release 验证：
   - `bash projects/lil-mao-agent/scripts/release/build_release.sh --arch universal`
   - 结果：成功产出新的 `MaoAgents` 通用安装包

## 当前产物

- `dist/release/MaoAgents-1.2.2-6-universal-macos.zip`
- `dist/release/MaoAgents-1.2.2-6-universal-macos.dmg`
- 对应 `sha256` 文件

## 当前剩余项

- 等用户准备 README demo 图 / GIF
- 等用户创建 GitHub 新仓库
- 后续再补英文 README

## 备注

- 当前仍保留原版角色与 AI terminal 能力
- 但它们不再是 README 首页的主卖点
- 当前公开分发仍采用 unsigned / non-notarized 路线，README 已补充“无法打开时如何处理”
