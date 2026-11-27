# 维护约定

- 始终使用简体中文沟通；动手前先读 HANDOFF.md 与 README.md。
- 本项目为个人 OpenWrt USB AirPlay 实验，禁止引入公司资料、路由器凭据、真实配置副本、原始日志或其他项目内容。
- src/libmaru 是已适配的上游源码；device-adaptation.patch 仅记录差异，构建时不要重复应用。
- build.sh 用 Docker ARM64 Alpine 编译 AirPlay 1，输出 dist/；build-airplay2.sh 独立构建 Shairport Sync 5.6.3 + NQPTP 1.2.9，输出 build/airplay2/dist/，不得覆盖 dist/ 或使用 0.1.0 的打包脚本。
- OpenWrt 服务与配置模板位于 openwrt/，默认名称使用通用名称。airplay-usb2 使用独立安装目录，但和旧版共用 USB 锁；切换时必须先停正在运行的版本。
- 当前固定 e5b7:0811、48kHz S16LE 双声道；不得将单设备验证称为通用支持。输入为 44.1kHz S16LE 双声道。
- 本地检查可执行 `for script in build*.sh openwrt/*.sh openwrt/*.init; do sh -n "$script" || exit; done`；编译按需使用 `sh build.sh` 或 `sh build-airplay2.sh`。真实音频功能只能在匹配 USB 音箱上验收。
- 用户未明确授权前不要执行部署、重启设备、Git 初始化/提交/推送或创建远程仓库。
- dist/、build/、日志不要纳入源码提交；发布二进制前补全各动态依赖许可证与对应源码交付方式。
- 当前未给本地新增代码单独确定许可证；不得把上游 LGPL 自动解释为所有新增代码已完成授权。
- 改结构、命令或工作流时同步 README.md 和本文件；阶段结束更新 HANDOFF.md，区分已验证、待验证。
- 中文主文档为 `README.md`；英语、法语、俄语完整版本分别为 `README.en.md`、`README.fr.md`、`README.ru.md`。涉及构建、兼容性、验收、回滚或发行的更改，四份 README 同步维护；保留页首语言互链和通用章节锚点。

- release-tools/ 包含依赖源码收集、发行打包及安装/归档卸载脚本；releases/ 为忽略的发行产物。发布依赖源包与主源码版本必须同时可取。
