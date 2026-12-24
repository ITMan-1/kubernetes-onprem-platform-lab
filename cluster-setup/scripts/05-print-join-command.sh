#!/bin/bash
# 05 · Print the worker join command. Run on the control-plane node.
#      ./05-print-join-command.sh
# Then run the printed line with sudo on EACH worker node.
# Tokens expire after 24 h: re-run this script to get a fresh one.
set -euo pipefail
echo "Run this on every worker node:"
echo
echo "  sudo $(sudo kubeadm token create --print-join-command)"
echo
echo "Then check from the control plane:  kubectl get nodes -w"
