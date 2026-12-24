# Lab 08 · Scheduling, node maintenance and autoscaling

> **Day 5** · 90 min · Intermediate · 6 exercises on the multi-node lab cluster

| # | Exercise | You learn |
|---|---|---|
| 1 | Cordon, drain, uncordon | take a node out of service without dropping workloads |
| 2 | nodeSelector | pin a Pod to labelled nodes |
| 3 | Node affinity | required vs preferred placement |
| 4 | Pod affinity / anti-affinity | co-locate or spread replicas |
| 5 | Taints and tolerations | reserve nodes for a workload |
| 6 | Horizontal Pod Autoscaler | scale on measured CPU |

`W1=k8s-worker1.it24.local` and `W2=k8s-worker2.it24.local` are used below.

## 1 · Node maintenance

```bash
kubectl apply -f manifests/web-anti-affinity.yaml -f manifests/pdb-web.yaml
kubectl cordon $W1                        # SchedulingDisabled; nothing evicted yet
kubectl drain $W1 --ignore-daemonsets --delete-emptydir-data
kubectl get pods -o wide -w               # Pods move; the PDB keeps 2 web replicas up
kubectl uncordon $W1
```

> Cordon only blocks **new** Pods. Drain evicts and respects PodDisruptionBudgets. This is exactly the sequence used for a `kubeadm upgrade` of a node.

## 2 · nodeSelector

```bash
kubectl label nodes $W2 disk=ssd
kubectl apply -f manifests/ssd-pod.yaml
kubectl get pod ssd-pod -o wide           # on W2
```

If no node carries the label, the Pod stays `Pending` forever.

## 3 · Node affinity

```bash
kubectl label nodes $W1 zone=zone-a
kubectl label nodes $W2 zone=zone-b
kubectl apply -f manifests/required-affinity.yaml    # only zone-a
kubectl apply -f manifests/preferred-affinity.yaml   # zone-a if possible
kubectl label nodes $W1 zone-                        # remove the label, recreate both Pods and compare
```

**required** = hard constraint (Pending if unmet) · **preferred** = weighted best effort.

## 4 · Pod affinity and anti-affinity

```bash
kubectl run frontend-anchor --image=nginx:alpine --labels=app=frontend
kubectl apply -f manifests/frontend-affine.yaml      # same node as app=frontend
kubectl get pods -l app=web -o wide                  # anti-affinity: one web replica per node
```

With 2 workers and 3 replicas, one web replica stays `Pending` unless the control plane accepts workloads. Anti-affinity is how one node failure is kept from taking every replica down.

## 5 · Taints and tolerations

```bash
kubectl taint nodes $W2 dedicated=gpu:NoSchedule
kubectl run plain-pod --image=nginx:alpine           # never lands on W2
kubectl apply -f manifests/gpu-toleration.yaml       # allowed on W2
kubectl taint nodes $W2 dedicated=gpu:NoSchedule-
kubectl taint nodes $W2 dedicated=gpu:NoExecute      # evicts Pods without the toleration
kubectl get pods -o wide -w
kubectl taint nodes $W2 dedicated=gpu:NoExecute-
```

Taints live on **nodes**, tolerations on **Pods**. `NoSchedule` blocks new Pods; `NoExecute` also evicts running ones.

## 6 · Horizontal Pod Autoscaler

```bash
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
# lab clusters use self-signed kubelet certificates:
kubectl -n kube-system patch deploy metrics-server --type=json \
  -p '[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
kubectl top nodes

kubectl apply -f manifests/php-apache-hpa.yaml
kubectl run load-generator --image=busybox:1.36 --restart=Never -- \
  /bin/sh -c "while true; do wget -q -O- http://php-apache; done"
kubectl get hpa php-apache -w                        # replicas climb above 50 % CPU
kubectl delete pod load-generator                    # scale-down follows after a few minutes
```

HPA needs **requests** to compute utilisation and **metrics-server** to measure it. Scale-up is fast; scale-down is deliberately slow to avoid flapping.

## Cleanup

```bash
kubectl delete -f manifests/ --ignore-not-found
kubectl delete pod frontend-anchor plain-pod --ignore-not-found
kubectl label nodes $W1 $W2 zone- disk- 2>/dev/null
```
