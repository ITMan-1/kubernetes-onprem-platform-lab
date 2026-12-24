#!/bin/bash
# 03 · Initialise the control plane. Run ONCE, on the control-plane node only:
#      ./03-init-control-plane.sh
#
# Uses the addresses in ../config/inventory.env. The Pod CIDR is set explicitly so that it does
# not overlap the node network (Calico's default 192.168.0.0/16 overlaps 192.168.163.0/24).
# Declarative alternative: sudo kubeadm init --config ../config/kubeadm-config.yaml
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../config/inventory.env
source ../config/inventory.env

sudo kubeadm init \
  --apiserver-advertise-address="${CONTROL_PLANE_IP}" \
  --control-plane-endpoint="${CONTROL_PLANE_IP}:6443" \
  --pod-network-cidr="${POD_CIDR}" \
  --service-cidr="${SERVICE_CIDR}" | tee "$HOME/kubeadm-init.log"

# kubectl access for the current user
mkdir -p "$HOME/.kube"
sudo cp -i /etc/kubernetes/admin.conf "$HOME/.kube/config"
sudo chown "$(id -u):$(id -g)" "$HOME/.kube/config"

echo
echo "Control plane is up. The node stays NotReady until the CNI is installed:"
kubectl get nodes -o wide
echo "Next: ./04-install-cni-calico.sh   (init output saved to ~/kubeadm-init.log)"
