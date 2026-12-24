# Troubleshooting playbook (Day 5)

Work from the outside in: **node → kubelet/runtime → control plane → network → workload**. Most incidents are found in the first two minutes with the commands below.

## The first five commands

```bash
kubectl get nodes -o wide
kubectl get pods -A -o wide | grep -Ev 'Running|Completed'
kubectl get events -A --sort-by=.lastTimestamp | tail -20
kubectl describe pod <pod> -n <ns>          # Events at the bottom
kubectl logs <pod> -n <ns> [-c <container>] [--previous]
```

## By layer

| Layer | Symptom | Look at | Typical fix |
|---|---|---|---|
| Node | `NotReady` | `systemctl status kubelet containerd`, `journalctl -u kubelet -n 50` | start/restart services; swap off; cgroup driver |
| Runtime | `ContainerCreating` forever | `sudo crictl ps -a`, `sudo crictl logs <id>` | image pull, registry access, disk full |
| Control plane | `kubectl` refused | `sudo crictl ps | grep -E 'apiserver|etcd'`, `/etc/kubernetes/manifests/*.yaml` | fix the static Pod manifest; restore etcd (lab 07) |
| Certificates | `x509: certificate has expired` | `sudo kubeadm certs check-expiration` | `sudo kubeadm certs renew all`, restart static Pods |
| CNI | Pods without IP, cross-node traffic fails | `kubectl -n kube-system get pods -l k8s-app=calico-node`, `ip route` | CIDR overlap, blocked BGP 179 / IP-in-IP |
| DNS | `nslookup` fails in Pods | `kubectl -n kube-system get pods -l k8s-app=kube-dns`, Pod `/etc/resolv.conf` | CoreDNS down; NetworkPolicy missing DNS egress |
| Service | Service has no answer | `kubectl get endpoints <svc>` | selector does not match Pod labels; wrong `targetPort` |
| Scheduling | `Pending` | `kubectl describe pod` → `FailedScheduling` | resources, taints, affinity, PVC unbound |
| Storage | PVC `Pending` | `kubectl describe pvc`, provisioner logs | StorageClass name, NFS reachability, `nfs-common` |
| Workload | `CrashLoopBackOff` | `kubectl logs --previous`, `describe` exit code | config/secret missing, probe too strict, OOMKilled |

## Break-fix scenarios for the class

The instructor breaks one thing; learners find and fix it, then explain the root cause.

| # | Break | Expected diagnosis |
|---|---|---|
| 1 | `sudo systemctl stop kubelet` on a worker | node `NotReady`, Pods rescheduled after the eviction timeout |
| 2 | typo in `/etc/kubernetes/manifests/kube-scheduler.yaml` | new Pods stay `Pending`, scheduler Pod missing |
| 3 | `kubectl -n kube-system scale deploy coredns --replicas=0` | DNS lookups fail, Services by IP still work |
| 4 | change a Service selector | `kubectl get endpoints` is empty |
| 5 | apply `default-deny-all` in a namespace | everything times out, including DNS |
| 6 | taint every worker `NoSchedule` | new Pods `Pending` with `untolerated taint` |
| 7 | stop `nfs-kernel-server` | new Pods with PVCs stuck `ContainerCreating` |
| 8 | wrong image tag in a Deployment | `ImagePullBackOff`, rollout stuck; fix with `rollout undo` |

## Useful one-liners

```bash
kubectl get pods -A --field-selector=status.phase!=Running
kubectl top nodes; kubectl top pods -A --sort-by=memory | head
kubectl auth can-i --list --as=system:serviceaccount:<ns>:<sa> -n <ns>
kubectl debug node/<node> -it --image=busybox:1.36      # shell on a node, through the API
sudo crictl inspectp <pod-sandbox-id> | jq '.info.runtimeSpec.linux.namespaces'
```
