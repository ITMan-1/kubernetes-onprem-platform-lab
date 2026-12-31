#!/bin/bash
# Tests for the install scripts, without a cluster: curl, wget, sudo, kubectl and friends are
# replaced by small stand-ins that record what the scripts ask for. This proves the logic
# (which version, which URL, which error), not that a real node installs. Run: make test
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
SCRIPTS="$PWD/scripts"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
PASSED=0
FAILED=0

check() { # <description> <command...>
  if "${@:2}" >/dev/null 2>&1; then PASSED=$((PASSED + 1)); printf '  PASS %s\n' "$1"
  else FAILED=$((FAILED + 1)); printf '  FAIL %s\n' "$1"; fi
}
says() { grep -qF -- "$2" "$1"; }          # <file> <text>
never() { ! grep -qF -- "$2" "$1"; }       # <file> <text>

# --- stand-ins ----------------------------------------------------------------------------
BIN="$WORK/bin"; mkdir -p "$BIN"
LOG="$WORK/calls.log"
cat > "$BIN/curl" <<'STUB'
#!/bin/bash
echo "curl $*" >> "$CALLS_LOG"
url="${*: -1}"; out=""
while [ $# -gt 0 ]; do [ "$1" = "-o" ] && out=$2; shift; done
case "$GITHUB_API" in
  down)    exit 22 ;;
  limited) body='{"message":"API rate limit exceeded"}' ;;
  *)       case "$url" in
             */containerd/containerd/releases/latest)   body='{"tag_name":"v2.4.4"}' ;;
             */opencontainers/runc/releases/latest)     body='{"tag_name":"v1.6.1"}' ;;
             */kubernetes/kubernetes/releases/latest)   body='{"tag_name":"v1.38.0"}' ;;
             */projectcalico/calico/releases/latest)    body='{"tag_name":"v3.33.1"}' ;;
             *calico.yaml) body=$'            # - name: CALICO_IPV4POOL_CIDR\n            #   value: "192.168.0.0/16"' ;;
             *)            body='' ;;
           esac ;;
esac
if [ -n "$out" ]; then printf '%s\n' "$body" > "$out"; else printf '%s\n' "$body"; fi
STUB
cat > "$BIN/wget" <<'STUB'
#!/bin/bash
echo "wget $*" >> "$CALLS_LOG"
out=""; url="${*: -1}"
while [ $# -gt 0 ]; do [ "$1" = "-O" ] && out=$2; shift; done
[ "$DOWNLOADS" = "broken" ] && exit 8
echo data > "${out:-$(basename "$url")}"
STUB
cat > "$BIN/sudo" <<'STUB'
#!/bin/bash
echo "sudo $*" >> "$CALLS_LOG"
case "$1" in tee) cat > /dev/null ;; kubeadm) echo "kubeadm join 192.168.163.128:6443 --token x" ;; esac
exit 0
STUB
cat > "$BIN/hostnamectl" <<'STUB'
#!/bin/bash
echo "Operating System: Ubuntu 24.04.3 LTS"
STUB
for tool in containerd apt apt-get; do printf '#!/bin/bash\nexit 0\n' > "$BIN/$tool"; done
chmod +x "$BIN"/*
export CALLS_LOG="$LOG" GITHUB_API=up DOWNLOADS=ok

run() { # <script> [VAR=value...]  -> output in $WORK/out, exit code in $RC
  : > "$LOG"
  rm -rf "$WORK/cwd"; mkdir -p "$WORK/cwd"
  (cd "$WORK/cwd" && env PATH="$BIN:$PATH" CONTAINERD_VERSION='' RUNC_VERSION='' KUBERNETES_MINOR='' CALICO_VERSION='' \
     "${@:2}" bash "$SCRIPTS/$1") > "$WORK/out" 2>&1
  RC=$?
}

# --- lib.sh --------------------------------------------------------------------------------
echo "lib.sh: latest_release"
release() { (export PATH="$BIN:$PATH" GITHUB_API="$1"; source "$SCRIPTS/lib.sh"; latest_release "$2") 2>"$WORK/err"; }
check "returns the tag"                              test "$(release up containerd/containerd)" = "v2.4.4"
release limited containerd/containerd > "$WORK/tag"; RC=$?
check "rate limit: non-zero exit"                    test "$RC" -ne 0
check "rate limit: prints no version, not \"null\""  test ! -s "$WORK/tag"
check "rate limit: says what to do"                  says "$WORK/err" "inventory.env"
release down containerd/containerd > "$WORK/tag"; RC=$?
check "network down: non-zero exit, no version"      test "$RC" -ne 0 -a ! -s "$WORK/tag"

# --- 01 ------------------------------------------------------------------------------------
echo "01-setup-container.sh"
run 01-setup-container.sh
check "latest: installs containerd 2.4.4"            says "$LOG" "containerd/releases/download/v2.4.4/containerd-2.4.4-linux-"
check "latest: installs runc v1.6.1"                 says "$LOG" "runc/releases/download/v1.6.1/runc."
check "unit file comes from the installed release"   says "$LOG" "containerd/containerd/v2.4.4/containerd.service"
check "unit file never comes from the main branch"   never "$LOG" "containerd/main/containerd.service"
run 01-setup-container.sh CONTAINERD_VERSION=2.3.0 RUNC_VERSION=1.5.0
check "pinned: installs containerd 2.3.0"            says "$LOG" "download/v2.3.0/containerd-2.3.0-linux-"
check "pinned: installs runc v1.5.0"                 says "$LOG" "download/v1.5.0/runc."
check "pinned: does not call the GitHub API"         never "$LOG" "api.github.com"
run 01-setup-container.sh GITHUB_API=limited
check "rate limit: stops"                            test "$RC" -ne 0
check "rate limit: downloads nothing"                never "$LOG" "wget -O"
check "rate limit: never asks for version \"null\""  never "$LOG" "null"
run 01-setup-container.sh DOWNLOADS=broken
check "failed download: stops"                       test "$RC" -ne 0
check "failed download: installs nothing"            never "$LOG" "sudo tar"
check "failed download: leaves no partial file"      test -z "$(ls "$WORK/cwd")"

# --- 02 ------------------------------------------------------------------------------------
echo "02-setup-kubetools.sh"
run 02-setup-kubetools.sh
check "latest v1.38: installs the previous minor"    says "$WORK/out" "Installing Kubernetes v1.37"
check "uses the v1.37 package repository"            says "$LOG" "pkgs.k8s.io/core:/stable:/v1.37/deb/"
run 02-setup-kubetools.sh KUBERNETES_MINOR=v1.36
check "pinned: installs v1.36"                       says "$LOG" "pkgs.k8s.io/core:/stable:/v1.36/deb/"
check "pinned: does not call the GitHub API"         never "$LOG" "api.github.com"
run 02-setup-kubetools.sh KUBERNETES_MINOR=1.36.2
check "malformed minor: stops"                       test "$RC" -ne 0
check "malformed minor: adds no package repository"  never "$LOG" "pkgs.k8s.io"
run 02-setup-kubetools.sh GITHUB_API=limited
check "rate limit: stops"                            test "$RC" -ne 0
check "rate limit: adds no package repository"       never "$LOG" "pkgs.k8s.io"

echo "02: swap entries in /etc/fstab"
SWAP_SED=$(grep -o "sed -ri '[^']*' /etc/fstab" "$SCRIPTS/02-setup-kubetools.sh" | sed "s|^sed -ri '||; s|' /etc/fstab\$||")
cat > "$WORK/fstab" <<'FSTAB'
UUID=aaaa / ext4 defaults 0 1
/swap.img	none	swap	sw	0	0
UUID=bbbb none swap sw 0 0
/dev/mapper/vg-swap none swap sw 0 0
#/old.swap none swap sw 0 0
/srv/swapdata /data ext4 defaults 0 2
FSTAB
sed -ri "$SWAP_SED" "$WORK/fstab"; cp "$WORK/fstab" "$WORK/fstab.once"; sed -ri "$SWAP_SED" "$WORK/fstab"
check "swap file is commented"                       says "$WORK/fstab" "#/swap.img"
check "swap partition by UUID is commented"          says "$WORK/fstab" "#UUID=bbbb"
check "LVM swap is commented"                        says "$WORK/fstab" "#/dev/mapper/vg-swap"
check "other filesystems are untouched"              test "$(grep -c '^[^#]' "$WORK/fstab")" -eq 2
check "running twice changes nothing more"           cmp -s "$WORK/fstab" "$WORK/fstab.once"

# --- 04 ------------------------------------------------------------------------------------
echo "04-install-cni-calico.sh"
printf '#!/bin/bash\necho "kubectl $*" >> "$CALLS_LOG"\n' > "$BIN/kubectl"; chmod +x "$BIN/kubectl"
run 04-install-cni-calico.sh
check "latest: fetches the v3.33.1 manifest"         says "$LOG" "projectcalico/calico/v3.33.1/manifests/calico.yaml"
check "the IP pool is the Pod CIDR of the inventory" grep -q 'value: "10.244.0.0/16"' /tmp/calico.yaml
check "the IP pool variable is uncommented"          grep -q '^            - name: CALICO_IPV4POOL_CIDR' /tmp/calico.yaml
run 04-install-cni-calico.sh CALICO_VERSION=v3.32.0
check "pinned: fetches the v3.32.0 manifest"         says "$LOG" "projectcalico/calico/v3.32.0/manifests/calico.yaml"
run 04-install-cni-calico.sh GITHUB_API=limited
check "rate limit: stops before applying anything"   test "$RC" -ne 0 -a "$(grep -c 'kubectl apply' "$LOG")" -eq 0

# --- 08 ------------------------------------------------------------------------------------
echo "08-verify-cluster.sh"
cat > "$BIN/kubectl" <<'STUB'
#!/bin/bash
echo "kubectl $*" >> "$CALLS_LOG"
nodes="k8s-master k8s-worker1.it24.local k8s-worker2.it24.local"
[ "$NODES" = "one" ] && nodes="k8s-master"
case "$*" in
  "get nodes --no-headers -o custom-columns="*) printf '%s\n' $nodes ;;
  "get nodes --no-headers")                     for n in $nodes; do echo "$n Ready <none> 1d v1.37.2"; done ;;
  "get pods -n kube-system --no-headers")       echo "coredns-1 1/1 Running 0 1d" ;;
  *"get pods -l app=web -o jsonpath="*)         if [ "$NODES" = "one" ]; then printf '10.244.0.7 k8s-master'; else printf '10.244.1.7 k8s-worker1.it24.local'; fi ;;
  *"run probe-xnode "*)                         [ "$POD_NETWORK" = "broken" ] || echo "<title>Welcome to nginx!</title>" ;;
  "get storageclass nfs-client")                exit 1 ;;
esac
exit 0
STUB
chmod +x "$BIN/kubectl"
run 08-verify-cluster.sh
check "three nodes: the cluster is accepted"         test "$RC" -eq 0
check "the probe runs on another node than the Pod"  says "$LOG" '"nodeName":"k8s-master"'
check "the probe calls the Pod by its IP"            says "$LOG" "http://10.244.1.7"
check "the result names both nodes"                  says "$WORK/out" "Pod on k8s-master reached the Pod on k8s-worker1.it24.local"
run 08-verify-cluster.sh POD_NETWORK=broken
check "broken Pod network: the check fails"          says "$WORK/out" "no Pod-to-Pod traffic from k8s-master to k8s-worker1.it24.local"
check "broken Pod network: the cluster is refused"   test "$RC" -ne 0
run 08-verify-cluster.sh NODES=one
check "single node: the check is skipped, not faked" says "$WORK/out" "SKIP only one node"

echo
echo "$PASSED passed, $FAILED failed"
[ "$FAILED" -eq 0 ]
