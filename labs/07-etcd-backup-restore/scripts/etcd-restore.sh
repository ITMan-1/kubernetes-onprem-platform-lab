#!/bin/bash
# Restore etcd from a snapshot on a single-member kubeadm control plane. DESTRUCTIVE.
#   sudo ./etcd-restore.sh /opt/etcd-backup/snapshot-YYYYMMDD-HHMMSS.db
set -euo pipefail
SNAP=${1:?usage: etcd-restore.sh <snapshot.db>}
read -r -p "This replaces /var/lib/etcd with ${SNAP}. Type RESTORE to continue: " OK
[ "${OK}" = "RESTORE" ] || exit 1
systemctl stop kubelet
[ -d /var/lib/etcd ] && mv /var/lib/etcd "/var/lib/etcd-before-restore-$(date +%s)"
etcdutl snapshot restore "${SNAP}" --data-dir=/var/lib/etcd 2>/dev/null \
  || ETCDCTL_API=3 etcdctl snapshot restore "${SNAP}" --data-dir=/var/lib/etcd
systemctl start kubelet
echo "kubelet restarted; the etcd static Pod comes back on the restored data. Check: kubectl get nodes"
