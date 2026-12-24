# Lab 05 · Storage over NFS, ConfigMaps and Secrets

> **Day 3** · 90–120 min · Intermediate · NFS server `nfs.it24.local` (192.168.163.131), export `/srv/nfs/k8s`

## Objectives

- Build the full chain **NFS export → PersistentVolume → PersistentVolumeClaim → Pod** and prove data survives the Pod
- Move from static PVs to **dynamic provisioning** with the `nfs-client` StorageClass
- Inject configuration with **ConfigMaps** and credentials with **Secrets**, as variables and as files
- Combine all of it in one Deployment

![Storage chain](../../docs/images/storage-chain.png)

## Prerequisites

The NFS server and the provisioner are installed by the platform scripts:

```bash
sudo ./cluster-setup/scripts/06-setup-nfs-server.sh          # on nfs.it24.local
sudo apt-get install -y nfs-common                          # on every Kubernetes node
./cluster-setup/scripts/07-install-nfs-provisioner.sh       # on the control plane
```

Test the export from one node before involving Kubernetes:

```bash
sudo mount -t nfs 192.168.163.131:/srv/nfs/k8s /mnt && echo ok | sudo tee /mnt/test.txt && sudo umount /mnt
```

## Part A · Static provisioning

```bash
kubectl apply -f manifests/01-pv-nfs-app-data.yaml
kubectl get pv pv-nfs-app-data                 # Available
kubectl apply -f manifests/02-pvc-app-data.yaml
kubectl get pvc,pv                             # both Bound
```

`storageClassName: ""` plus `volumeName` pins the claim to this PV and keeps the default StorageClass out of the way.

| PV field | Meaning |
|---|---|
| `capacity.storage` | the size Kubernetes tracks; NFS does not enforce it |
| `accessModes: ReadWriteMany` | NFS allows mounts from many nodes at once |
| `persistentVolumeReclaimPolicy: Retain` | data stays after the PVC is deleted |

## Part B · Prove persistence

```bash
kubectl apply -f manifests/03-pod-storage-test.yaml
kubectl wait --for=condition=Ready pod/storage-test --timeout=60s
kubectl exec storage-test -- sh -c 'echo "persisted at $(date)" > /data/proof.txt'
cat /srv/nfs/k8s/proof.txt                      # on the NFS server: the file is there
kubectl delete pod storage-test
kubectl apply -f manifests/03-pod-storage-test.yaml
kubectl exec storage-test -- cat /data/proof.txt   # same timestamp
```

## Part C · Dynamic provisioning

```bash
kubectl get storageclass                        # nfs-client (default)
kubectl apply -f manifests/04-pvc-dynamic.yaml
kubectl get pvc pvc-dynamic-demo                # Bound, and nobody wrote a PV
ls /srv/nfs/k8s                                 # on the NFS server: one sub-directory per claim
```

✅ This is how a platform serves many teams: they ask for a claim, the provisioner does the rest.

## Part D · ConfigMaps

```bash
kubectl apply -f manifests/05-configmap-app.yaml -f manifests/06-pod-configmap-demo.yaml
kubectl exec configmap-demo -- env | grep -E 'APP_ENV|LOG_LEVEL'
kubectl exec configmap-demo -- cat /etc/app-config/app.properties
```

| Consumed as | Inside the container | Best for |
|---|---|---|
| `envFrom` / `env.valueFrom` | environment variables | flags, ports, feature toggles |
| `volumes.configMap` | one file per key | whole config files |

## Part E · Secrets

```bash
kubectl create secret generic db-credentials \
  --from-literal=username=admin --from-literal=password='S#uperSecret!'
kubectl apply -f manifests/08-pod-secret-demo.yaml
kubectl exec secret-demo -- env | grep DB_
kubectl exec secret-demo -- cat /etc/db-secret/username
kubectl get secret db-credentials -o jsonpath='{.data.password}' | base64 -d; echo
```

> **Base64 is encoding, not encryption.** Anyone who can read the Secret can decode it. Restrict `get secrets` with RBAC (lab 06), enable encryption at rest on the API server, and use an external secrets manager beyond the lab. [`07-secret-db.example.yaml`](manifests/07-secret-db.example.yaml) shows the YAML form for study only.

## Part F · Everything together

```bash
kubectl apply -f manifests/09-app-full.yaml
kubectl rollout status deployment/demo-app
POD=$(kubectl get pod -l app=demo-app -o jsonpath='{.items[0].metadata.name}')
kubectl exec $POD -- env | grep -E 'APP_ENV|DB_'
kubectl exec $POD -- sh -c 'echo "written by demo-app" > /data/from-deployment.txt'
```

✅ Two replicas share one `ReadWriteMany` claim, read config from a ConfigMap and credentials from a Secret.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| PVC `Pending` | no matching PV, or provisioner down | `kubectl describe pvc`; `kubectl get pods -n nfs-provisioner` |
| Pod stuck `ContainerCreating` | NFS mount failing on the node | `nfs-common` installed? `nc -zv 192.168.163.131 2049` |
| Permission denied on write | export options or UID mismatch | `no_root_squash` and mode 0777 (lab) |
| Dynamic PVC never provisions | provisioner name mismatch | StorageClass `provisioner` must match the chart |

## Cleanup

```bash
kubectl delete -f manifests/09-app-full.yaml -f manifests/08-pod-secret-demo.yaml \
  -f manifests/06-pod-configmap-demo.yaml -f manifests/05-configmap-app.yaml \
  -f manifests/04-pvc-dynamic.yaml -f manifests/03-pod-storage-test.yaml \
  -f manifests/02-pvc-app-data.yaml -f manifests/01-pv-nfs-app-data.yaml
kubectl delete secret db-credentials
```
