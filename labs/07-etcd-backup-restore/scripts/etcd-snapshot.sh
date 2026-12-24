#!/bin/bash
# Take and verify an etcd snapshot on a kubeadm control-plane node.
#   sudo ./etcd-snapshot.sh [backup-dir]
set -euo pipefail
DIR=${1:-/opt/etcd-backup}
SNAP="${DIR}/snapshot-$(date +%Y%m%d-%H%M%S).db"
mkdir -p "${DIR}"
export ETCDCTL_API=3
etcdctl snapshot save "${SNAP}" \
  --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key
etcdutl snapshot status "${SNAP}" --write-out=table 2>/dev/null || etcdctl snapshot status "${SNAP}" --write-out=table
echo "Saved ${SNAP}. Copy it OFF this node (scp, object storage)."
