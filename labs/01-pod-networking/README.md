# Lab 01 · Pods and Pod-to-Pod networking

> **Day 1** · 45–60 min · Beginner · `kubectl` + the lab cluster

## Objectives

- Explain what a Pod is and why Kubernetes schedules Pods rather than bare containers
- Prove that containers in **one Pod** share one IP, one loopback interface and one port space
- Prove that containers in **different Pods** do not, and must use the Pod IP (or a Service)
- Understand why Pod IPs are not stable, which leads to Services in lab 04

## Concept

A Pod is the smallest deployable unit: a wrapper around one or more containers that are co-scheduled on the same node and share a **Linux network namespace**. The `pause` (sandbox) container holds that namespace open; every app container joins it.

```text
Node
└── Pod  (one network namespace · Pod IP 10.244.1.20)
    ├── pause / sandbox   ← holds the namespace
    ├── container A (nginx :80)
    └── container B (busybox)      → localhost:80 reaches A
```

The Kubernetes network model has two rules that matter here:

1. Every Pod gets its own unique IP, shared by all its containers.
2. Every Pod can reach every other Pod by IP, across nodes, **without NAT**. Calico implements this in our lab (`10.244.0.0/16`).

Multi-container Pods are for tightly coupled helpers: **sidecar** (log shipper), **ambassador** (proxy), **init container** (setup before start). Most Pods have one container.

## Part A · Two containers, one Pod

```bash
kubectl apply -f manifests/shared-network.yaml
kubectl get pod shared-network -o wide          # READY 2/2, one IP
kubectl exec -it shared-network -c client -- sh
  wget -qO- http://localhost                    # nginx answers from the sibling container
  wget -qO- http://127.0.0.1                    # same loopback
  netstat -tln                                  # port 80 is visible from the client container
  exit
```

✅ **Expected:** `Welcome to nginx!` although busybox has no nginx. Both containers live in the same namespace.

## Part B · Two Pods, two namespaces

```bash
kubectl apply -f manifests/nginx.yaml -f manifests/busybox.yaml
kubectl get pods -o wide                        # two Pods, two IPs, maybe two nodes
kubectl exec -it busybox -- sh
  wget -qO- http://localhost                    # Connection refused
  wget -qO- http://<nginx-pod-ip>               # works: Pod-to-Pod over the CNI
  exit
```

✅ **Expected:** `localhost` fails and the Pod IP works. `localhost` never crosses a Pod boundary.

## Go further (architect's view)

```bash
# Which node did each Pod land on, and which Calico route serves it?
kubectl get pods -o wide
ip route | grep 10.244        # on a node: one route per remote Pod block (Calico)
sudo crictl pods              # on a node: the sandbox (pause) behind every Pod
```

## Same Pod vs different Pods

| Property | Same Pod | Different Pods |
|---|---|---|
| Network namespace | one, shared | one per Pod |
| IP addresses | one for the Pod | one per Pod |
| `localhost` | reaches siblings | only itself |
| Correct way to connect | `localhost:<port>` | Pod IP, or a **Service** in production |

> Pod IPs change whenever a Pod is recreated, for example during a rolling update. Never hard-code them: a Service gives a stable address (lab 04).

## Troubleshooting

| Symptom | Check |
|---|---|
| Pod `Pending` | `kubectl describe pod <name>` → Events (resources, image pull) |
| `wget` fails inside the same Pod | READY must be `2/2`; use `-c client` |
| Pod-to-Pod fails across nodes | `kubectl -n kube-system get pods -l k8s-app=calico-node`; check the Pod CIDR does not overlap the node subnet |

## Cleanup

```bash
kubectl delete -f manifests/
```

## Check yourself

1. Which kernel feature lets containers in a Pod share one network identity?
2. How many IPs does a Pod with three containers get?
3. Why did `localhost` fail in Part B?
4. Why is addressing a Pod by IP a bad idea in production?
