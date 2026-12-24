#!/bin/bash
# 07 · Dynamic storage. Run on the control-plane node, after the NFS server is ready
# and nfs-common is installed on every node.
#      ./07-install-nfs-provisioner.sh
#
# Installs Helm (if missing) and the nfs-subdir-external-provisioner, which creates one
# sub-directory and one PersistentVolume per PersistentVolumeClaim on the NFS export.
set -euo pipefail
cd "$(dirname "$0")"
source ../config/inventory.env

command -v helm >/dev/null || curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash

helm repo add nfs-subdir-external-provisioner https://kubernetes-sigs.github.io/nfs-subdir-external-provisioner/
helm repo update

helm upgrade --install nfs-provisioner \
  nfs-subdir-external-provisioner/nfs-subdir-external-provisioner \
  --namespace nfs-provisioner --create-namespace \
  --set nfs.server="${NFS_IP}" \
  --set nfs.path="${NFS_EXPORT}" \
  --set storageClass.create=true \
  --set storageClass.name=nfs-client \
  --set storageClass.defaultClass=true \
  --set storageClass.provisionerName=cluster.local/nfs-subdir-external-provisioner

kubectl -n nfs-provisioner rollout status deployment --timeout=180s
kubectl get pods -n nfs-provisioner
kubectl get storageclass
