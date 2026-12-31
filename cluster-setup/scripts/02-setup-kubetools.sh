#!/bin/bash
# 02 · kubeadm, kubelet and kubectl. Run on EVERY node, with sudo:
#      sudo ./02-setup-kubetools.sh
#
# What it does
#   - detects the latest Kubernetes minor and installs the PREVIOUS one (for example v1.37 when
#     v1.38 is current). This leaves room to practise a real `kubeadm upgrade` later.
#     Set KUBERNETES_MINOR in ../config/inventory.env to choose the minor yourself.
#   - adds the official pkgs.k8s.io apt repository for that minor
#   - installs kubelet, kubeadm and kubectl and pins them with apt-mark hold
#   - turns swap off now and in /etc/fstab
#   - points crictl at the containerd socket
#
# Supports Ubuntu 22.04 LTS and later.
# Reference: https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/install-kubeadm/

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=../config/inventory.env
source "$SCRIPT_DIR/../config/inventory.env"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

# /tmp is emptied at reboot, so the marker alone is not enough: also accept a
# node where containerd is installed.
if ! [ -f /tmp/container.txt ] && ! command -v containerd >/dev/null
then
	echo run ./01-setup-container.sh before running this script
	exit 4
fi

# setting MYOS variable
MYOS=$(hostnamectl | awk '/Operating/ { print $3 }')
OSVERSION=$(hostnamectl | awk '/Operating/ { print $4 }'); export OSVERSION

# detecting latest Kubernetes version
# installing jq if required
which jq || apt install -y jq
if [ -n "$KUBERNETES_MINOR" ]
then
	PREVIOUSVERSION=$KUBERNETES_MINOR
else
	KUBEVERSION=$(latest_release kubernetes/kubernetes) || exit 1
	KUBEVERSION=${KUBEVERSION%.*}

	# setting previous version
	VERSION=${KUBEVERSION#*.}
	PREVIOUSVERSION=$(( VERSION - 1 ))
	PREVIOUSVERSION=v1.${PREVIOUSVERSION}
fi
if ! [[ $PREVIOUSVERSION =~ ^v1\.[0-9]+$ ]]
then
	echo "ERROR: '$PREVIOUSVERSION' is not a Kubernetes minor such as v1.37. Check KUBERNETES_MINOR in inventory.env." >&2
	exit 1
fi
echo "Installing Kubernetes ${PREVIOUSVERSION}"


if [ $MYOS = "Ubuntu" ]
then
	echo RUNNING UBUNTU CONFIG
	cat <<EOF | sudo tee /etc/modules-load.d/k8s.conf
	br_netfilter
EOF
	
	sudo apt-get update && sudo apt-get install -y apt-transport-https curl gpg
	sudo mkdir -p -m 755 /etc/apt/keyrings
	curl -fsSL https://pkgs.k8s.io/core:/stable:/${PREVIOUSVERSION}/deb/Release.key | sudo gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
	echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/${PREVIOUSVERSION}/deb/ /" | sudo tee /etc/apt/sources.list.d/kubernetes.list
sleep 2

	sudo apt-get update
	sudo apt-get install -y kubelet kubeadm kubectl
	sudo apt-mark hold kubelet kubeadm kubectl
	sudo swapoff -a
	
	# comment every active swap entry (swap file, partition or LVM), once
	sudo sed -ri '/^[[:space:]]*[^#[:space:]].*[[:space:]]swap[[:space:]]/ s/^/#/' /etc/fstab
fi

# Set iptables bridging
#sudo cat <<EOF >  /etc/sysctl.d/k8s.conf
#net.bridge.bridge-nf-call-ip6tables = 1
#net.bridge.bridge-nf-call-iptables = 1
#EOF
#sudo sysctl --system

sudo crictl config --set \
    runtime-endpoint=unix:///run/containerd/containerd.sock
echo "Kubernetes tools ${PREVIOUSVERSION} installed."
echo "Next: on the control plane run ./03-init-control-plane.sh, then ./04-install-cni-calico.sh."
echo "On the workers run the join command printed by ./05-print-join-command.sh."


