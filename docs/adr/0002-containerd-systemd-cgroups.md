# ADR-0002 · containerd with the systemd cgroup driver

**Status:** accepted

## Context
Kubernetes removed dockershim in v1.24. kubelet and the runtime must use the same cgroup driver; on systemd hosts that driver is `systemd`.

## Decision
Install **containerd** and **runc** from their official releases, set `SystemdCgroup = true`, and set `cgroupDriver: systemd` in the kubelet configuration.

## Consequences
- One cgroup manager on the node: no kubelet restarts under memory pressure caused by driver mismatch.
- `crictl` (not `docker`) is the node-level debugging tool; it is taught in the troubleshooting day.
- Latest releases are fetched at install time; pin versions in `01-setup-container.sh` for repeatable classrooms.
