#!/bin/bash
#-----------Rocky Linux基础环境自动化配置------------
    #开始编写的时间：2026/9/15 22：00
    #编写完成时间：2026/9/28 20：52
    #编写者：Renzo
    #编写环境：RockyLinux9.8

set -e

HOST_NAME="Renzo4"   #定义需要的主机名
HOST_IPNAME="ens160"    #输入个人的主机网卡
HOST_IP="192.168.11.130"    #定义需要的IP
HOST_GATE="192.168.11.2"    #定义需要的网关
HOSTS_IP="$HOST_IP $HOST_NAME"    #主机映射需要调用的变量

hostnamectl set-hostname $HOST_NAME
systemctl stop firewalld
systemctl disable firewalld
sed -i 's/SELINUX=.*/SELINUX=disabled/g' /etc/selinux/config
nmcli connection modify $HOST_IPNAME ipv4.addresses $HOST_IP/24
nmcli connection modify $HOST_IPNAME ipv4.gateway $HOST_GATE
nmcli connection modify $HOST_IPNAME ipv4.dns "8.8.8.8 114.114.114.114"
nmcli connection modify $HOST_IPNAME ipv4.method manual
nmcli connection down $HOST_IPNAME
nmcli connection up $HOST_IPNAME
sed -i '/^192/d' /etc/hosts
cat >> /etc/hosts << EOF
$HOSTS_IP
EOF
ip a | grep inet
ping -c 3 $HOST_NAME
cat /etc/resolv.conf
setenforce 0
read -p "again..."

sed -e 's|^mirrorlist=|#mirrorlist=|g' -e  's|^#baseurl=http://dl.rockylinux.org/$contentdir|baseurl=https://mirrors.huaweicloud.com/rockylinux/|g' -i.bak /etc/yum.repos.d/rocky-extras.repo /etc/yum.repos.d/rocky.repo
dnf clean all && dnf makecache
