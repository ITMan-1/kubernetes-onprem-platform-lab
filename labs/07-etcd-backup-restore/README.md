# Lab 07 · etcd backup and disaster recovery

> **Day 4** · 45–60 min · Intermediate · SSH with sudo on `k8s-master`
>
> ⚠️ **Disposable lab cluster only.** This lab stops etcd and moves its data directory away on purpose.

## Why it matters

Every Pod, Deployment, Secret and ConfigMap is a record in **etcd**. The API server is the only component that talks to it. Lose etcd without a snapshot and Kubernetes forgets everything, even if containers are still running on the nodes. A tested restore turns a multi-day rebuild into a 10-minute recovery.

![etcd recovery flow](../../docs/images/etcd-recovery.png)

## Prerequisites

```bash
# etcdctl matching the server version
kubectl -n kube-system exec etcd-k8s-master -- etcd --version
sudo apt-get install -y etcd-client      # or the official release binary

# kubeadm defaults used below
export ETCDCTL_API=3
ETCD="--endpoints=https://127.0.0.1:2379 --cacert=/etc/kubernetes/pki/etcd/ca.crt \
      --cert=/etc/kubernetes/pki/etcd/server.crt --key=/etc/kubernetes/pki/etcd/server.key"
```

> No install rights? Every command also runs inside the etcd static Pod: `kubectl -n kube-system exec etcd-k8s-master -- etcdctl ...`

## Phase 1 · Healthy backup

```bash
sudo -E etcdctl $ETCD endpoint health
kubectl apply -f manifests/demo-workload.yaml
kubectl create secret generic db-credentials --from-literal=password=SuperSecret123
sudo ./scripts/etcd-snapshot.sh /opt/etcd-backup        # save + status table
scp /opt/etcd-backup/snapshot-*.db backup-server:/backups/etcd/   # never keep the only copy on the node
```

## Phase 2 · Simulate the disaster

```bash
sudo systemctl stop kubelet                      # the etcd static Pod stops being managed
sudo mv /var/lib/etcd /var/lib/etcd-LOST-$(date +%s)
kubectl get nodes                                # connection refused: the cluster is gone
```

## Phase 3 · Restore

```bash
sudo ./scripts/etcd-restore.sh /opt/etcd-backup/snapshot-<timestamp>.db
# manual equivalent:
#   sudo etcdutl snapshot restore <snap> --data-dir=/var/lib/etcd
#   sudo systemctl start kubelet
kubectl get nodes
kubectl get deployments,configmaps,secrets
```

✅ `demo-app` 3/3, `important-config` with `release: v2.4.1` and `db-credentials` are back: the cluster is replayed to the moment of the snapshot. Anything changed after it is lost, which is why backup frequency is a design decision.

## Verification

| Check | Command | Expected |
|---|---|---|
| API server | `kubectl get nodes` | all Ready |
| etcd | `kubectl get pods -n kube-system` | `etcd-*` 1/1 Running |
| Workloads | `kubectl get deploy demo-app` | 3/3 |
| Config | `kubectl get cm important-config -o yaml` | `release: v2.4.1` |
| Secrets | `kubectl get secret db-credentials` | present |

## Production design

- **Automate** snapshots (systemd timer or CronJob) and **store them off-cluster** (object storage, backup server)
- **Encrypt** snapshots: they contain every Secret in clear
- **Test restores** on a schedule: an untested backup is a guess
- Write down **RPO** (how old the last snapshot may be) and **RTO** (how fast you restore)
- Run etcd with **3 or 5 members** in production: losing one member then costs no downtime

## Cleanup

```bash
kubectl delete -f manifests/demo-workload.yaml
kubectl delete secret db-credentials
sudo rm -rf /var/lib/etcd-LOST-* /var/lib/etcd-before-restore-*
```
