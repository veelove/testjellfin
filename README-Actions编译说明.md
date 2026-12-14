# GitHub Actions 自动编译 Jellyfin iHD 驱动 SPK

在 GitHub 上点一下，自动产出可直接在 DSM7 套件中心安装的 `jellyfin-ihd-*.spk`。

---

## 一、部署到 GitHub（3 步）

1. 新建一个仓库（Public 即可，Actions 免费额度够用）
2. 把本目录的 `.github/workflows/build-jellyfin-ihd-spk.yml` 按原路径传上去
   ```
   仓库根/
   └── .github/
       └── workflows/
           └── build-jellyfin-ihd-spk.yml
   ```
3. 进入仓库 → **Actions** → 左侧选 `Build Jellyfin iHD VAAPI SPK for Synology DSM7` → 右侧 **Run workflow**

---

## 二、参数怎么填（针对你的 SA6400 + Raptor Lake）

| 参数 | 填什么 | 说明 |
|---|---|---|
| libva_version | `2.20.0` | 默认即可 |
| media_driver_version | `23.1.1` | 默认即可，和你容器里那版对照 |
| gmmlib_version | `22.3.5` | 默认即可，iHD 的编译依赖 |
| jellyfin_spk_url | **留空先试**，失败了手动填 | 见下方说明 |
| syno_arch | `epyc7002` | SA6400 的架构标识 |
| syno_min_ver | `7.0-40000` | 默认即可 |

> 架构对照：SA6400=`epyc7002`，DS918+=`apollolake`，DS920+/DS923+=`geminilake`，DS1621+=`v1000`

---

## 三、关于 `jellyfin_spk_url`（大概率要手动填）

SynoCommunity 的下载接口不太稳定，workflow 里的自动抓取经常失败。留空跑失败了不要紧，手动找包再重跑：

1. 打开 https://packages.synocommunity.com/
2. 找 Jellyfin，选 x86_64 / 对应架构的 `.spk`
3. 右键复制下载直链
4. 回 Actions 重跑，把直链填进 `jellyfin_spk_url`

如果 SynoCommunity 页面打不开，去 GitHub 搜 `SynoCommunity/spksrc` 的 releases，或者直接在群晖套件中心临时加 SynoCommunity 源、装好之后从 `/var/packages/Jellyfin/` 里拷出原始 spk。

---

## 四、构建产物

Actions 跑完后，在运行详情页底部 **Artifacts** 下载：

- `jellyfin-ihd-23.1.1-epyc7002.spk` —— 自带 iHD 驱动的 Jellyfin 套件
- `ihd-driver-standalone.tar.gz` —— 纯驱动包，万一 SPK 装不上可以手动解压部署

---

## 五、安装到 DSM

1. 套件中心 → 右上角 **手动安装** → 选 `.spk`
2. 因为版本号带了 `-ihd` 后缀，会作为独立版本安装
3. 装完 SSH 进去验证：
   ```bash
   ls -l /usr/lib/x86_64-linux-gnu/dri/iHD_drv_video.so
   /var/packages/Jellyfin/target/bin/ffmpeg -hide_banner -encoders | grep hevc_vaapi
   ```
4. 再跑一次实际硬编测试：
   ```bash
   /var/packages/Jellyfin/target/bin/ffmpeg \
     -init_hw_device vaapi=va:/dev/dri/renderD128 \
     -f lavfi -i testsrc=duration=2:size=1280x720:rate=25 \
     -vf 'format=nv12,hwupload' -c:v hevc_vaapi -f null -
   ```
   能跑完不报错 = 成功。

---

## 六、必须先说清楚的风险

**1. 这条路能不能成，取决于 Redpill 内核 i915 的 DRM 接口兼容性。**
你在 Docker 里已经验证过：`/dev/dri` 节点存在、`i915` 模块加载正常，但 `va_openDriver() returned -1`。
Docker 里失败有两层原因——容器库环境不匹配 + 内核 DRM 接口差异。SPK 跑在宿主机上，**去掉了容器那层**，成功率会明显提高，但不保证 100%。如果 SPK 版也报同样错，那就是内核 i915 真不兼容，只能回到 PVE 虚拟机方案。

**2. 编译用的是 Ubuntu runner 的 `libdrm-dev` 头文件**，版本和 DSM 内核不一定完全对齐。`media-driver` 依赖的 i915 uapi 一般跨版本兼容，但如果编译出来加载失败，就说明要对齐头文件版本。

**3. 驱动版本和新核显支持有关。**
media-driver 23.1.1 支持到 13 代 Raptor Lake，如果你的核显是 14 代 Meteor Lake，要改成 `24.x` 版本重跑。

**4. 不要把 SPK 当永久方案。**
Redpill 换引导、升 DSM 大版本后，驱动可能失效，需要重新跑一次 workflow。

---

## 七、如果这次还是 `va_openDriver -1`

那就是内核层面的问题，Docker/SPK 都救不回来。此时唯一稳的方案：

- PVE 新建一台 Debian 虚拟机，核显直通给它
- 虚拟机内跑 `nyanmisaka/jellyfin` Docker
- 媒体库用 NFS/SMB 挂你 SA6400 上的目录

这条路 `vainfo` 一次就正常，杜比视界、HDR 映射全都在。

> （注：部分内容由豆包 AI 生成）