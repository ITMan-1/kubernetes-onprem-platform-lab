# ADR-0005 · Install the previous Kubernetes minor

**Status:** accepted

## Context
Upgrading a cluster is a core administrator skill and a CKA domain. A cluster built on the newest release has nothing to upgrade to.

## Decision
`02-setup-kubetools.sh` detects the latest minor and installs **the one before it** (for example v1.35 while v1.36 is current), then holds the packages.

## Consequences
- The class can run a real `kubeadm upgrade plan/apply` on Day 4 or 5, control plane first, then each node with cordon/drain (lab 08).
- The installed version is still supported upstream (Kubernetes supports the three most recent minors).
