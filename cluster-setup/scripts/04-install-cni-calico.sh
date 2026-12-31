#!/bin/bash
# 04 · Pod network (Calico). Run on the control-plane node, after 03.
#      ./04-install-cni-calico.sh            # CALICO_VERSION from inventory.env, or the latest release
#      CALICO_VERSION=v3.33.1 ./04-install-cni-calico.sh   # pin a release for this run
#
# Calico gives Pod-to-Pod routing across nodes AND enforces NetworkPolicy
# (Flannel does not enforce policies, which matters for lab 04).
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../config/inventory.env
source ../config/inventory.env
# shellcheck source=lib.sh
source ./lib.sh

[ -n "$CALICO_VERSION" ] || CALICO_VERSION=$(latest_release projectcalico/calico)
echo "Installing Calico ${CALICO_VERSION} with IP pool ${POD_CIDR}"

curl -fsSL -o /tmp/calico.yaml \
  "https://raw.githubusercontent.com/projectcalico/calico/${CALICO_VERSION}/manifests/calico.yaml"

# Align Calico's IP pool with the kubeadm Pod CIDR
sed -i \
  -e 's|# - name: CALICO_IPV4POOL_CIDR|- name: CALICO_IPV4POOL_CIDR|' \
  -e "s|#   value: \"192.168.0.0/16\"|  value: \"${POD_CIDR}\"|" /tmp/calico.yaml

kubectl apply -f /tmp/calico.yaml
kubectl -n kube-system rollout status daemonset/calico-node --timeout=300s
kubectl get nodes -o wide
echo "Next: ./05-print-join-command.sh"
