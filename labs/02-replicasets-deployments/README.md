# Lab 02 · ReplicaSets and Deployments

> **Day 2** · 50–70 min · Beginner → Intermediate · deploy, break, heal, scale, update, roll back

## Objectives

- See **self-healing** in its purest form with a bare ReplicaSet
- Understand the three layers **Deployment → ReplicaSet → Pods**
- Run a zero-downtime **rolling update** and a one-command **rollback**
- Know why production uses Deployments, not bare ReplicaSets

## Setup

```bash
kubectl create namespace k8s-lab
kubectl config set-context --current --namespace=k8s-lab
```

## Part A · ReplicaSet

```bash
kubectl apply -f manifests/web-rs.yaml
kubectl get rs,pods                         # DESIRED = CURRENT = READY = 3
kubectl delete pod <one-web-frontend-pod>   # simulate a crash
kubectl get pods                            # a new Pod appears within seconds
kubectl scale rs web-frontend --replicas=5
kubectl scale rs web-frontend --replicas=3
```

✅ The controller loop compares **desired** with **observed** state and fixes the difference. You never created the replacement Pod.

> A ReplicaSet cannot change the image safely. That gap is what a Deployment fills.

```bash
kubectl delete rs web-frontend              # free the Pods before Part B
```

## Part B · Deployment

[`web-deployment.yaml`](manifests/web-deployment.yaml) adds a `RollingUpdate` strategy (`maxSurge: 1`, `maxUnavailable: 0`), a readiness probe and resource requests: the minimum for a real zero-downtime rollout.

```bash
kubectl apply -f manifests/web-deployment.yaml
kubectl get deploy,rs,pods                  # one RS with a hash suffix, created for you

# Rolling update 1.25 → 1.27
kubectl set image deployment/web-frontend nginx=nginx:1.27-alpine
kubectl annotate deployment/web-frontend kubernetes.io/change-cause="nginx 1.27" --overwrite
kubectl rollout status deployment/web-frontend
kubectl get rs                              # old RS scaled to 0, new RS at 3

# Roll back
kubectl rollout undo deployment/web-frontend
kubectl get deploy web-frontend -o jsonpath='{.spec.template.spec.containers[0].image}'; echo
kubectl rollout history deployment/web-frontend

# Scale
kubectl scale deployment web-frontend --replicas=5
```

✅ `maxUnavailable: 0` guarantees 3 ready Pods at every moment of the rollout. The readiness probe ensures "ready" means "serving".

## ReplicaSet vs Deployment

| Capability | ReplicaSet | Deployment |
|---|---|---|
| Keep N Pods running | yes | yes (through its RS) |
| Manual scaling | yes | yes |
| Rolling update | no | yes |
| Rollback and history | no | yes |
| Everyday use | rarely directly | the standard |

## Validation checklist

- [ ] RS reached 3/3/3 and replaced a deleted Pod
- [ ] Deployment created its own RS
- [ ] `set image` rolled out with zero downtime and a second RS appeared
- [ ] `rollout undo` restored `nginx:1.25-alpine`

## Troubleshooting

| Symptom | Likely cause | Check |
|---|---|---|
| Pods `Pending` | not enough CPU/memory | `kubectl describe pod` |
| READY never 1/1 | readiness probe failing | `kubectl logs`, `kubectl describe pod` |
| Rollout stuck | bad tag or crash loop | `kubectl rollout status`, `kubectl get events` |
| Old Pods never terminate | `maxUnavailable: 0` needs room to surge | `kubectl get rs`, node capacity |

## Cleanup

```bash
kubectl delete namespace k8s-lab
kubectl config set-context --current --namespace=default
```

## Check yourself

1. What does a ReplicaSet do when one of its Pods is deleted?
2. Which object does a Deployment create and manage?
3. Which command starts a rolling update? Which one undoes it?
4. What do `maxSurge` and `maxUnavailable` control?
