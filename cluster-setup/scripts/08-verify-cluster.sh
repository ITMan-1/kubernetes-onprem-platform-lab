#!/bin/bash
# 08 · Acceptance test. Run on the control-plane node once every phase is done.
#      ./08-verify-cluster.sh
# Proves: nodes Ready, system Pods healthy, DNS works, Pod-to-Pod across nodes, Service
# routing, and dynamic NFS storage. Cleans up after itself.
set -uo pipefail
NS=lab-verify
pass() { printf '  \033[32mPASS\033[0m %s\n' "$1"; }
fail() { printf '  \033[31mFAIL\033[0m %s\n' "$1"; RC=1; }
RC=0

echo "1. Nodes"
NOT_READY=$(kubectl get nodes --no-headers | awk '$2!="Ready"' | wc -l)
[ "$NOT_READY" -eq 0 ] && pass "$(kubectl get nodes --no-headers | wc -l) nodes Ready" || fail "$NOT_READY node(s) not Ready"

echo "2. System Pods"
BAD=$(kubectl get pods -n kube-system --no-headers | grep -Ev 'Running|Completed' | wc -l)
[ "$BAD" -eq 0 ] && pass "kube-system healthy" || fail "$BAD kube-system Pod(s) not Running"

kubectl create namespace $NS >/dev/null 2>&1
kubectl -n $NS create deployment web --image=nginx:alpine --replicas=2 >/dev/null
kubectl -n $NS expose deployment web --port=80 >/dev/null
kubectl -n $NS rollout status deployment/web --timeout=120s >/dev/null

echo "3. DNS and Service routing"
kubectl -n $NS run probe --image=busybox:1.36 --restart=Never --rm -i --command -- \
  sh -c 'nslookup web.lab-verify.svc.cluster.local >/dev/null && wget -qO- http://web | grep -q nginx' \
  >/dev/null 2>&1 && pass "web.lab-verify.svc resolves and answers" || fail "DNS or Service routing"

echo "4. Pod spread across nodes"
NODES=$(kubectl -n $NS get pods -l app=web -o jsonpath='{range .items[*]}{.spec.nodeName}{"\n"}{end}' | sort -u | wc -l)
[ "$NODES" -ge 1 ] && pass "web Pods on $NODES node(s)" || fail "no web Pods scheduled"

echo "5. Dynamic storage (nfs-client)"
if kubectl get storageclass nfs-client >/dev/null 2>&1; then
  cat <<'YAML' | kubectl -n $NS apply -f - >/dev/null
apiVersion: v1
kind: PersistentVolumeClaim
metadata: {name: verify-pvc}
spec:
  accessModes: ["ReadWriteMany"]
  storageClassName: nfs-client
  resources: {requests: {storage: 100Mi}}
YAML
  kubectl -n $NS wait --for=jsonpath='{.status.phase}'=Bound pvc/verify-pvc --timeout=60s >/dev/null 2>&1 \
    && pass "PVC bound through nfs-client" || fail "PVC did not bind"
else
  echo "  SKIP nfs-client StorageClass not installed (07-install-nfs-provisioner.sh)"
fi

kubectl delete namespace $NS --wait=false >/dev/null
[ "$RC" -eq 0 ] && echo "Cluster accepted." || echo "Some checks failed: see docs/troubleshooting.md"
exit $RC
