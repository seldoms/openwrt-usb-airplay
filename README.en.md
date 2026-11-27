<div align="center">

# 🎵 OpenWrt USB AirPlay

[简体中文](README.md) · **English** · [Français](README.fr.md) · [Русский](README.ru.md)

### Routes packets by day. Drops beats by night.

**One OpenWrt router · One USB speaker · One tap on your Apple device**

![ARM64](https://img.shields.io/badge/ARM64-musl-009688?style=for-the-badge)
![AirPlay](https://img.shields.io/badge/AirPlay-1_%2B_2_trial-111111?style=for-the-badge&logo=apple)
![USB Audio](https://img.shields.io/badge/USB_Audio-Userspace-7C3AED?style=for-the-badge)
![Status](https://img.shields.io/badge/STATUS-Experimental-FF6B35?style=for-the-badge)

**No kernel sound driver? Fine. The USB speaker is getting its encore anyway.**

[Why](#why) · [How it works](#how-it-works) · [Quick start](#quick-start) · [AirPlay 2 trial](#airplay-2) · [Limitations](#limitations) · [Experimental release](#experimental-release)

**[Download v0.1.0 · AirPlay 1 · ARM64 musl](https://github.com/seldoms/openwrt-usb-airplay/releases/tag/v0.1.0)**

</div>

---

<a name="why"></a>

## 🍎 It started with a speaker that wouldn't sing

The question was simple: **there's already a USB speaker plugged into the router. Can an iPhone, iPad, or Mac play music through it over AirPlay?**

No need to hire another computer for the night shift. The router is already awake, and the USB port isn't doing much. Time for a side gig.

[AirConnect](https://github.com/philippe44/AirConnect) sounded promising, but it bridges **AirPlay to UPnP / Sonos / Chromecast network players**. It doesn't drive a USB speaker plugged into a router.

[Shairport Sync](https://github.com/mikebrady/shairport-sync) can receive AirPlay. Getting that audio out of the router was the hard part.

## 🧱 USB sees a speaker. The kernel sees no sound card.

Here's what the hardware reported:

| Check | Result |
| --- | --- |
| USB enumeration | `HIFI MINI HD SOUND` appears |
| Audio interface | Standard UAC1, capable of audio playback |
| `/dev/snd` | Missing |
| Kernel audio module | Missing |
| Package feed | No audio module matching the custom kernel |

The router runs a custom ImmortalWRT build on Linux `6.12.80`. The usual setup needs ALSA and `kmod-usb-audio`, but the firmware doesn't include the module and the feed has no matching package.

**Enumerates fine, plays nothing.** Forcing in a module built for another kernel isn't the answer. What if we talked to USB directly instead?

<a name="how-it-works"></a>

## 🔓 The way around: USB audio from userspace

Enter [Themaister/libmaru](https://github.com/Themaister/libmaru), a project from 2012. It plays **USB Audio through libusb in userspace**, with no ALSA or kernel sound module. Another candidate, libuac, only supported audio input.

We read the speaker's USB descriptors before touching the playback code:

- VID / PID: `e5b7:0811`.
- UAC1, full-speed USB.
- Stereo, 16-bit PCM, fixed at **48 kHz**.
- Playback endpoint `0x02`, with no advertised sample-rate control.

1. **Claim the control interface.** With no kernel driver attached, libmaru needs to claim it explicitly.
2. **Respect the descriptors.** The speaker is fixed at 48 kHz, so we skip its unsupported `SET_CUR` sample-rate request.
3. **Make it beep.** We built the player in an ARM64 Alpine container and confirmed a quiet one-second test tone on the actual device.
4. **Let Apple devices in.** Shairport Sync 4.3.6 writes PCM to stdout; libsoxr converts 44.1 kHz to 48 kHz for libmaru.
5. **Make it discoverable.** The router's existing Avahi setup advertises the receiver name over mDNS on the LAN interface.
6. **Put procd in charge.** The programs live in a persistent directory, start and stop together, and restart on failure.

We picked the speaker on an Apple device. Music came out. The router got the gig. 🎉

```mermaid
flowchart LR
    A[🍎 iPhone / iPad / Mac] -->|Classic AirPlay| B[Shairport Sync]
    B -->|44.1 kHz · S16LE · stereo| C[libsoxr resampling]
    C -->|48 kHz · S16LE · stereo| D[libmaru + libusb]
    D -->|USB isochronous transfers| E[🔊 USB speaker]
```

> This uses libmaru's core playback library, not its CUSE / OSS bridge. Neither FUSE nor CUSE is required.

## 🧪 Receipts, not marketing

These checks are for **AirPlay 1 (Classic)** on real hardware:

| Check | Result |
| --- | --- |
| Quiet USB test tone | ✅ Audible |
| Music from an Apple device | ✅ Confirmed by the user |
| Custom Chinese receiver name | ✅ Discovered over mDNS |
| Persistent install and startup registration | ✅ Configured |
| Service start/stop and player cleanup | ✅ Verified |
| Recovery after player termination | ✅ Verified |
| Playback after a cold boot | ⏳ Not tested |
| USB unplug/replug recovery | ⏳ Detection and wait logic in place; not tested |
| Long playback sessions and lip sync | ⏳ Not fully tested |

Tested on **ImmortalWRT r0-33de2be / Linux 6.12.80 / ARM64 musl** with a JieLi `HIFI MINI HD SOUND` speaker.

**AirPlay 2 trial:** On that same setup, a Mac found the receiver over Bonjour, connected, and played audible audio. The user reported a delay of a little over one second; end-to-end latency was not measured. Repeated reconnects, sustained playback, and multi-room sync still need testing.

<a name="quick-start"></a>

## 🚀 Give your router a second job

Start with the AirPlay 1 build below, or try the [separate AirPlay 2 build](#airplay-2) if your Mac often can't find or connect to the receiver. An upgrade is no substitute for checking LAN discovery and connectivity.

### 1. Check the hardware

The player and device detection target `e5b7:0811` and the format listed above. **For another USB speaker, inspect its descriptors and adapt the code first.** This isn't a universal USB Audio driver.

The router needs ARM64 musl, access to `/dev/bus/usb`, a running Avahi daemon and its runtime libraries. The default LAN interface is `br-lan`.

### 2. Build

Install and start Docker on the build host, then run:

```sh
sh build.sh
```

The ARM64 Alpine container writes to `dist/`. Shairport Sync is pinned to a source commit, but the Alpine dependencies aren't pinned by content digest, so builds aren't guaranteed to be byte-for-byte reproducible.

> This overwrites `dist/`. Back up any known-good binaries you want to keep. See [Releases](https://github.com/seldoms/openwrt-usb-airplay/releases) for the experimental prebuilt AirPlay 1 bundle.

### 3. Deploy the files

Stop any old playback instance first so two players don't fight over the same USB interface. Copy these files to the router:

| Local files | Router destination |
| --- | --- |
| `dist/shairport-sync`, `dist/maru-player` | `/opt/airplay-usb/` |
| `dist/lib/*` | `/opt/airplay-usb/lib/` |
| `openwrt/run.sh`, `openwrt/airplay.conf` | `/opt/airplay-usb/` |
| `openwrt/airplay-usb.init` | `/etc/init.d/airplay-usb` |

On the router:

```sh
chmod 700 /opt/airplay-usb/run.sh /opt/airplay-usb/maru-player /opt/airplay-usb/shairport-sync /etc/init.d/airplay-usb
/etc/init.d/airplay-usb enable
/etc/init.d/airplay-usb start
/etc/init.d/airplay-usb status
```

Connect your Apple device to the same LAN and select **OpenWrt USB Speaker** in the AirPlay menu.

### 4. Name the speaker

Edit `/opt/airplay-usb/airplay.conf`:

```conf
general = {
 name = "The Packet Jukebox";
 output_backend = "stdout";
 mdns_backend = "avahi";
 interface = "br-lan";
 port = 5000;
 volume_range_db = 45;
 default_airplay_volume = -20;
};
```

Keep any other settings you need, then run:

```sh
/etc/init.d/airplay-usb restart
```

Go tasteful, go ridiculous, go multilingual. Just go easy on the volume first. 🔈

<a name="airplay-2"></a>

## AirPlay 2 trial

AirPlay streams audio; AirDrop sends files. No drop is needed to drop a beat. This build uses [Shairport Sync 5.6.3](https://github.com/mikebrady/shairport-sync/releases/tag/5.6.3) and [NQPTP 1.2.9](https://github.com/mikebrady/nqptp/releases/tag/1.2.9), both with the `smi11` shared-memory interface. The config requires AirPlay 2 without silently falling back. The same USB playback chain takes 44.1 kHz stereo S16LE over stdout.

With Docker running on your Mac, run `sh build-airplay2.sh`. Output goes to `build/airplay2/dist/`. This trial is **source-build only**, with no prebuilt installer. It leaves `dist/`, the `0.1.0` release bundle, and the old router service alone. Don't package it with the `0.1.0` release scripts.

Before switching, confirm ARM64 musl, running Avahi and D-Bus, `flock`, writable `/dev/shm`, UDP `319/320` free of other PTP services, and TCP `7000` available. NQPTP's UDP `9000` control port is local only. Don't open WAN firewall ports or treat the mDNS `interface` setting as a firewall. If a check fails, leave the old service running.

1. Copy the trial files to `/opt/airplay-usb2/` and run `sha256sum -c SHA256SUMS` there. Set `interface` in `airplay.conf` to your LAN interface and keep the `stdout` section. Run `LD_LIBRARY_PATH="$PWD/lib" ./shairport-sync -V` and `LD_LIBRARY_PATH="$PWD/lib" ./nqptp -V` to check both for `smi11`.
2. Install `airplay-usb2.init` as executable `/etc/init.d/airplay-usb2`. **Stop the old service first:** `/etc/init.d/airplay-usb stop`, then `/etc/init.d/airplay-usb2 start`. Leave boot settings alone during the trial.
3. On the same trusted LAN, open Control Centre → Sound on the Mac and select **OpenWrt USB Speaker (AirPlay 2)**. Try a song and reconnect a few times. If the speaker doesn't appear, run `dns-sd -B _airplay._tcp local.` on the Mac, and check guest network isolation, VLANs, and mDNS forwarding. If it appears but won't connect, check the router's `logread` for Shairport / NQPTP errors and LAN reachability on TCP `7000` and UDP `319/320`.
4. Roll back with `/etc/init.d/airplay-usb2 stop`, then `/etc/init.d/airplay-usb start`. No changes to the old config or router reboot needed. One successful playback test doesn't establish reliable reconnects, sustained playback, or multi-room sync.

## 🛠️ Day-to-day operations

```sh
/etc/init.d/airplay-usb status   # Check status
/etc/init.d/airplay-usb restart  # Restart the audio service
/etc/init.d/airplay-usb stop     # Stop playback service
/etc/init.d/airplay-usb disable  # Disable start at boot
logread | grep -E 'run.sh|shairport|USB audio'
```

- procd keeps the receiver and USB player together: if one exits, the other is cleaned up before restart.
- The FIFO and lock live in `/var/run/airplay-usb`; logs go to the system ring buffer, not to files that grow forever.
- No network restart and no WAN port forwarding are needed.
- To keep the Classic install across a firmware upgrade, add `/opt/airplay-usb/` and `/etc/init.d/airplay-usb` to `/etc/sysupgrade.conf`. Recheck the ABI and Avahi dependencies afterwards.

<a name="limitations"></a>

## 🚧 Where the bragging stops

- **Experimental and device-specific.** Not a universal USB Audio driver or a mature audio distribution.
- The hardware-tested `0.1.0` bundle is **Classic AirPlay / AirPlay 1**. The AirPlay 2 trial doesn't promise multi-room sync.
- AirPlay 2 isn't a low-latency mode. We heard audio from a Mac, but the user reported a little over one second of delay and no end-to-end measurement was made. Both the sender-negotiated buffer and the USB output queue affect latency. Not suitable for gaming or live calls.
- libmaru is old code. Descriptor bounds checks, error handling, cleanup, and broader hardware support still need work.
- The release archive contains install and archive-on-uninstall scripts. It's not a native APK/IPK and isn't tracked by a package manager.

## 📦 Where the code lives

```text
src/player.c                      PCM input, resampling and test tone
src/libmaru/                      Adapted upstream core library
src/libmaru/device-adaptation.patch  Record of upstream differences
openwrt/                          procd services, wrapper and config templates
build.sh                          ARM64 Docker build entry point
build-airplay2.sh                 Separate AirPlay 2 build → build/airplay2/dist/
licenses/                         Upstream copyrights and licences
HANDOFF.md                        Verification notes and next steps (Chinese)
```

The patch is already applied in the source tree. **Don't apply it again.**

## 🙏 Standing on the shoulders of old projects

| Project | Role / source |
| --- | --- |
| [Shairport Sync](https://github.com/mikebrady/shairport-sync) | AirPlay receiver; Classic pinned to `046b59851315f706d8e449fb9305e9f029811a71` |
| [libmaru](https://github.com/Themaister/libmaru) | Userspace USB playback; based on `9a2ac0635f12485f15d68b90eed3f60ab9a86123` |
| [libusb](https://libusb.info/) | Userspace USB access |
| [libsoxr](https://sourceforge.net/projects/soxr/) | Sample-rate conversion |
| [Avahi](https://avahi.org/) | LAN service discovery |

The author worked with AI on troubleshooting, adaptation, and deployment. Actual playback was verified on site. The core capabilities come from these upstream projects—thank you to their authors.

### Licensing

libmaru and its modifications are **LGPL-2.1-or-later**, with the original copyright notices retained. See `licenses/` and the upstream sources for Shairport Sync's copyright and licence. **The new player, scripts and docs in this project don't have a separate open-source licence grant. Public source isn't unrestricted permission.**

The source tree doesn't ship built dependency libraries. Any binary distribution needs the applicable licences and a way to get the corresponding sources.

---

<div align="center">

**One quiet USB speaker finally got its own AirPlay name.**

🎶 Put that spare port to work. Let it play something good.

</div>

<a name="experimental-release"></a>

## 📥 Experimental release bundle

Get `openwrt-usb-airplay-0.1.0-aarch64-musl.tar.gz` and `SHA256SUMS` from [v0.1.0](https://github.com/seldoms/openwrt-usb-airplay/releases/tag/v0.1.0). Verify the installer's SHA-256 before extracting it. On a router meeting the hardware and Avahi requirements above, run `sh install.sh`. It backs up an existing installation, preserves the speaker name config, and enables the service. `sh uninstall.sh` stops and archives the installation without destroying the config. If AirPlay 2 is running, stop `airplay-usb2` first so the two versions don't fight over USB.

This **experimental AirPlay 1 installer** targets the tested hardware and includes bundled shared libraries, licences, and a component manifest. `dependency-sources.tar.gz` contains the bundled dependencies' upstream sources and Alpine recipes; the matching project source archive contains the project itself. The installer is an asset under GitHub **Releases**, not a native OpenWrt APK/IPK or a GitHub **Packages** feed. AirPlay 2 still requires a source build.
