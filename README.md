<div align="center">

# 🎵 OpenWrt USB AirPlay

**简体中文** · [English](README.en.md) · [Français](README.fr.md) · [Русский](README.ru.md)

### 路由器已经会翻山越岭了，顺便让它唱首歌。

**一台 OpenWrt 路由器 · 一个 USB 音箱 · 苹果设备点一下 AirPlay**

![ARM64](https://img.shields.io/badge/ARM64-musl-009688?style=for-the-badge)
![AirPlay](https://img.shields.io/badge/AirPlay-1_%2B_2_trial-111111?style=for-the-badge&logo=apple)
![USB Audio](https://img.shields.io/badge/USB_Audio-Userspace-7C3AED?style=for-the-badge)
![Status](https://img.shields.io/badge/STATUS-Experimental-FF6B35?style=for-the-badge)

**没有声卡内核模块？那就试试从用户态把声音送过去。**

[为什么做](#why) · [怎么做到](#how-it-works) · [快速上手](#quick-start) · [AirPlay 2 试用](#airplay-2) · [边界说明](#limitations) · [实验发行包](#experimental-release)

**[下载 v0.1.0 · AirPlay 1 · ARM64 musl](https://github.com/seldoms/openwrt-usb-airplay/releases/tag/v0.1.0)**

</div>

---

<a name="why"></a>

## 🍎 起因：就想让这个音箱响起来

需求朴素得很：**USB 音箱已经插在路由器上，能不能让 iPhone、iPad、Mac 直接通过 AirPlay 播音乐？**

不想为了一个现成音箱，再添一台常开电脑。路由器天天在线，USB 口也在，怎么看都该轮到它打第二份工了。

于是先看了 [AirConnect](https://github.com/philippe44/AirConnect)。名字挺对味，但它实际做的是 **AirPlay → UPnP / Sonos / Chromecast 网络播放器** 的桥接，不能直接驱动路由器上的 USB 音箱。

真正适合接收 AirPlay 的是 [Shairport Sync](https://github.com/mikebrady/shairport-sync)。不过，把它接上音箱之前，还有一堵墙。

## 🧱 卡点：USB 看见了，声卡却不存在

实机检查发现：

| 检查项 | 结果 |
| --- | --- |
| USB 枚举 | 能看到 `HIFI MINI HD SOUND` |
| 音频接口 | 标准 UAC1，确实能传音频 |
| `/dev/snd` | 没有 |
| 声卡内核模块 | 没有 |
| 当前软件源 | 没找到匹配定制内核的音频模块 |

这台路由器跑的是定制 ImmortalWRT，内核 `6.12.80`。普通安装方案需要 ALSA 和 `kmod-usb-audio`，但现有固件没带，软件源也没提供匹配包。

**USB 能识别，不代表系统已经会播放。** 抓一个其他内核的模块硬塞进去，也不是靠谱的解决办法。

所以，我们转去 GitHub 找另一条路：有没有能直接使用 USB、绕过声卡内核模块的播放器？

<a name="how-it-works"></a>

## 🔓 破局：从用户态直达 USB

找到了一个 2012 年的老项目：[Themaister/libmaru](https://github.com/Themaister/libmaru)。

它用 **libusb 在用户态实现 USB Audio 播放**，可以不经过 ALSA 和 `snd` 内核模块。另一个查到的 libuac 项目只支持音频输入，所以没有采用。

接下来没有直接照搬示例，而是先读取音箱的 USB 描述符，确认这台设备的实际要求：

- VID / PID：`e5b7:0811`。
- UAC1、full-speed USB。
- 双声道、16 位 PCM、固定 **48 kHz**。
- 播放端点 `0x02`，未声明采样率控制能力。

然后做了几件具体的事：

1. **修正接口占用。** 原 libmaru 在没有内核驱动时，遗漏了控制接口的显式 claim；补上这一步。
2. **尊重设备能力。** 音箱固定 48 kHz，且未声明频率控制，跳过它不支持的 `SET_CUR` 采样率请求。
3. **先听一声。** 在 ARM64 Alpine 容器中构建小播放器，上传路由器，发送一秒低音量测试音。程序正常返回，现场确认听到了。
4. **接上苹果设备。** 编译 Shairport Sync 4.3.6，使用 stdout 输出 PCM；libsoxr 将 44.1 kHz 转为音箱需要的 48 kHz，再交给 libmaru。
5. **让它能被发现。** 复用路由器已有的 Avahi，绑定 LAN 接口，通过 mDNS 广播 AirPlay 名称。
6. **收成一个服务。** 程序放入持久目录，交给 OpenWrt procd 管理；两端成对启停，异常后自动重启。

苹果设备选中音箱，音乐真的响了。路由器的副业，正式开张。🎉

```mermaid
flowchart LR
    A[🍎 iPhone / iPad / Mac] -->|Classic AirPlay| B[Shairport Sync]
    B -->|44.1 kHz · S16LE · 双声道| C[libsoxr 重采样]
    C -->|48 kHz · S16LE · 双声道| D[libmaru + libusb]
    D -->|USB 等时传输| E[🔊 USB 音箱]
```

> 这套方案用的是 libmaru 核心播放库，不使用它的 CUSE / OSS 桥接层，因此不需要 FUSE / CUSE。

## 🧪 牛有没有吹过头？看验收记录

下表记录的是 **AirPlay 1（Classic）** 的实机验收。

| 项目 | 状态 |
| --- | --- |
| USB 低音量测试音 | ✅ 实际听到 |
| 苹果设备 AirPlay 音乐播放 | ✅ 用户确认 |
| 自定义中文设备名 | ✅ mDNS 发现通过 |
| 持久目录与开机启动注册 | ✅ 已配置 |
| 服务停止 / 启动、清理播放器 | ✅ 已验证 |
| 播放器被终止后自动恢复 | ✅ 已验证 |
| 整机重启后的冷启动播放 | ⏳ 未实测 |
| USB 拔插恢复 | ⏳ 脚本已实现等待与检测，未实测 |
| 长时间连续播放与影音同步 | ⏳ 未完整验收 |

已验证环境：**ImmortalWRT r0-33de2be / Linux 6.12.80 / ARM64 musl**，音箱为杰理 `HIFI MINI HD SOUND`。

**AirPlay 2 试用：** 同一套设备上，Mac 已能通过 Bonjour 发现音箱，用户确认能连上并出声。体感延迟一秒多，未做端到端测量；反复重连、持续播放和多房间同步仍待验证。

<a name="quick-start"></a>

## 🚀 让你的路由器也开口

初次部署可使用下面的 AirPlay 1 方案。Mac 上经常发现不了或选中后连不上，也可以试用[独立的 AirPlay 2 构建](#airplay-2)，但升级不能替代对局域网发现和连通性的排查。

### 1. 先确认硬件

当前播放器与服务检测逻辑固定适配 `e5b7:0811` 音箱及上述格式。**其他 USB 音箱需要先检查描述符并适配，不能直接承诺通用支持。**

路由器需要 ARM64 musl 环境、可访问的 `/dev/bus/usb`、已运行的 Avahi，以及对应的 Avahi 运行库。默认 LAN 接口为 `br-lan`。

### 2. 构建

宿主安装并启动 Docker，然后运行：

```sh
sh build.sh
```

构建在 ARM64 Alpine 容器里完成，生成 `dist/`。Shairport Sync 固定源码提交；Alpine 依赖尚未锁定内容摘要，构建结果不保证逐字节相同。

> 构建会覆盖 `dist/`。本地已验证程序留档需要保留时，请先备份。预编译实验包见 [Releases](https://github.com/seldoms/openwrt-usb-airplay/releases)。

### 3. 部署文件

先停止旧播放实例，避免两个播放器争抢 USB 接口。将文件按下表放到路由器：

| 本地文件 | 路由器路径 |
| --- | --- |
| `dist/shairport-sync`、`dist/maru-player` | `/opt/airplay-usb/` |
| `dist/lib/*` | `/opt/airplay-usb/lib/` |
| `openwrt/run.sh`、`openwrt/airplay.conf` | `/opt/airplay-usb/` |
| `openwrt/airplay-usb.init` | `/etc/init.d/airplay-usb` |

在路由器执行：

```sh
chmod 700 /opt/airplay-usb/run.sh /opt/airplay-usb/maru-player /opt/airplay-usb/shairport-sync /etc/init.d/airplay-usb
/etc/init.d/airplay-usb enable
/etc/init.d/airplay-usb start
/etc/init.d/airplay-usb status
```

苹果设备连接同一局域网，播放音乐，在 AirPlay 列表选择 **OpenWrt USB Speaker**。

### 4. 给音箱起个名字

修改 `/opt/airplay-usb/airplay.conf`：

```conf
general = {
 name = "客厅的快乐源泉";
 output_backend = "stdout";
 mdns_backend = "avahi";
 interface = "br-lan";
 port = 5000;
 volume_range_db = 45;
 default_airplay_volume = -20;
};
```

保留文件中其他需要的配置，然后执行：

```sh
/etc/init.d/airplay-usb restart
```

中文可以，正经名字可以，骚名字也可以。先把手机音量放低一点。🔈

<a name="airplay-2"></a>

## AirPlay 2 试用

AirPlay 2 是音频串流；AirDrop（隔空投送）是传文件，两者不是一回事。这里使用 [Shairport Sync 5.6.3](https://github.com/mikebrady/shairport-sync/releases/tag/5.6.3) + [NQPTP 1.2.9](https://github.com/mikebrady/nqptp/releases/tag/1.2.9)，共享内存协议均为 `smi11`。新配置强制 AirPlay 2，不会静默降级；stdout 固定输出 44.1 kHz、S16LE、双声道，沿用原 USB 播放链。

启动 Docker 后，在 Mac 上执行 `sh build-airplay2.sh`，产物在 `build/airplay2/dist/`。试用版仅提供源码构建，不提供预编译安装包。旧 `dist/`、0.1.0 发行包和路由器上的旧服务不受影响；不要用 0.1.0 的脚本给新版打包。

手工切换前，先确认路由器还是 ARM64 musl、Avahi/D-Bus 已运行、`flock` 可用、`/dev/shm` 可写、UDP `319/320` 没有被别的 PTP 服务占用，TCP `7000` 可用于 AirPlay。NQPTP 控制端口 UDP `9000` 仅供本机使用；不要打开 WAN 防火墙端口，也不要把 mDNS 的 `interface` 参数当成防火墙。任何一项未满足，先保留旧服务运行。

1. 将试用产物放到新目录 `/opt/airplay-usb2/`，在该目录运行 `sha256sum -c SHA256SUMS`。设置 `airplay.conf` 的 `interface` 为实际 LAN 接口，保留 `stdout` 段。运行 `LD_LIBRARY_PATH="$PWD/lib" ./shairport-sync -V` 和 `LD_LIBRARY_PATH="$PWD/lib" ./nqptp -V`，确认两者均为 `smi11`。
2. 将 `airplay-usb2.init` 安装为 `/etc/init.d/airplay-usb2` 并设为可执行。**先停旧服务，再启新版**：`/etc/init.d/airplay-usb stop`，然后 `/etc/init.d/airplay-usb2 start`。第一次只做试用，不修改开机启动项。
3. 让 Mac 接入同一可信 LAN，在控制中心「声音」选择 **OpenWrt USB Speaker (AirPlay 2)**。反复断开、重连，并试播一首歌；若未列出音箱，在 Mac 上用 `dns-sd -B _airplay._tcp local.` 检查发现，重点查访客网络隔离、VLAN 或 mDNS 转发。若能发现但连不上，查路由器 `logread` 中的 Shairport / NQPTP 报错，以及 LAN 上的 TCP `7000`、UDP `319/320` 连通性。
4. 要回滚，执行 `/etc/init.d/airplay-usb2 stop`，再执行 `/etc/init.d/airplay-usb start`；不改旧配置，不重启路由器。单设备已确认出声，不代表反复重连、持续播放和多房间同步均已通过。

## 🛠️ 日常运维

```sh
/etc/init.d/airplay-usb status   # 查看状态
/etc/init.d/airplay-usb restart  # 重启音频服务
/etc/init.d/airplay-usb stop     # 停止
/etc/init.d/airplay-usb disable  # 取消开机启动
logread | grep -E 'run.sh|shairport|USB audio'
```

- procd 监管接收器和 USB 播放器，任一退出后清理另一端，再重新启动。
- FIFO 和锁放在 `/var/run/airplay-usb`；日志进入系统环形日志，避免持续增长的日志文件。
- 不需要重启网络，也不需要为它开放 WAN 端口。
- 固件升级若需保留文件，将 `/opt/airplay-usb/` 和 `/etc/init.d/airplay-usb` 加入 `/etc/sysupgrade.conf`。升级后仍需核对 ABI 和 Avahi 依赖。

<a name="limitations"></a>

## 🚧 先把牛皮吹到这里

- **这是特定设备上验证过的实验项目。** 不是通用 USB Audio 驱动，也不是成熟音频发行版。
- 已实机验证的 0.1.0 使用 **Classic AirPlay / AirPlay 1**；AirPlay 2 试用版不承诺多房间同步。
- AirPlay 2 不等于低延迟。此设备从 Mac 播放已确认能出声，但用户报告有一秒多的体感延迟，未做端到端测量。播放端协商的缓冲和 USB 输出队列都会影响延迟；不适合游戏或实时通话。
- libmaru 是老代码，描述符边界检查、错误处理、资源清理与更多设备兼容性仍需改进。
- 发行压缩包提供安装/归档卸载脚本；不是原生 APK/IPK 包，不受包管理器跟踪。

## 📦 代码在哪儿

```text
src/player.c                      PCM 接入、重采样与测试音
src/libmaru/                      已适配的上游核心库
src/libmaru/device-adaptation.patch  相对上游的差异记录
openwrt/                          procd 服务、运行脚本与配置模板
build.sh                          ARM64 Docker 构建入口
build-airplay2.sh                 AirPlay 2 独立试用构建，输出 build/airplay2/dist/
licenses/                         上游版权与许可证
HANDOFF.md                        验收记录与后续工作
```

补丁已经应用在源码中，**不要重复应用**。

## 🙏 站在老项目的肩膀上

| 项目 | 用途 / 来源 |
| --- | --- |
| [Shairport Sync](https://github.com/mikebrady/shairport-sync) | AirPlay 接收；固定提交 `046b59851315f706d8e449fb9305e9f029811a71` |
| [libmaru](https://github.com/Themaister/libmaru) | 用户态 USB 播放；基于 `9a2ac0635f12485f15d68b90eed3f60ab9a86123` |
| [libusb](https://libusb.info/) | 用户态 USB 访问 |
| [libsoxr](https://sourceforge.net/projects/soxr/) | 采样率转换 |
| [Avahi](https://avahi.org/) | 局域网服务发现 |

本项目由作者与 AI 协作完成排查、适配及部署；实际播放由现场验证。核心能力来自上述开源项目，感谢原作者。

### 许可证说明

libmaru 源码及其修改遵循 **LGPL-2.1-or-later**，保留原始版权声明；Shairport Sync 的版权与许可见 `licenses/` 及其源码。**本项目新增播放器、脚本与文档尚未单独授予开源许可证，公开源码不代表无限制授权。**

仓库不分发构建生成的依赖库。未来若发布二进制，应补齐各依赖许可证及对应源码获取方式。

---

<div align="center">

**一个插在 USB 口上的音箱，终于等到了自己的 AirPlay 名字。**

🎶 让闲着的接口，干点快乐的事。

</div>

<a name="experimental-release"></a>

## 📥 实验发行包

从 [v0.1.0](https://github.com/seldoms/openwrt-usb-airplay/releases/tag/v0.1.0) 下载 `openwrt-usb-airplay-0.1.0-aarch64-musl.tar.gz` 和 `SHA256SUMS`，核对安装包的 SHA-256 后再解压。在满足上文硬件与 Avahi 前提的路由器上运行 `sh install.sh`。安装脚本会备份旧版本并保留音箱名称配置，再启用服务。`sh uninstall.sh` 停用并归档文件，不销毁配置。若正在运行 AirPlay 2，先停 `airplay-usb2`，不要让两版争抢 USB。

这是针对已验证设备的 **AirPlay 1 实验安装包**，含应用自带的动态库、许可证与组件版本清单。`dependency-sources.tar.gz` 提供所带库的上游源码及 Alpine 打包配方；本项目完整源码见同版本源码归档。安装包在 GitHub **Releases** 的附件里，不是原生 OpenWrt APK/IPK，也没有 GitHub **Packages** 软件源。AirPlay 2 仍需从源码构建。
