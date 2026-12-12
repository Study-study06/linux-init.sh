# Linux 基础环境自动化配置脚本


一套用于 **Linux 测试环境** 快速交付的 Shell 脚本。新系统装好后，一条命令完成主机名、静态 IP、主机映射、防火墙、SELinux、软件源等基础配置，省去每次重复的手工操作。

目前提供两个版本：

| 脚本 | 适用系统 | 网络配置方式 | 包管理 |
| --- | --- | --- | --- |
| `centos-init.sh` | CentOS 7.9 | 修改 `ifcfg-*` 配置文件 + `systemctl restart network` | `yum` |
| `rocky-init.sh` | Rocky Linux 9 | `nmcli` 修改 NetworkManager 连接 | `dnf` |

> CentOS 7 已停止维护，新环境建议直接使用 Rocky Linux 版本。

## 目录

- [功能特性](#功能特性)
- [仓库结构](#仓库结构)
- [快速开始](#快速开始)
- [配置项说明](#配置项说明)
- [执行流程](#执行流程)
- [设计说明](#设计说明)
- [结果验证](#结果验证)
- [注意事项](#注意事项)
- [常见问题](#常见问题)
- [更新日志](#更新日志)

## 功能特性

- **一键初始化**：从纯净系统到可用的测试环境，全程无需手工编辑配置文件。
- **双系统支持**：CentOS 7.9 与 Rocky Linux 9 分别提供适配脚本，按各自的网络栈实现。
- **幂等可重跑**：重复执行不会堆积重复配置，`/etc/hosts` 与网卡参数会先清理旧值再写入。
- **快速失败**：脚本开头启用 `set -e`，任一命令出错立即退出，避免"看似成功实则半配置"。
- **分阶段执行**：网络环境、软件源分阶段执行，阶段之间有提示与暂停，便于逐步确认。
- **自动校验**：配置完成后打印网卡地址、`ping` 主机名、查看 `resolv.conf`，并刷新软件源缓存。
- **源可切换**：软件源地址集中在变量区，默认阿里云镜像，可按需替换。
- **原源备份**：替换 YUM 源前将原有 `.repo` 文件备份到 `/media/yum.repo.backup`，可随时回滚。

## 仓库结构

```text
.
├── centos-init.sh    # CentOS 7.9 基础环境初始化
├── rocky-init.sh     # Rocky Linux 9 基础环境初始化（nmcli）
└── README.md
```

## 快速开始

### 1. 使用前准备

- 系统为 **CentOS 7.9** 或 **Rocky Linux 9**（其他版本请先核对命令差异）
- 具备 **root 权限**（脚本需要修改系统级配置）
- 已确认目标 IP、网关、网卡名，且 IP 未被占用
- 建议先在虚拟机中打快照，或对 `/etc` 做备份

### 2. 修改脚本变量

打开对应脚本，按实际环境修改开头变量区。

**CentOS 7.9**

```bash
HOST_NAME="Renzo03"                                       # 主机名
USER_IP="192.168.11.128"                                  # 静态 IP
IP_GW="192.168.11.2"                                      # 网关
HOST_ENS="ens33"                                          # 网卡名
HOST_YUM="https://mirrors.aliyun.com/repo/Centos-7.repo"  # YUM 源
```

**Rocky Linux 9**

```bash
HOST_NAME="Renzo04"        # 主机名
HOST_IPNAME="ens160"       # 网卡名 / NetworkManager 连接名
HOST_IP="192.168.11.130"   # 静态 IP
HOST_GATE="192.168.11.2"   # 网关
```

> DNS 在 Rocky 脚本中固定为 `8.8.8.8` 与 `114.114.114.114`，如需修改请调整 `nmcli ... ipv4.dns` 那一行。

### 3. 执行脚本

```bash
# CentOS 7.9
sudo bash centos-init.sh

# Rocky Linux 9
sudo bash rocky-init.sh
```

脚本中途会暂停并提示 `Press Enter to continue...`，此时可在另一个终端或本机确认上一步结果，回车后继续。

> 修改静态 IP 后当前 SSH 连接会断开，请使用新 IP 重新连接。

## 配置项说明

### CentOS 7.9

| 变量 | 默认值 | 说明 |
| --- | --- | --- |
| `HOST_NAME` | `Renzo03` | 主机名，同时写入 `/etc/hosts` |
| `USER_IP` | `192.168.11.128` | 静态 IP 地址（掩码固定 `/24`） |
| `IP_GW` | `192.168.11.2` | 默认网关 |
| `HOST_ENS` | `ens33` | 网卡名，对应 `ifcfg-<网卡名>` |
| `HOST_YUM` | 阿里云 CentOS 7 源 | 软件源地址，注释中还预留了 CentOS 8 Vault 源 |
| `HOSTS_IP` | `$USER_IP $HOST_NAME` | 主机映射内容，一般无需改动 |

### Rocky Linux 9

| 变量 | 默认值 | 说明 |
| --- | --- | --- |
| `HOST_NAME` | `Renzo04` | 主机名 |
| `HOST_IPNAME` | `ens160` | 网卡名，需与 `nmcli connection show` 中的连接名一致 |
| `HOST_IP` | `192.168.11.130` | 静态 IP 地址（掩码固定 `/24`） |
| `HOST_GATE` | `192.168.11.2` | 默认网关 |
| `HOSTS_IP` | `$HOST_IP $HOST_NAME` | 主机映射内容，一般无需改动 |

## 执行流程

### CentOS 7.9

**阶段一：网络环境**

1. `hostnamectl set-hostname` 设置主机名
2. 删除 `ifcfg-<网卡>` 中旧的 `IPADDR`/`NETMASK`/`GATEWAY`/`DNS1`/`DNS2` 行，保留 `UUID`、`HWADDR` 等原有内容
3. 追加新的 IP、掩码、网关、DNS，并将 `BOOTPROTO` 置为 `static`
4. `systemctl restart network` 使配置生效，等待 5 秒
5. 清理 `/etc/hosts` 中的旧记录，写入 `IP 主机名` 映射
6. 停止并禁用 `firewalld`
7. 将 `/etc/selinux/config` 中 `SELINUX` 改为 `disabled`，执行 `setenforce 0` 临时生效
8. 通过 `ip a` 与 `ping -c 3 <主机名>` 校验，暂停等待确认

**阶段二：软件源**

1. 创建备份目录 `/media/yum.repo.backup`
2. 备份原有 `.repo` 文件并替换为阿里云 CentOS 7 源
3. `yum clean all && yum makecache` 刷新缓存

### Rocky Linux 9

1. `hostnamectl set-hostname` 设置主机名
2. 停止并禁用 `firewalld`，将 `/etc/selinux/config` 中 `SELINUX` 改为 `disabled`
3. 使用 `nmcli` 修改连接：`ipv4.addresses`、`ipv4.gateway`、`ipv4.dns`、`ipv4.method manual`
4. `nmcli connection down/up` 重新激活连接使配置生效
5. 清理 `/etc/hosts` 中的旧记录，写入 `IP 主机名` 映射
6. 通过 `ip a`、`ping -c 3 <主机名>`、`cat /etc/resolv.conf` 校验，执行 `setenforce 0`，暂停等待确认
7. 注释 `mirrorlist`、启用阿里云 `baseurl`（`rocky*.repo`）
8. `dnf clean all && dnf makecache` 刷新缓存

## 设计说明

- **为什么两个系统用不同方式**：CentOS 7 传统上通过 `ifcfg-*` 文件配网，而 Rocky Linux 9 使用 NetworkManager，`nmcli` 是更规范、无需重启网络服务的做法。
- **幂等处理**：写网卡参数前先 `sed` 删除同名配置行，写 `/etc/hosts` 前先删除旧记录，因此脚本可反复执行。注意当前规则是删除 `/etc/hosts` 中以 `192` 开头的行，若该文件中有其他 `192.168.x` 网段的合法记录，请收紧匹配规则。
- **保留网卡标识**：CentOS 版本不覆盖整个 `ifcfg` 文件，而是删除网络参数后追加，`UUID`、`HWADDR` 等字段不会丢失。
- **快速失败**：`set -e` 保证前置步骤失败时不会继续执行后续操作，避免配置错位。
- **可回滚**：源替换属于破坏性操作，因此先备份到 `/media/yum.repo.backup`，需要时移回即可。
- **阶段化交互**：网络与软件源拆成两个阶段，中间暂停，方便在改完 IP 后确认连通性再继续。

## 结果验证

配置完成后可执行以下命令确认：

```bash
hostnamectl                 # 主机名
ip a                        # 静态 IP 是否生效
ping -c 3 <主机名>          # 主机名解析
cat /etc/resolv.conf        # DNS
getenforce                  # SELinux 当前状态
systemctl status firewalld  # 防火墙状态
yum repolist                # 或 dnf repolist，确认源可用
```

预期结果：主机名与 IP 正确、`ping` 主机名可通、`firewalld` 为 inactive、SELinux 重启后为 `Disabled`、软件源列表正常。

## 注意事项

> **仅供实验与测试环境使用。** 脚本会关闭防火墙与 SELinux，请勿直接用于生产环境；生产环境请按安全基线自行调整。

- 执行前确认 IP 未被占用，避免地址冲突。
- 脚本需要 root 权限，普通用户请使用 `sudo`。
- SELinux 的 `disabled` 需要 **重启系统** 后完全生效，`setenforce 0` 只影响当前运行状态。
- 修改 IP 会导致现有 SSH 连接中断，建议在控制台或带外管理环境执行。
- 非默认网卡名（如 `eth0`、绑定网卡）请先确认实际名称再修改变量。
- `rocky-init.sh` 中 `firewalld` 未安装时，`systemctl stop firewalld` 会因 `set -e` 直接退出，可按需安装或调整该行。

## 常见问题

**Q：如何查看真实网卡名？**
CentOS 执行 `ip a`；Rocky 执行 `nmcli connection show`，取 `NAME` 列。

**Q：执行后 SSH 断开，脚本是不是失败了？**
不是。IP 变更后原连接必然断开，用新 IP 重连即可；若需继续执行，请在控制台操作。

**Q：CentOS 提示 `Job for network.service failed`？**
通常是 `ifcfg` 中网卡名与实际设备不一致，或 `NetworkManager` 与 `network` 服务并存冲突，可先 `ip a` 核对网卡名并检查 `/etc/sysconfig/network-scripts/`。

**Q：想改用 CentOS 8？**
`centos-init.sh` 变量区已注释预留 `Centos-vault-8.5.2111.repo`，替换 `HOST_YUM` 即可（同时确认包管理命令为 `dnf`）。

**Q：`ping 主机名` 不通？**
检查 `/etc/hosts` 是否已写入映射，以及 `HOSTNAME` 是否与 `hostnamectl` 一致。

**Q：需要恢复原来的软件源？**
将 `/media/yum.repo.backup` 下的文件移回 `/etc/yum.repos.d/` 后重新生成缓存。

## 更新日志

| 版本 | 日期 | 说明 |
| --- | --- | --- |
| v2.0 | 2026-09-28 | 新增 `rocky-init.sh`，完成 Rocky Linux 9 适配（`nmcli` + `dnf` + 阿里云镜像）；两个脚本统一开启 `set -e`；网卡与 `/etc/hosts` 写入改为幂等处理；增加阶段提示、`ping` 与 DNS 校验；源替换前自动备份 |
| v1.0 | — | `centos-init.sh` 初版：主机名、静态 IP、hosts 映射、防火墙、SELinux、YUM 源 |

## License

[MIT](https://choosealicense.com/licenses/mit/)

## Author

Renzo

```bash

bash centos-init.sh
