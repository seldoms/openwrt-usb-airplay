# 当前状态（2026-11-28）

- 目标：苹果设备 AirPlay → OpenWrt 路由器直连 USB 音箱。
- 宿舍路由器已切到 AirPlay 2 试用服务 `airplay-usb2`（`/opt/airplay-usb2/`）；旧版 AirPlay 1 已停止，文件和配置保留。未重启路由器、未动防火墙或开机项；路由器重启会回到旧版。
- AirPlay 2 试用版（Shairport Sync 5.6.3 + NQPTP 1.2.9，均为 `smi11`）已用 `build-airplay2.sh` 构建，产物 `build/airplay2/dist/` 约 8.8 MB。旧 `dist/` 不变，新旧产物哈希和脚本语法均通过。
- ARM64 Alpine 容器（模拟 USB）已验证依赖加载、NQPTP 握手、AirPlay 2 启动与 `_airplay._tcp` 广播到 TCP 7000、新旧服务互斥、NQPTP 退出后清理、重新启动及正常停止。
- 路由器实测文件哈希、运行库、`smi11`、NQPTP UDP 319/320 和 AirPlay TCP 7000 均通过；Mac 已通过 Bonjour 解析新版并连接 TCP 7000。
- 用户确认 Mac 能连上且 USB 音箱出声，体感延迟一秒多；未区分操作响应延迟和影音偏移，也未测量端到端延迟。反复重连及持续播放待验证，原先偶发连不上根因仍未确认。
- 2026-11-28：README 提供简中、英语（英美共用）、法语、俄语完整文档，页首可切换；AirPlay 1 和 AirPlay 2 的验收状态分开记录。主 README 提供发行说明所用的 `#airplay-2` 锚点；本轮未变更设备或重建发布产物。

# 下一步

1. 保持新版试用，继续验证反复重连和持续播放。如果要优化延迟，先区分播放/暂停响应与影音偏移；不要把同步补偿或解码缓冲参数当成降低端到端延迟的开关。
2. 若失败，区分「找不到音箱」「找到但连不上」和「连上不出声」，按 `README.md` 的「AirPlay 2 试用」排查。需回滚时先停 `airplay-usb2`，再启 `airplay-usb`，不必重启路由器。
3. GitHub 仅同步 AirPlay 2 试用源码、通用配置和文档。对外发布二进制前另行补全依赖许可证与对应源码交付，不复用 0.1.0 的打包脚本。

# 已踩过的坑

- 定制固件缺声卡模块，不能强装滚动源其他内核模块。
- 此音箱固定 48kHz，不能把 Shairport 44.1kHz PCM 直接送 USB。
- libmaru 需要显式 claim 控制接口；设备未声明采样率控制时不可强制 SET_CUR。
- Shairport 二进制启用 Avahi 时，配置不能指定未编译的 tinysvcmdns，否则启动失败。
- Shairport 和 USB 播放器必须成对监管，停止或异常时清理另一个，避免争抢接口。
- NQPTP 1.2.9 的共享内存对象按实例命名，不要用固定 `/dev/shm/nqptp` 判断是否启动成功。
- 路由器 BusyBox `flock` 不支持 `-w`；切换等待 USB 锁用 `flock -n` 加有上限的轮询。首次切换遇到此问题后已恢复旧版，随后用非阻塞轮询切换成功。

# 0.1.0 发行

- GitHub [v0.1.0](https://github.com/seldoms/openwrt-usb-airplay/releases/tag/v0.1.0) 已从预发行改为最新正式发行，标签仍指向 `fecf462`。安装包、项目源码包、依赖源码包和 `SHA256SUMS` 的 GitHub SHA-256 均与本地一致。
- 这是 AirPlay 1 ARM64 musl 实验安装包，不是原生 OpenWrt APK/IPK，未发布到 GitHub Packages。AirPlay 2 仍仅提供源码构建试用。
- 所带库版本与许可证在 COMPONENTS.json、licenses/；安装保留配置并备份，卸载归档。安装脚本未在生产路由器重新安装，避免中断已运行音响；ARM64 Alpine 容器已通过首次安装、覆盖安装保留名称、卸载归档；rc.common 用桩替代，真实 procd 先前实机验证，本轮未重复。
