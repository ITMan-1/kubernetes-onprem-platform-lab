#!/bin/bash
# 02 · kubeadm, kubelet and kubectl. Run on EVERY node, with sudo:
#      sudo ./02-setup-kubetools.sh
#
# What it does
#   - detects the latest Kubernetes minor and installs the PREVIOUS one (for example v1.35 when
#     v1.36 is current). This leaves room to practise a real `kubeadm upgrade` later.
#   - adds the official pkgs.k8s.io apt repository for that minor
#   - installs kubelet, kubeadm and kubectl and pins them with apt-mark hold
#   - turns swap off now and in /etc/fstab
#   - points crictl at the containerd socket
#
# Supports Ubuntu 22.04 LTS and later.
# Reference: https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/install-kubeadm/

if ! [ -f /tmp/container.txt ]
then
	echo run ./setup-container.sh before running this script
	exit 4
fi

# setting MYOS variable
MYOS=$(hostnamectl | awk '/Operating/ { print $3 }')
OSVERSION=$(hostnamectl | awk '/Operating/ { print $4 }'); export OSVERSION

# detecting latest Kubernetes version
# installing jq if required
which jq || apt install -y jq
KUBEVERSION=$(curl -s https://api.github.com/repos/kubernetes/kubernetes/releases/latest | jq -r '.tag_name')
KUBEVERSION=${KUBEVERSION%.*}

# setting previous version
VERSION=${KUBEVERSION#*.}
PREVIOUSVERSION=$(( VERSION - 1 ))
PREVIOUSVERSION=v1.${PREVIOUSVERSION}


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
	
	sudo sed -i 's/\/swap/#\/swap/' /etc/fstab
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


