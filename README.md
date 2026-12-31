<p align="center">
  <img src="docs/images/banner.png" alt="Kubernetes On-Prem Platform Lab: kubeadm, containerd, Calico and NFS on Ubuntu" width="100%">
</p>

<p align="center">
  <a href="https://github.com/ITMan-1/kubernetes-onprem-platform-lab/actions/workflows/validate.yml"><img src="https://github.com/ITMan-1/kubernetes-onprem-platform-lab/actions/workflows/validate.yml/badge.svg" alt="validate"></a>
  <img src="https://img.shields.io/badge/Kubernetes-kubeadm-326CE5?logo=kubernetes&logoColor=white" alt="Kubernetes">
  <img src="https://img.shields.io/badge/runtime-containerd-575757?logo=containerd&logoColor=white" alt="containerd">
  <img src="https://img.shields.io/badge/CNI-Calico-FB8C00" alt="Calico">
  <img src="https://img.shields.io/badge/OS-Ubuntu%20LTS-E95420?logo=ubuntu&logoColor=white" alt="Ubuntu">
  <img src="https://img.shields.io/badge/storage-NFS%20%2B%20Helm-0F1689?logo=helm&logoColor=white" alt="NFS">
  <img src="https://img.shields.io/badge/license-MIT-151515" alt="MIT">
</p>

<h3 align="center">Design, build and operate a production-shaped Kubernetes platform on your own VMs,<br>then use it to run a complete 5-day administration bootcamp.</h3>

---

## Why this repository

Most Kubernetes tutorials start from a cluster someone else built. This one starts from **four empty Ubuntu VMs** and ends with a platform an architect would recognise: an explicit address plan, a hardened runtime, a policy-enforcing network, dynamic storage, an acceptance test and written design decisions. Then it uses that platform for **8 hands-on labs** covering the full CKA scope.

| You get | Where |
|---|---|
| Reference architecture, address plan, ports, production gap analysis | [docs/architecture.md](docs/architecture.md) |
| 5 architecture decision records | [docs/adr/](docs/adr/) |
| Installation runbook + 9 numbered scripts + acceptance test | [cluster-setup/](cluster-setup/README.md) |
| 8 labs with validated manifests | [labs/](labs/README.md) |
| Troubleshooting playbook and break-fix scenarios | [docs/troubleshooting.md](docs/troubleshooting.md) |
| Printable PDFs | [Reference Architecture & Installation Guide](docs/pdf/Kubernetes_OnPrem_Platform_Reference_Architecture.pdf) · [Bootcamp Lab Book](docs/pdf/Kubernetes_Bootcamp_Lab_Book.pdf) |

## Architecture

<p align="center"><img src="docs/images/lab-architecture.png" alt="Lab architecture: 1 control plane, 2 workers and an NFS server on 192.168.163.0/24" width="100%"></p>

| Host | Role | IP |
|---|---|---|
| `k8s-master` | control plane: apiserver, etcd, scheduler, controller-manager | 192.168.163.128 |
| `k8s-worker1.it24.local` | worker | 192.168.163.129 |
| `k8s-worker2.it24.local` | worker | 192.168.163.130 |
| `nfs.it24.local` | NFS storage, `/srv/nfs/k8s` | 192.168.163.131 |

**Address plan:** nodes `192.168.163.0/24` · Pods `10.244.0.0/16` (Calico) · Services `10.96.0.0/12` · NodePorts `30000-32767`. The three ranges never overlap: see [ADR-0003](docs/adr/0003-calico-and-non-overlapping-cidrs.md).

## Quick start

<p align="center"><img src="docs/images/installation-flow.png" alt="Installation flow in 5 phases" width="100%"></p>

```bash
# every node
git clone https://github.com/ITMan-1/kubernetes-onprem-platform-lab.git
cd kubernetes-onprem-platform-lab/cluster-setup/scripts
./00-preflight.sh && ./01-setup-container.sh && sudo ./02-setup-kubetools.sh

# control plane
./03-init-control-plane.sh && ./04-install-cni-calico.sh && ./05-print-join-command.sh

# each worker: run the printed "sudo kubeadm join ..." line

# storage: NFS VM, then every node, then the control plane
sudo ./06-setup-nfs-server.sh
sudo apt-get install -y nfs-common
./07-install-nfs-provisioner.sh

# acceptance
./08-verify-cluster.sh
```

Every address lives in [`cluster-setup/config/inventory.env`](cluster-setup/config/inventory.env). Full runbook, sizing and failure table: [cluster-setup/README.md](cluster-setup/README.md).

## The bootcamp

<p align="center"><img src="docs/images/bootcamp-path.png" alt="5-day bootcamp path" width="100%"></p>

| Day | Focus | Labs |
|---|---|---|
| **1** | Architecture and cluster build | [00 Build the cluster](cluster-setup/README.md) · [01 Pod networking](labs/01-pod-networking/README.md) |
| **2** | Workloads | [02 ReplicaSets & Deployments](labs/02-replicasets-deployments/README.md) · [03 DaemonSets, StatefulSets, Jobs](labs/03-daemonsets-statefulsets-jobs/README.md) |
| **3** | Networking and storage | [04 Services, Ingress, NetworkPolicies](labs/04-services-ingress-networkpolicy/README.md) · [05 Storage, ConfigMaps, Secrets](labs/05-storage-nfs-config-secrets/README.md) |
| **4** | Security and cluster administration | [06 RBAC](labs/06-rbac/README.md) · [07 etcd backup & restore](labs/07-etcd-backup-restore/README.md) |
| **5** | Scheduling, operations, troubleshooting | [08 Scheduling, maintenance, HPA](labs/08-scheduling-maintenance-hpa/README.md) · [Troubleshooting playbook](docs/troubleshooting.md) |

## Repository structure

```text
.
├── cluster-setup/                 # build the platform
│   ├── config/                    # inventory.env · kubeadm-config.yaml · hosts.example
│   ├── scripts/                   # 00-preflight … 08-verify-cluster
│   └── tests/                     # the scripts, tested without a cluster
├── labs/                          # 8 labs: README + validated manifests
│   ├── 01-pod-networking/
│   ├── 02-replicasets-deployments/
│   ├── 03-daemonsets-statefulsets-jobs/
│   ├── 04-services-ingress-networkpolicy/
│   ├── 05-storage-nfs-config-secrets/
│   ├── 06-rbac/
│   ├── 07-etcd-backup-restore/
│   └── 08-scheduling-maintenance-hpa/
├── docs/
│   ├── architecture.md            # reference architecture
│   ├── troubleshooting.md         # Day 5 playbook
│   ├── adr/                       # architecture decision records
│   ├── images/                    # diagrams
│   └── pdf/                       # printable guides
├── hack/                          # configuration and link checks
├── .github/workflows/validate.yml # yamllint · kubeconform · shellcheck · script tests
└── Makefile                       # make validate
```

## Quality gate

Every push runs [`validate.yml`](.github/workflows/validate.yml): **yamllint** on all YAML, **kubeconform** (strict, Kubernetes schemas) on every lab manifest, **shellcheck** on every script, and the [script tests](cluster-setup/tests/run.sh). Those tests run the install scripts against stand-ins for the network and the system tools and check their decisions: which version is installed, what happens when a download fails or GitHub refuses the version lookup, and that the acceptance test really sends a request between two nodes. CI also checks that `kubeadm-config.yaml` agrees with `inventory.env` and that every link in the documentation resolves. Run the same checks locally with `make validate`.

The tests prove the scripts' logic, not a real installation: that is what [`08-verify-cluster.sh`](cluster-setup/scripts/08-verify-cluster.sh) does on your own VMs.

## Design decisions

| ADR | Decision |
|---|---|
| [0001](docs/adr/0001-kubeadm-on-ubuntu.md) | Bootstrap with upstream kubeadm on Ubuntu VMs |
| [0002](docs/adr/0002-containerd-systemd-cgroups.md) | containerd with the systemd cgroup driver |
| [0003](docs/adr/0003-calico-and-non-overlapping-cidrs.md) | Calico CNI and non-overlapping CIDRs |
| [0004](docs/adr/0004-nfs-dynamic-storage.md) | NFS with dynamic provisioning for lab storage |
| [0005](docs/adr/0005-previous-minor-version.md) | Install the previous minor to practise upgrades |

## Author

**Ismail AIT ZAID** · Red Hat Certified Architect (RHCA) · CKA · CKS · Cloud & Platform Architect and trainer

[Website](https://www.ismailaitzaid.com/en/) · [LinkedIn](https://www.linkedin.com/in/ismail-ait-zaid) · [OpenShift GitOps Platform](https://github.com/ITMan-1/openshift-gitops-platform)

This material is used in instructor-led Kubernetes administration training. It is independent and not affiliated with the CNCF or the Linux Foundation.

## License

[MIT](LICENSE)
