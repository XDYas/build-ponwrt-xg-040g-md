# Nokia XG-040G-MD 完整功能定制版 PonWrt 固件

仅编译 **Nokia XG-040G-MD（UBI）**，基于 Airoha AN7581 平台。构建源码直接拉取官方上游 [pbs05/ponwrt](https://github.com/pbs05/ponwrt) 的 `master` 分支与官方 feeds（无第三方源依赖）。

采用**精简种子 `.config` + `make defconfig` 完整展开**，保留上游完整内核与基础能力，内置主网关常用服务、USB 存储、UPnP、外网 WireGuard 兜底及 UBI/网络诊断工具。

## 主要特性

| 项目 | 当前配置 |
| --- | --- |
| 底包与镜像 | Initramfs（单次外层 LZMA 压缩）+ SquashFS，保留上游完整内核特性与 `procd-ujail`，屏蔽未发布 apk 索引消除 404 |
| PON 与状态 | 保留 `luci-app-pon`（含首页光功率卡片）、`airoha-pon-debug`、CPU/PON 温度、每核 CPU 及 PPE 硬件流表显示 |
| 核心业务 | `dnsmasq-full`、`smartdns`、`shunt`、`ddns-scripts-aliyun`、`miniupnpd-nftables`（UPnP）、`vlmcsd` |
| 网络与高可用 | BBRv3、FullCone NAT、OpenSSL ChaCha20 优先、原生 `airoha-irq-affinity` QDMA 拆核 + `packet_steering`、`watchcat`、`nlbwmon`、`banip` |
| 外网兜底与运维 | `wireguard-tools` + `luci-proto-wireguard`、`luci-app-wol`、`ttyd`、`openssh-sftp-server`、`nand-utils`、`ubi-utils`、`mtr`、`htop`、`nano`、`iperf3`、`tcpdump` |
| USB 与存储 | 完整保留 USB3、UAS/存储驱动及 `ext4` / `exfat` / `vfat` 文件系统支持 |
| 界面与交互 | 默认 Argon 主题（保留 Bootstrap 备用），全量简体中文，支持状态页 DHCPv4 租约主机名编辑（并同步展示到 DHCPv6 / 自生成 IPv6 列表），保留完整「插件」「诊断」菜单 |
| 系统调优 | 上游内存自适应 `ponwrt-net-tune` + `nf_conntrack_max=65536`、`tcp_timeout_established=1800`；出厂防失联默认 LAN `10.0.10.1`、时区 `Asia/Shanghai` 与国内 NTP |

## 编译与下载

1. 进入 **Actions → PonWrt Builder → Run workflow**。
2. 首次从精简版切换为完整版时，将 **Cache** 选为 **`重新编译`**；日常编译保持 **`使用缓存`**。
3. **LuCI补丁**（状态页 DHCPv4 租约主机名编辑，已适配最新 `immortalwrt/luci`）默认 **`应用`**，如未来上游重构冲突可临时切为 **`跳过`**。
4. 编译成功后在 **Releases** 下载 `.itb` 固件及 `sha256sums`、`config.buildinfo`。
