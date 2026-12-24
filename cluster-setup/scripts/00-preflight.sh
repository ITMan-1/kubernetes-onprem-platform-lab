#!/bin/bash
# 00 · Preflight checks. Run on EVERY node before installing anything.
# Read-only: it reports problems, it changes nothing.

ok()   { printf '  \033[32m✔\033[0m %s\n' "$1"; }
warn() { printf '  \033[33m!\033[0m %s\n' "$1"; FAIL=1; }
FAIL=0

echo "Preflight on $(hostname)"

grep -qi ubuntu /etc/os-release && ok "Ubuntu detected: $(. /etc/os-release; echo "$VERSION")" || warn "this lab is written for Ubuntu"

CPUS=$(nproc)
[ "$CPUS" -ge 2 ] && ok "$CPUS vCPU" || warn "kubeadm needs at least 2 vCPU (found $CPUS)"

MEM=$(awk '/MemTotal/ {print int($2/1024)}' /proc/meminfo)
[ "$MEM" -ge 1700 ] && ok "${MEM} MiB RAM" || warn "kubeadm needs about 2 GiB RAM (found ${MEM} MiB)"

[ -z "$(swapon --show 2>/dev/null)" ] && ok "swap is off" || warn "swap is on (02-setup-kubetools.sh turns it off)"

HN=$(hostname)
getent hosts "$HN" >/dev/null && ok "hostname $HN resolves" || warn "hostname $HN does not resolve: see config/hosts.example"

for p in 6443 2379 2380 10250 10257 10259; do
  ss -ltn 2>/dev/null | grep -q ":$p " && warn "port $p already in use" 
done
ok "port check done"

[ -f /sys/class/dmi/id/product_uuid ] && echo "  product_uuid: $(sudo cat /sys/class/dmi/id/product_uuid 2>/dev/null)  (must be unique per node)"
ip -brief link | awk '$1!="lo"{print "  MAC " $1 ": " $3 "  (must be unique per node)"}'

[ "$FAIL" -eq 0 ] && echo "Preflight passed." || { echo "Fix the warnings above, then re-run."; exit 1; }
