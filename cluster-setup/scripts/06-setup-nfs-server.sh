#!/bin/bash
# 06 · NFS server. Run on the NFS VM (nfs.it24.local), with sudo:
#      sudo ./06-setup-nfs-server.sh
#
# Exports /srv/nfs/k8s read-write to the node subnet. Mode 0777 and no_root_squash keep the
# lab friction-free; in production scope the export to the workload UID/GID instead.
set -euo pipefail
cd "$(dirname "$0")"
source ../config/inventory.env

apt-get update
apt-get install -y nfs-kernel-server

mkdir -p "${NFS_EXPORT}"
chown -R nobody:nogroup "${NFS_EXPORT}"
chmod 0777 "${NFS_EXPORT}"

LINE="${NFS_EXPORT} ${NODE_SUBNET}(rw,sync,no_subtree_check,no_root_squash)"
grep -qF "${NFS_EXPORT} " /etc/exports || echo "${LINE}" >> /etc/exports
exportfs -ra
systemctl enable --now nfs-kernel-server

if command -v ufw >/dev/null && grep -q active <<<"$(ufw status)"; then
  ufw allow from "${NODE_SUBNET}" to any port 2049
  ufw allow from "${NODE_SUBNET}" to any port 111
fi

exportfs -v
echo "NFS ready. On EVERY Kubernetes node run: sudo apt-get install -y nfs-common"
