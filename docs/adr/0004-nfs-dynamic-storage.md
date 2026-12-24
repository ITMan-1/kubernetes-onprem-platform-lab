# ADR-0004 · NFS with dynamic provisioning for lab storage

**Status:** accepted

## Context
StatefulSets, PVC exercises and multi-replica Deployments need shared, persistent storage on-prem, with no cloud disks and minimal hardware.

## Decision
One **NFS server VM** exporting `/srv/nfs/k8s` to the node subnet, consumed two ways:
1. a **static PV** to teach the PV → PVC binding,
2. the **nfs-subdir-external-provisioner** (Helm) behind a default `nfs-client` StorageClass for dynamic claims.

## Consequences
- `ReadWriteMany` works across nodes, so replicas can share data.
- NFS is a single point of failure and does not enforce quotas: acceptable for a lab, not for production, where a CSI driver backed by resilient storage (Ceph/ODF, a SAN or a cloud disk) replaces it.
- `0777` and `no_root_squash` are lab conveniences, documented as such.
