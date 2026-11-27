# 当前状态（2026-11-27）

- 目标：苹果设备 AirPlay → OpenWrt 路由器直连 USB 音箱。
- 路由器上仍是 AirPlay 1（Shairport Sync 4.3.6），本轮未连接、部署或重启路由器。旧版实机播放、启停、异常恢复和 Mac mDNS 发现已验证；用户最近报告 Mac 经常连不上，根因未确认。
- AirPlay 2 试用版（Shairport Sync 5.6.3 + NQPTP 1.2.9，均为 `smi11`）已用 `build-airplay2.sh` 构建，产物 `build/airplay2/dist/` 约 8.8 MB。旧 `dist/` 不变，新旧产物哈希和脚本语法均通过。
- ARM64 Alpine 容器（模拟 USB）已验证依赖加载、NQPTP 握手、AirPlay 2 启动与 `_airplay._tcp` 广播到 TCP 7000、新旧服务互斥、NQPTP 退出后清理、重新启动及正常停止。
- 待实机验收：目标 OpenWrt 的运行库和 NQPTP 端口、Mac 发现和反复重连、USB 实际出声及持续播放。容器通过不代表原连接问题已修复；未验证多房间同步、冷启动、USB 拔插或影音同步。

# 下一步

1. 等用户晚上回到路由器所在 LAN 后，再按 `README.md` 的「AirPlay 2 试用」核对 `/dev/shm`、Avahi/D-Bus、端口及依赖。独立安装到 `/opt/airplay-usb2/`，先停旧服务再启新版，不改开机项。
2. 用 Mac 试播并反复断开重连；区分「找不到音箱」和「找到但连不上」。失败时停 `airplay-usb2`、启动 `airplay-usb`，不必重启路由器。
3. GitHub 仅同步 AirPlay 2 试用源码、通用配置和文档。对外发布二进制前另行补全依赖许可证与对应源码交付，不复用 0.1.0 的打包脚本。

# 已踩过的坑

- 定制固件缺声卡模块，不能强装滚动源其他内核模块。
- 此音箱固定 48kHz，不能把 Shairport 44.1kHz PCM 直接送 USB。
- libmaru 需要显式 claim 控制接口；设备未声明采样率控制时不可强制 SET_CUR。
- Shairport 二进制启用 Avahi 时，配置不能指定未编译的 tinysvcmdns，否则启动失败。
- Shairport 和 USB 播放器必须成对监管，停止或异常时清理另一个，避免争抢接口。
- NQPTP 1.2.9 的共享内存对象按实例命名，不要用固定 `/dev/shm/nqptp` 判断是否启动成功。

# 0.1.0 预发行准备

- 首次源码已公开；用户要求发行版，已准备 ARM64 musl 离线安装包及依赖源码包，不是原生 APK/IPK。
- 所带库版本与许可证在 COMPONENTS.json、licenses/；安装保留配置并备份，卸载归档。安装脚本未在生产路由器重新安装，避免中断已运行音响；ARM64 Alpine 容器已通过首次安装、覆盖安装保留名称、卸载归档；rc.common 用桩替代，真实 procd 先前实机验证，本轮未重复。
