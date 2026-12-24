# Lab 04 · Services, Ingress and NetworkPolicies

> **Day 3** · 2–3 h · Intermediate · built for the bare-metal lab: `k8s-master .128 · worker1 .129 · worker2 .130`

## Objectives

- Use every Service type and know when each is (and is not) reachable
- See why `LoadBalancer` stays `<pending>` on bare metal, and what fixes it
- Turn the default-open Pod network into a **zero-trust** 3-tier design with NetworkPolicies
- Expose the app through one Ingress, by host and path

![Traffic and policy design](../../docs/images/traffic-and-policy.png)

## Mental model

| Type | Reachable from | Built on | Typical use |
|---|---|---|---|
| ClusterIP | inside the cluster | virtual IP from `10.96.0.0/12` | service-to-service (default) |
| NodePort | any node IP, port 30000–32767 | ClusterIP + a port on every node | on-prem, dev/test |
| LoadBalancer | one external IP | NodePort + an external LB | cloud, or MetalLB on-prem |
| ExternalName | DNS alias only | CoreDNS CNAME | pointing at something outside |
| Ingress | one IP/port, routed by host/path | an L7 controller in front of ClusterIPs | HTTP(S) to many Services |

```bash
kubectl apply -f manifests/00-namespace.yaml
```

## Part 1 · ClusterIP

```bash
kubectl apply -f manifests/01-backend.yaml
kubectl get svc,endpoints -n netlab
kubectl run curler --rm -it --image=curlimages/curl -n netlab -- \
  curl -s http://backend-service.netlab.svc.cluster.local
```

✅ `Hello from backend` from inside. The ClusterIP is unreachable from your laptop: it only exists in kube-proxy rules on the nodes.

## Part 2 · NodePort

```bash
kubectl apply -f manifests/02-backend-nodeport.yaml
for ip in 192.168.163.128 192.168.163.129 192.168.163.130; do curl -s http://$ip:30080; done
kubectl get pods -n netlab -o wide     # now curl a node that runs NO backend Pod: it still works
```

✅ Every node listens on 30080 and kube-proxy forwards to a healthy Pod anywhere in the cluster.

## Part 3 · LoadBalancer on bare metal

```bash
kubectl apply -f manifests/03-backend-lb.yaml
kubectl get svc backend-lb -n netlab -w     # EXTERNAL-IP <pending> forever
curl http://192.168.163.129:<auto-nodeport> # the NodePort layer still works
kubectl delete -f manifests/03-backend-lb.yaml
```

> There is no cloud controller to hand out an IP. On-prem, **MetalLB** fills the gap with a pool you own, for example `192.168.163.200-220`, answered over ARP or BGP.

## Part 4 · ExternalName

```bash
kubectl apply -f manifests/04-external-api.yaml
kubectl run dnstest --rm -it --image=busybox:1.36 -n netlab -- nslookup external-api.netlab.svc.cluster.local
```

✅ A CNAME to `example.com`: no ClusterIP, no proxying. Useful to migrate a dependency without touching app config.

## Part 5 · NetworkPolicies: from open to zero trust

By default **every Pod can reach every Pod** in every namespace. Policies are enforced by the CNI: Calico enforces them, Flannel does not.

```bash
kubectl get pods -n kube-system -l k8s-app=calico-node   # enforcement is available
kubectl apply -f manifests/05-frontend-database.yaml
kubectl exec -n netlab deploy/frontend -c client -- curl -s database-service   # works: open network
```

**Step 1 · deny everything**

```bash
kubectl apply -f manifests/10-default-deny-all.yaml
kubectl exec -n netlab deploy/frontend -c client -- curl -s --max-time 5 backend-service   # times out (DNS too)
```

**Step 2 · allow DNS, then exactly the flows the design needs**

```bash
kubectl apply -f manifests/11-allow-dns-egress.yaml
kubectl apply -f manifests/12-allow-frontend-to-backend.yaml
kubectl apply -f manifests/13-allow-backend-to-database.yaml
```

| Source | Target | Expected |
|---|---|---|
| frontend | backend:8080 | ✅ allowed |
| backend | database:8080 | ✅ allowed |
| frontend | database:8080 | ❌ blocked |
| a Pod in `default` | database:8080 | ❌ blocked |

```bash
kubectl exec -n netlab deploy/frontend -c client -- curl -s --max-time 5 backend-service
kubectl exec -n netlab deploy/frontend -c client -- curl -s --max-time 5 database-service
kubectl run probe --rm -it --image=curlimages/curl -n default -- \
  curl -s --max-time 5 database-service.netlab.svc.cluster.local
```

Rules to remember: policies are **additive** (OR); a Pod no policy selects stays open; rules match **labels**, namespaces or `ipBlock`, never Pod names; a default-deny without a DNS rule breaks name resolution.

## Part 6 · Final challenge: the full 3-tier app

Install ingress-nginx and expose it on NodePort 30080:

```bash
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/baremetal/deploy.yaml
kubectl -n ingress-nginx patch svc ingress-nginx-controller \
  -p '{"spec":{"ports":[{"name":"http","port":80,"nodePort":30080}]}}'
```

Then build it (a reference solution is in `20-ingress.yaml` and `21-allow-ingress-controller.yaml`):

- [ ] `netlab.company.local/` → frontend, `/api` → backend, through **one** Ingress
- [ ] database reachable **only** from backend
- [ ] `partner-api` ExternalName Service resolvable from backend
- [ ] `/etc/hosts` on your laptop: `192.168.163.129 netlab.company.local`
- [ ] the only allowed paths: ingress → frontend, ingress → backend, frontend → backend, backend → database, everyone → DNS

✅ **Success:** `http://netlab.company.local:30080/` and `/api` work from your laptop; deleting `allow-frontend-to-backend` breaks only frontend → backend.

## Troubleshooting

| Symptom | Likely cause | Check |
|---|---|---|
| ClusterIP not reachable even inside | selector/label mismatch | `kubectl describe svc` → Endpoints |
| NodePort connects but hangs | firewall on the NodePort range | `sudo ufw status` on all nodes |
| LoadBalancer `<pending>` | no cloud provider (expected) | NodePort or MetalLB |
| Policies have no effect | CNI does not enforce | look for calico-node / cilium |
| Policy blocks more than expected | no DNS egress rule | `11-allow-dns-egress.yaml` |
| Ingress 404 | wrong `pathType`, class or port | `kubectl describe ingress -n netlab` |

## Cleanup

```bash
kubectl delete namespace netlab
```
