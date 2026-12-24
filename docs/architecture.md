# Lab platform architecture

A small but complete on-prem Kubernetes platform: everything an administrator touches in production, at a size that fits on a laptop or a classroom hypervisor.

![Lab architecture](images/lab-architecture.png)

## 1 · Goals and constraints

| Goal | How the design meets it |
|---|---|
| Teach real administration, not a black box | upstream kubeadm, static-Pod control plane, nothing hidden ([ADR-0001](adr/0001-kubeadm-on-ubuntu.md)) |
| Behave like production networking | Calico with NetworkPolicy enforcement, non-overlapping CIDRs ([ADR-0003](adr/0003-calico-and-non-overlapping-cidrs.md)) |
| Persistent, shared storage without a cloud | NFS server + dynamic provisioner ([ADR-0004](adr/0004-nfs-dynamic-storage.md)) |
| Practise upgrades | previous minor installed on purpose ([ADR-0005](adr/0005-previous-minor-version.md)) |
| Rebuild in under an hour | numbered, idempotent-where-possible scripts and an acceptance test |
| Fit on modest hardware | 4 VMs, 8 vCPU and 14 GB RAM in total |

## 2 · Topology

| Host | Role | IP | Runs |
|---|---|---|---|
| `k8s-master` | control plane | 192.168.163.128 | kube-apiserver, etcd, kube-scheduler, kube-controller-manager (static Pods), kubelet, containerd, kube-proxy, calico-node, CoreDNS |
| `k8s-worker1.it24.local` | worker | 192.168.163.129 | kubelet, containerd, kube-proxy, calico-node, workloads |
| `k8s-worker2.it24.local` | worker | 192.168.163.130 | kubelet, containerd, kube-proxy, calico-node, workloads |
| `nfs.it24.local` | storage | 192.168.163.131 | nfs-kernel-server, export `/srv/nfs/k8s` |
| admin workstation | operator | DHCP | kubectl, browser for NodePort/Ingress tests |

## 3 · Address plan

| Space | CIDR / range | Owner |
|---|---|---|
| Node network | `192.168.163.0/24`, gateway `.1` | hypervisor / LAN |
| Pod network | `10.244.0.0/16` (one block per node) | Calico IPAM |
| Service network | `10.96.0.0/12` (`kubernetes` = `10.96.0.1`, DNS = `10.96.0.10`) | kube-apiserver |
| NodePort range | `30000–32767` (Ingress on `30080`) | kube-proxy |
| Optional LB pool | `192.168.163.200–220` | MetalLB (lab 04 discussion) |
| Cluster DNS domain | `cluster.local` | CoreDNS |

## 4 · Ports between machines

| From → to | Port | Purpose |
|---|---|---|
| workstation, workers → control plane | 6443/tcp | Kubernetes API |
| control plane → all nodes | 10250/tcp | kubelet API (logs, exec, metrics) |
| control plane (local) | 2379–2380/tcp | etcd client and peer |
| nodes ↔ nodes | 179/tcp, IP-in-IP or VXLAN | Calico BGP and encapsulation |
| workstation → any node | 30000–32767/tcp | NodePort and Ingress |
| nodes → NFS | 2049/tcp, 111/tcp+udp | NFSv4 and rpcbind |

## 5 · Component responsibilities

| Layer | Component | Responsibility |
|---|---|---|
| Runtime | containerd + runc | pull images, run containers, systemd cgroups |
| Node agent | kubelet | run Pods described by the API and by `/etc/kubernetes/manifests` |
| Control plane | kube-apiserver | the only door to cluster state, authn/authz/admission |
| | etcd | the state itself: backed up in lab 07 |
| | kube-scheduler | place Pods (labs 08: affinity, taints) |
| | kube-controller-manager | reconcile desired vs observed state (lab 02) |
| Network | Calico | Pod IPs, routes between nodes, NetworkPolicy |
| | kube-proxy | Service virtual IPs and NodePorts |
| | CoreDNS | `<svc>.<ns>.svc.cluster.local` |
| Storage | NFS + nfs-subdir provisioner | static PVs and the default `nfs-client` StorageClass |
| Add-ons (labs) | ingress-nginx, metrics-server | L7 routing, HPA metrics |

## 6 · Build sequence

![Installation flow](images/installation-flow.png)

The order matters: runtime before kubelet, control plane before CNI, CNI before workers report `Ready`, NFS client before the provisioner. Details in [cluster-setup/README.md](../cluster-setup/README.md).

## 7 · From lab to production

The lab keeps the production **shape** and simplifies the **resilience**. Each simplification is deliberate:

| Lab choice | Production equivalent |
|---|---|
| 1 control-plane node, single etcd | 3 control-plane nodes behind a load balancer (`controlPlaneEndpoint` already set), 3- or 5-member etcd |
| NFS, `0777`, `no_root_squash` | CSI driver on resilient storage, per-workload UID/GID, quotas |
| NodePort Ingress | MetalLB or hardware LB in front of ingress controllers, TLS everywhere |
| Manual snapshots | scheduled, encrypted, off-site etcd backups with tested restores |
| Static admin kubeconfig | OIDC SSO for humans, RBAC per team (lab 06), short-lived credentials |
| Scripts | the same steps in Ansible or a GitOps pipeline, reviewed like code |

## 8 · Decision records

| ADR | Decision |
|---|---|
| [0001](adr/0001-kubeadm-on-ubuntu.md) | kubeadm on Ubuntu VMs |
| [0002](adr/0002-containerd-systemd-cgroups.md) | containerd with the systemd cgroup driver |
| [0003](adr/0003-calico-and-non-overlapping-cidrs.md) | Calico and non-overlapping CIDRs |
| [0004](adr/0004-nfs-dynamic-storage.md) | NFS with dynamic provisioning |
| [0005](adr/0005-previous-minor-version.md) | previous Kubernetes minor, to practise upgrades |
