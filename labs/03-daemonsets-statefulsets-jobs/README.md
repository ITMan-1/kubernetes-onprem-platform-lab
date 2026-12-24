# Lab 03 · DaemonSets, StatefulSets, Jobs and CronJobs

> **Day 2** · 75–90 min · Intermediate · needs 2+ nodes and a default StorageClass (`nfs-client`)

## Why not a Deployment for everything?

A Deployment does not care **where** a Pod runs or **which** Pod is which. Three kinds of workload break that assumption:

| Workload | Identity across restarts | Runs on | Typical use |
|---|---|---|---|
| Deployment | new name, new IP | any N nodes | stateless web apps, APIs |
| **DaemonSet** | new name, new IP | every node, one each | log and metrics agents, CNI (calico-node) |
| **StatefulSet** | same name, same volume | any N nodes | databases, queues, clustered apps |
| **Job / CronJob** | runs once, then exits | any node | migrations, batch, scheduled backups |

## Module 1 · DaemonSets

The node count **is** the replica count. Add a node and the agent follows.

```bash
kubectl apply -f manifests/logging-daemonset.yaml
kubectl get pods -l app=fluentbit-agent -o wide    # one Pod per node, control plane included
kubectl get nodes --no-headers | wc -l             # same number
```

The `tolerations` block lets the agent run on the control plane, which carries the `node-role.kubernetes.io/control-plane:NoSchedule` taint.

```bash
kubectl apply -f manifests/monitoring-daemonset.yaml
kubectl exec -it <node-exporter-pod> -- wget -qO- localhost:9100/metrics | head -5
```

> `hostNetwork` and `hostPID` give real access to the node. Use them only for trusted, purpose-built agents.

**Scheduling behaviour:**

```bash
kubectl cordon k8s-worker2.it24.local
kubectl delete pod -l app=fluentbit-agent --field-selector spec.nodeName=k8s-worker2.it24.local
kubectl get pods -l app=fluentbit-agent -o wide    # replacement Pending: node refuses new Pods
kubectl uncordon k8s-worker2.it24.local            # Pod schedules back within seconds
```

## Module 2 · StatefulSets

Each Pod gets a predictable name (`web-0`, `web-1`, `web-2`), a stable DNS name through a **headless Service**, and its **own PVC** from `volumeClaimTemplates`. Pods are created in order and removed in reverse order.

```bash
kubectl apply -f manifests/web-headless-svc.yaml -f manifests/web-statefulset.yaml
kubectl get pods -l app=web -w                     # created one at a time
kubectl get pvc                                    # data-web-0, data-web-1, data-web-2

# Stable network identity
kubectl run dns-test --rm -it --image=busybox:1.36 --restart=Never -- \
  nslookup web-0.web-headless.default.svc.cluster.local

# Storage survives Pod deletion
kubectl exec web-0 -- sh -c 'echo "hello from web-0" > /usr/share/nginx/html/proof.txt'
kubectl delete pod web-0
kubectl exec web-0 -- cat /usr/share/nginx/html/proof.txt   # hello from web-0
```

✅ Same name, same PVC re-attached: that is the whole point of a StatefulSet. In this lab the PVCs are served by the `nfs-client` StorageClass.

## Module 3 · Jobs and CronJobs

```bash
kubectl apply -f manifests/pi-job.yaml
kubectl get jobs                                   # COMPLETIONS 1/1
kubectl logs job/pi-calc | head -c 200; echo
```

`backoffLimit` gives retries; `parallelism` + `completions` process a queue in parallel; `ttlSecondsAfterFinished` cleans finished Jobs.

```bash
kubectl apply -f manifests/backup-cronjob.yaml
kubectl get jobs --watch                           # a run every 2 minutes
kubectl logs job/$(kubectl get jobs -o jsonpath='{.items[-1].metadata.name}')
```

| Field | Purpose |
|---|---|
| `schedule` | 5-field cron: minute hour day month weekday |
| `concurrencyPolicy: Forbid` | skip a run while the previous one is still going |
| `successfulJobsHistoryLimit` | how many finished Jobs to keep |
| `startingDeadlineSeconds` | how late a missed run may still start |

> Set `concurrencyPolicy: Forbid` explicitly for anything that must not overlap, such as backups or reconciliations. The default is `Allow`.

## Cleanup

```bash
kubectl delete -f manifests/
kubectl delete pvc -l app=web        # StatefulSet PVCs are kept on purpose: delete them yourself
```

## Key takeaways

| Workload | One line |
|---|---|
| DaemonSet | exactly one Pod per node, automatically |
| StatefulSet | stable name + DNS + storage per Pod |
| Job | runs to completion with retries |
| CronJob | a Job on a schedule |
