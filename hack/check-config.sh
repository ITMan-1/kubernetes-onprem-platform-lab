#!/bin/bash
# inventory.env is the one place for the lab's addresses. kubeadm-config.yaml (the declarative
# alternative to script 03) repeats four of them: fail when the two files disagree.
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=../cluster-setup/config/inventory.env
source cluster-setup/config/inventory.env
CONFIG=cluster-setup/config/kubeadm-config.yaml
RC=0
expect() { # <key> <expected value>
  local actual
  actual=$(awk -v key="$1:" '$1 == key { gsub(/"/, "", $2); print $2; exit }' "$CONFIG")
  if [ "$actual" = "$2" ]; then
    echo "  ok   $1 = $2"
  else
    echo "  DIFF $1 is '$actual' in $CONFIG but inventory.env says '$2'"
    RC=1
  fi
}
expect advertiseAddress "$CONTROL_PLANE_IP"
expect controlPlaneEndpoint "${CONTROL_PLANE_IP}:6443"
expect podSubnet "$POD_CIDR"
expect serviceSubnet "$SERVICE_CIDR"
exit $RC
