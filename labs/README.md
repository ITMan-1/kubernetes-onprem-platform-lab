# Labs: the 5-day Kubernetes Administration Bootcamp

Every lab runs on the platform built in [`cluster-setup/`](../cluster-setup/README.md). Each folder holds a `README.md` (objectives, steps, expected results, troubleshooting, cleanup) and a `manifests/` folder that is validated in CI.

![Bootcamp path](../docs/images/bootcamp-path.png)

| Day | Lab | Topics | Time |
|---|---|---|---|
| 1 | [00 · Build the cluster](../cluster-setup/README.md) | containerd, kubeadm, Calico, worker join, NFS, acceptance test | 3 h |
| 1 | [01 · Pod networking](01-pod-networking/README.md) | Pod model, shared network namespace, Pod-to-Pod across nodes | 1 h |
| 2 | [02 · ReplicaSets and Deployments](02-replicasets-deployments/README.md) | self-healing, rolling update, rollback, scaling | 1 h |
| 2 | [03 · DaemonSets, StatefulSets, Jobs](03-daemonsets-statefulsets-jobs/README.md) | node agents, stable identity, batch and cron | 1.5 h |
| 3 | [04 · Services, Ingress, NetworkPolicies](04-services-ingress-networkpolicy/README.md) | ClusterIP → Ingress, bare-metal LB, zero-trust 3-tier | 2.5 h |
| 3 | [05 · Storage, ConfigMaps, Secrets](05-storage-nfs-config-secrets/README.md) | NFS PV/PVC, dynamic provisioning, config injection | 2 h |
| 4 | [06 · RBAC](06-rbac/README.md) | Roles, bindings, least privilege, auditing | 1 h |
| 4 | [07 · etcd backup and restore](07-etcd-backup-restore/README.md) | snapshot, disaster simulation, recovery, RPO/RTO | 1 h |
| 5 | [08 · Scheduling, maintenance, HPA](08-scheduling-maintenance-hpa/README.md) | drain, affinity, taints, PDB, autoscaling | 1.5 h |
| 5 | [Troubleshooting playbook](../docs/troubleshooting.md) | break-fix scenarios across the whole platform | 2 h |

All labs are also bundled as one printable book: [`docs/pdf/Kubernetes_Bootcamp_Lab_Book.pdf`](../docs/pdf/Kubernetes_Bootcamp_Lab_Book.pdf).

## Conventions

- `✅` marks the result you must see before moving on
- Every lab ends with a cleanup so the next one starts from a clean cluster
- Commands run on the control plane unless the step says otherwise
