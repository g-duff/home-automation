#!/usr/bin/env bash
# Form, show or restore the Thread network on the OTBR pod.
#
# Usage:
#   ./network-setup.sh          form a new network (does nothing if one is running)
#   ./network-setup.sh show     print the active dataset hex, for your password manager
#   ./network-setup.sh restore  re-apply a saved dataset hex (asks for it, hidden)
#
# The dataset holds the network key. Never commit it, never paste it into a chat,
# and don't redirect `show` into a file inside this repo.
#
# Needs kubectl access to the cluster. Override the defaults if needed:
#   NAMESPACE=home-automation WAIT_SECONDS=60 ./network-setup.sh

set -euo pipefail

NAMESPACE="${NAMESPACE:-home-automation}"
WAIT_SECONDS="${WAIT_SECONDS:-60}"

# Run an ot-ctl command in the OTBR pod. Output has the carriage returns removed.
ot() {
  kubectl -n "$NAMESPACE" exec deploy/otbr -c otbr -- ot-ctl "$@" | tr -d '\r'
}

# First line of `ot-ctl state`: disabled, detached, child, router or leader.
thread_state() {
  ot state | sed -n 1p
}

# True if the pod already holds an active dataset. The key is read into a
# variable and never printed.
has_dataset() {
  local out
  out="$(ot dataset active)"
  grep -q 'Network Key' <<<"$out"
}

wait_for_pod() {
  kubectl -n "$NAMESPACE" wait --for=condition=available deploy/otbr --timeout=120s >/dev/null
}

start_thread() {
  ot ifconfig up >/dev/null
  ot thread start >/dev/null
  echo "Waiting up to ${WAIT_SECONDS}s for the network to come up..."
  local elapsed=0 current
  while [ "$elapsed" -lt "$WAIT_SECONDS" ]; do
    current="$(thread_state)"
    case "$current" in
      leader | router | child)
        echo "Thread is up. State: $current"
        return 0
        ;;
    esac
    sleep 3
    elapsed=$((elapsed + 3))
  done
  echo "Still not up after ${WAIT_SECONDS}s (state: $(thread_state)). Check the pod log." >&2
  return 1
}

cmd_form() {
  wait_for_pod
  local current
  current="$(thread_state)"
  if [ "$current" != "disabled" ]; then
    echo "A Thread network is already running (state: $current). Nothing to do."
    return 0
  fi
  if has_dataset; then
    echo "Found a saved dataset on the volume. Starting Thread with it."
  else
    echo "Creating a new Thread network."
    ot dataset init new >/dev/null
    ot dataset commit active >/dev/null
  fi
  start_thread
  echo "Now save the dataset with: ./network-setup.sh show"
}

cmd_show() {
  wait_for_pod
  if ! has_dataset; then
    echo "No dataset yet. Run ./network-setup.sh first." >&2
    return 1
  fi
  echo "Secret: this is the network key. Store it in your password manager." >&2
  ot dataset active -x | sed -n 1p
}

cmd_restore() {
  wait_for_pod
  if has_dataset; then
    echo "A dataset already exists on the volume. Not overwriting it." >&2
    return 1
  fi
  local hex
  read -rsp "Dataset hex: " hex
  echo
  if ! [[ "$hex" =~ ^[0-9a-fA-F]+$ ]]; then
    echo "That doesn't look like a hex dataset." >&2
    return 1
  fi
  ot dataset set active "$hex" >/dev/null
  start_thread
}

case "${1:-form}" in
  form) cmd_form ;;
  show) cmd_show ;;
  restore) cmd_restore ;;
  *)
    echo "Usage: $0 [form|show|restore]" >&2
    exit 2
    ;;
esac
