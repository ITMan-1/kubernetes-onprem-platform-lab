# Cluster setup: from empty Ubuntu VMs to an accepted cluster

This folder builds the lab platform described in [docs/architecture.md](../docs/architecture.md): one control-plane node, two workers and one NFS server on `192.168.163.0/24`, bootstrapped with **kubeadm**, running **containerd**, networked by **Calico** and backed by **NFS dynamic storage**.

Every step is a numbered script. Each script says at the top **where** it runs and **what** it changes.

![Installation flow](../docs/images/installation-flow.png)

## Layout

```text
cluster-setup/
├── config/
│   ├── inventory.env          # every hostname, IP and CIDR in one place
│   ├── kubeadm-config.yaml    # declarative alternative to the kubeadm init flags
│   └── hosts.example          # /etc/hosts entries when the lab has no DNS
└── scripts/
    ├── 00-preflight.sh             # ALL nodes      read-only checks
    ├── 01-setup-container.sh       # ALL nodes      kernel modules, sysctl, containerd, runc
    ├── 02-setup-kubetools.sh       # ALL nodes      kubelet, kubeadm, kubectl (pinned), swap off
    ├── 03-init-control-plane.sh    # CONTROL PLANE  kubeadm init + kubeconfig
    ├── 04-install-cni-calico.sh    # CONTROL PLANE  Calico, IP pool = Pod CIDR
    ├── 05-print-join-command.sh    # CONTROL PLANE  prints the worker join command
    ├── 06-setup-nfs-server.sh      # NFS VM         nfs-kernel-server + export
    ├── 07-install-nfs-provisioner.sh # CONTROL PLANE Helm + nfs-client StorageClass
    └── 08-verify-cluster.sh        # CONTROL PLANE  acceptance test
```

## Sizing

| Machine | Role | vCPU | RAM | Disk | IP |
|---|---|---|---|---|---|
| `k8s-master` | control plane | 2 | 4 GB | 30 GB | 192.168.163.128 |
| `k8s-worker1.it24.local` | worker | 2 | 4 GB | 30 GB | 192.168.163.129 |
| `k8s-worker2.it24.local` | worker | 2 | 4 GB | 30 GB | 192.168.163.130 |
| `nfs.it24.local` | NFS storage | 2 | 2 GB | 20 GB | 192.168.163.131 |

kubeadm's hard minimum is 2 vCPU and 2 GB RAM per node; 4 GB leaves room for the labs. Each node needs a unique hostname, MAC address and `product_uuid`. Change the addresses in [`config/inventory.env`](config/inventory.env) to fit your network.

## Phase 0 · Prepare every node

```bash
git clone https://github.com/ITMan-1/kubernetes-onprem-platform-lab.git
cd kubernetes-onprem-platform-lab/cluster-setup/scripts
cat ../config/hosts.example | sudo tee -a /etc/hosts   # only if you have no DNS
./00-preflight.sh
```

## Phase 1 · Runtime and Kubernetes tools (all nodes)

```bash
./01-setup-container.sh
sudo ./02-setup-kubetools.sh
```

**Done when:** `systemctl is-active containerd` prints `active` and `kubeadm version` prints the pinned minor.

> `02` installs the **previous** Kubernetes minor on purpose. The cluster can then be upgraded with `kubeadm upgrade` as a Day 4 exercise.

### Versions: pin them for a class

By default the scripts install the latest containerd, runc and Calico, and the Kubernetes minor before the latest. They read those versions from `api.github.com`, which allows 60 anonymous calls per hour per public IP. One person building four VMs stays under that limit. A class behind a single address does not: the scripts then stop with a message instead of installing a broken node.

Before a class, set the four versions in [`config/inventory.env`](config/inventory.env):

```bash
CONTAINERD_VERSION="2.4.4"
RUNC_VERSION="v1.6.1"
KUBERNETES_MINOR="v1.37"
CALICO_VERSION="v3.33.1"
```

Every VM then installs the same versions and the build no longer calls the GitHub API. These are the releases current in December 2026, given as an example of the format: build the lab once with the versions you choose before you teach with them.

## Phase 2 · Control plane (control-plane node only)

```bash
./03-init-control-plane.sh
./04-install-cni-calico.sh
```

`03` runs `kubeadm init` with an explicit `--pod-network-cidr=10.244.0.0/16`. `04` sets Calico's IP pool to the same CIDR. Calico's default pool is `192.168.0.0/16`, which **overlaps the node network** `192.168.163.0/24`. Leaving the default breaks routing in ways that are hard to diagnose. See [ADR-0003](../docs/adr/0003-calico-and-non-overlapping-cidrs.md).

**Done when:** `kubectl get nodes` shows `k8s-master   Ready   control-plane`.

## Phase 3 · Join the workers

```bash
# on the control plane
./05-print-join-command.sh
# on each worker: paste the printed line, for example
sudo kubeadm join 192.168.163.128:6443 --token <token> --discovery-token-ca-cert-hash sha256:<hash>
```

**Done when:** `kubectl get nodes` shows 3 nodes `Ready`.

## Phase 4 · Storage

```bash
# on nfs.it24.local
sudo ./06-setup-nfs-server.sh
# on EVERY Kubernetes node
sudo apt-get install -y nfs-common
# on the control plane
./07-install-nfs-provisioner.sh
```

**Done when:** `kubectl get storageclass` lists `nfs-client (default)`.

## Phase 5 · Acceptance

```bash
./08-verify-cluster.sh
```

It checks nodes, system Pods, DNS, Service routing, a request between two Pods on different nodes and a dynamically provisioned PVC, then cleans up. A green run means the platform is ready for the [labs](../labs/README.md).

## Common install failures

| Symptom | Likely cause | Fix |
|---|---|---|
| `ERROR: could not read the latest release of ...` | GitHub API limit reached (60 anonymous calls per hour per public IP) | set the versions in `config/inventory.env` (see *Versions* above) and re-run |
| `kubeadm init` preflight: `swap is enabled` | swap still on | `sudo swapoff -a` and comment the swap line in `/etc/fstab` |
| `[ERROR FileContent--proc-sys-net-ipv4-ip_forward]` | sysctl not applied | `sudo sysctl --system` (01 writes the file) |
| Node `NotReady` after init | no CNI yet | run `04-install-cni-calico.sh` |
| `calico-node` CrashLoop / Pods cannot reach each other | Pod CIDR overlaps the node subnet | re-init with `10.244.0.0/16` and the matching Calico pool |
| Join fails: `token not found` | token expired (24 h) | re-run `05-print-join-command.sh` |
| `kubelet` keeps restarting, cgroup errors | cgroup driver mismatch | `SystemdCgroup = true` in `/etc/containerd/config.toml`, then `sudo systemctl restart containerd kubelet` |
| PVC `Pending` with `nfs-client` | `nfs-common` missing on a node, or port 2049 blocked | install `nfs-common`; `nc -zv 192.168.163.131 2049` |

## Reset a node

```bash
sudo kubeadm reset -f
sudo rm -rf /etc/cni/net.d $HOME/.kube
sudo iptables -F && sudo iptables -t nat -F && sudo iptables -X
```
