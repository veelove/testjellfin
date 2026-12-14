# GitHub Actions 自动编译 Jellyfin iHD 驱动 SPK

点一下 Actions，产出可直接在 DSM7 套件中心安装的 `jellyfin-ihd-<版本>.spk`。

打包骨架沿用 [Jellyfin-DSM](https://github.com/veelove/Jellyfin-DSM)：Jellyfin 官方 portable 包 + 官方 jellyfin-ffmpeg + 本仓库的 SPK 骨架，再把 Intel iHD 驱动一并塞进套件。

---

## 一、仓库结构

```
仓库根/
├── .github/workflows/build-jellyfin-ihd-spk.yml   # Actions 构建流程
├── INFO                      # 套件元信息（版本、架构、端口）
├── conf/privilege            # 以套件账号运行
├── conf/resource
├── scripts/                  # postinst / start-stop-status / 升级钩子
├── pkg/ui/                   # 套件中心界面与图标
├── icon-source.png           # 图标源图
├── make_icons.py             # 生成各尺寸图标
├── build.sh                  # 本地构建脚本（有预编译产物时可用）
└── README-Actions编译说明.md
```

`pkg/jellyfin`、`pkg/ffmpeg`、`pkg/ihd` 不进版本库，由 Actions 现场下载/编译后放入。

---

## 二、参数怎么填（针对 SA6400 + Raptor Lake）

| 参数 | 填什么 | 说明 |
|---|---|---|
| jellyfin_version | `10.11.11` | 默认即可。不要用 12.x，它要求 glibc ≥ 2.34，DSM 7 只有 2.31 |
| ffmpeg_version | `7.1.4-3` | jellyfin-ffmpeg 官方 portable 版本 |
| spk_revision | `100` | 最终套件版本 = `10.11.11-100`，必须是纯数字 |
| libva_version | `2.20.0` | 默认即可 |
| gmmlib_version | `22.3.5` | iHD 的编译依赖 |
| media_driver_version | `23.1.1` | 支持到 13 代 Raptor Lake；14 代 Meteor Lake 需换 24.x |
| syno_arch | 留空 | 留空 = 用 INFO 里的 x86 全架构列表（已含 `epyc7002`）。只想给单台机器装可填 `epyc7002` |

架构对照：SA6400=`epyc7002`，DS918+=`apollolake`，DS920+/DS923+=`geminilake`，DS1621+=`v1000`

---

## 三、这次和之前版本的差别

1. **编译放进 `debian:bullseye` 容器**（glibc 2.31）。之前跑在 ubuntu-22.04（glibc 2.35）上，编出来的 `.so` 到 DSM 上会直接 `GLIBC_2.34 not found`，白跑。构建日志里会打印驱动依赖的最高 GLIBC 版本，正常应该 ≤ 2.31。
2. **不再重打包 SynoCommunity 的 SPK**。它的下载索引已经迁站，自动化抓取不可靠；改为直接拉 Jellyfin 官方 portable 包。
3. **驱动不打进系统目录**，而是放在套件内的 `target/ihd/`，由 `scripts/start-stop-status` 通过 `LIBVA_DRIVER_NAME=iHD`、`LIBVA_DRIVERS_PATH` 加载。装/卸套件不会在地系统里留垃圾，也不用 `ldconfig`。

---

## 四、构建产物

Actions 跑完后，在运行详情页底部 **Artifacts** 下载：

- `jellyfin-ihd-10.11.11-100.spk` —— 自带 iHD 驱动的 Jellyfin 套件

---

## 五、安装到 DSM

1. 套件中心 → 右上角 **手动安装** → 选 `.spk`
2. 装完点「启动」，浏览器打开 `http://<NAS-IP>:8096/`
3. SSH 进去验证驱动是否被加载：

```bash
# 驱动文件在套件里
ls -l /var/packages/jellyfin/target/ihd/dri/
ls -l /var/packages/jellyfin/target/ihd/lib/

# 看 Jellyfin 进程实际用的环境变量
tr '\0' '\n' < /proc/$(cat /var/packages/jellyfin/var/run/jellyfin.pid)/environ | grep -E 'LIBVA|LD_LIBRARY'

# 硬编实测（用套件自带的 ffmpeg）
/var/packages/jellyfin/target/ffmpeg/ffmpeg \
  -init_hw_device vaapi=va:/dev/dri/renderD128 \
  -f lavfi -i testsrc=duration=2:size=1280x720:rate=25 \
  -vf 'format=nv12,hwupload' -c:v hevc_vaapi -f null -
```

能跑完不报错 = 成功。

---

## 六、必须先说清楚的风险

**1. 内核必须是能用的 i915。**
之前 Docker 里已经验证过 `/dev/dri` 存在、`i915` 加载正常，但 `va_openDriver() returned -1`。SPK 版去掉了容器那层库不匹配的问题，成功率明显更高，但如果这套 Redpill 内核的 i915 DRM 接口和 iHD 驱动不兼容，仍然会失败。判断方法：装完按上面第三条跑，报 `va_openDriver -1` 就是内核层面，换任何用户态驱动都救不回来。

**2. 驱动版本和核显代次绑定。**
`23.1.1` 覆盖到 13 代 Raptor Lake。14 代 Meteor Lake 要改 `media_driver_version=24.x`，更高代次建议直接上最新的 25.x。

**3. 不要把 SPK 当永久方案。**
换引导、升 DSM 大版本后驱动可能失效，重跑一次 workflow 即可。

**4. 硬件转码还需要权限。**
Jellyfin 以套件账号运行，需要能读 `/dev/dri/renderD128`。装完如果 `ffmpeg` 报权限错误，SSH 里确认该账号在 `videodriver`/`render` 组，或者临时 `chmod` 设备节点验证。

---

## 七、如果这次还是 `va_openDriver -1`

那就是内核层面的问题，用户态怎么换都没用。此时唯一稳的方案：

- PVE 新建一台 Debian 虚拟机，核显直通给它
- 虚拟机内跑 `nyanmisaka/jellyfin` Docker
- 媒体库用 NFS/SMB 挂你 SA6400 上的目录

这条路 `vainfo` 一次就正常，杜比视界、HDR 映射全都在。

> （注：部分内容由豆包 AI 生成）
