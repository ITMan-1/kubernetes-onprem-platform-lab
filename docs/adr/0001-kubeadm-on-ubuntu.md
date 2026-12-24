# ADR-0001 · Bootstrap with kubeadm on Ubuntu VMs

**Status:** accepted

## Context
The bootcamp teaches cluster administration, not a vendor installer. Learners must see every moving part: certificates, static Pods, kubelet, join tokens, upgrades. The lab runs on VMs (VMware/VirtualBox/KVM or bare metal) without a cloud provider.

## Decision
Use upstream **kubeadm** on **Ubuntu Server LTS**, from the official `pkgs.k8s.io` repository, with packages pinned by `apt-mark hold`.

## Consequences
- Matches the CKA exam environment and the upstream documentation.
- The control plane runs as static Pods in `/etc/kubernetes/manifests`: learners can inspect and break it.
- No managed control plane: etcd backup (lab 07) and upgrades are our responsibility, which is the point.
- Alternatives rejected: k3s/kind (hide components), managed Kubernetes (no control-plane access).
