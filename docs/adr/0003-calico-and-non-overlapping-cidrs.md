# ADR-0003 · Calico CNI with non-overlapping CIDRs

**Status:** accepted

## Context
The lab needs Pod-to-Pod routing across nodes **and** NetworkPolicy enforcement (lab 04). Flannel routes but does not enforce policies. The node network is `192.168.163.0/24`; Calico's default IP pool `192.168.0.0/16` contains it.

## Decision
- CNI: **Calico**.
- Pod CIDR: **10.244.0.0/16** (`kubeadm init --pod-network-cidr`), with Calico's `CALICO_IPV4POOL_CIDR` set to the same value.
- Service CIDR: **10.96.0.0/12** (kubeadm default).

## Consequences
- Three address spaces that never overlap: nodes `192.168.163.0/24`, Pods `10.244.0.0/16`, Services `10.96.0.0/12`.
- NetworkPolicies are enforced, so the zero-trust exercise behaves like production.
- The CIDRs are recorded in `cluster-setup/config/inventory.env`; changing them later means rebuilding the cluster, so they are decided up front.
