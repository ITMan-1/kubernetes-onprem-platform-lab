# Lab 06 · RBAC: least-privilege access

> **Day 4** · 45–60 min · Intermediate · cluster-admin kubeconfig on the control plane

## Objectives

- Tell **Role / RoleBinding** (namespaced) from **ClusterRole / ClusterRoleBinding** (cluster-wide)
- Grant a ServiceAccount read-only access to Pods in one namespace
- Grant a group cluster-wide read access to Nodes
- Reuse a built-in ClusterRole inside one namespace
- Design a least-privilege role for a CI/CD pipeline and audit it with `kubectl auth can-i`

## Core concepts

| Object | Scope | Purpose |
|---|---|---|
| Role | namespace | verbs on resources in one namespace |
| ClusterRole | cluster | verbs cluster-wide, or on cluster-scoped resources (nodes, PVs) |
| RoleBinding | namespace | grants a Role **or a ClusterRole** in one namespace |
| ClusterRoleBinding | cluster | grants a ClusterRole everywhere |

A role is a stencil of permissions; a **binding** glues it to an identity. A role alone grants nothing.

**Subjects:** `User` and `Group` come from outside (certificates, OIDC). `ServiceAccount` is the only identity Kubernetes manages itself.

**Rules:** `apiGroups` (`""` = core: pods, services, secrets; `apps` = deployments) × `resources` × `verbs` (`get list watch create update patch delete deletecollection`).

```bash
kubectl apply -f manifests/00-setup.yaml      # namespace payments, SAs pod-viewer and ci-bot
SA=system:serviceaccount:payments
```

## Task 1 · Namespace read-only

```bash
kubectl apply -f manifests/01-pod-reader.yaml
kubectl auth can-i list pods   -n payments --as=$SA:pod-viewer    # yes
kubectl auth can-i delete pods -n payments --as=$SA:pod-viewer    # no
kubectl auth can-i list pods   -n default  --as=$SA:pod-viewer    # no: the Role is namespaced
```

## Task 2 · Cluster-wide read for a group

```bash
kubectl apply -f manifests/02-node-reader.yaml
kubectl auth can-i list nodes --as=alice --as-group=sre-team      # yes
kubectl auth can-i list nodes --as=alice                          # no
```

## Task 3 · Reuse a ClusterRole in one namespace

```bash
kubectl apply -f manifests/03-dev-view.yaml
kubectl auth can-i list configmaps -n payments    --as=$SA:pod-viewer   # yes
kubectl auth can-i list configmaps -n kube-system --as=$SA:pod-viewer   # no
```

## Task 4 · Least privilege for CI/CD

```bash
kubectl apply -f manifests/04-ci-deployer.yaml
kubectl auth can-i update deployments -n payments --as=$SA:ci-bot   # yes
kubectl auth can-i get secrets        -n payments --as=$SA:ci-bot   # no
kubectl auth can-i delete namespaces              --as=$SA:ci-bot   # no
```

## Task 5 · Audit

```bash
kubectl auth can-i --list -n payments --as=$SA:ci-bot
kubectl get roles,rolebindings -n payments -o wide
kubectl get clusterrolebindings -o json | jq '.items[] | select(.subjects[]?.name=="sre-team") | .metadata.name'
```

## Access patterns for a real platform

| Persona | Pattern |
|---|---|
| Developer | built-in `view` via a RoleBinding in each namespace they own |
| Namespace admin | built-in `admin` via a RoleBinding: full control, no cluster scope |
| CI/CD pipeline | custom Role on deployments/pods/configmaps; never secrets or RBAC verbs |
| Monitoring agent | ClusterRole `get list watch` on pods, nodes, metrics |
| Platform / SRE | aggregated ClusterRoles (`aggregationRule`) |

**Pitfalls:** a ClusterRoleBinding where a RoleBinding would do (it covers future namespaces too) · broad `get secrets` · `create` on roles/bindings (privilege escalation) · forgetting that `pods/exec` and `pods/log` are separate resources · binding anything to the `default` ServiceAccount · wildcards outside break-glass roles.

## Cleanup

```bash
kubectl delete -f manifests/
```

## Check yourself

1. Which object grants access: the Role or the RoleBinding?
2. Can a RoleBinding reference a ClusterRole? What does that achieve?
3. Why is `create` on RBAC objects dangerous?
4. Which subject type does Kubernetes manage natively?
