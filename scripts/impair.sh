#!/usr/bin/env bash
# WAN impairment for IMPAIR-01, the Linux bridge between FGT-BR port2 and ISP1.
# Shapes traffic leaving towards ISP1 (branch-to-HQ direction) with tc netem.
# The bridge ports stay up in every mode, so FortiGate only learns about the
# problem from its SD-WAN health checks, as it would with a real ISP fault.
#
# Usage: sudo ./impair.sh delay|loss|outage|clear|status [interface]
#   delay   add 200 ms one-way delay
#   loss    drop 5% of packets
#   outage  drop 100% of packets (link up, nothing passes)
#   clear   remove all impairment
#   status  show the current qdisc
set -euo pipefail

IFACE="${2:-ens4}"   # bridge port facing ISP1

apply() {
  # replace works whether or not a qdisc is already there
  tc qdisc replace dev "$IFACE" root netem "$@"
  echo "$(date '+%F %T') $IFACE: netem $*"
}

case "${1:-}" in
  delay)  apply delay 200ms ;;
  loss)   apply loss 5% ;;
  outage) apply loss 100% ;;
  clear)
    tc qdisc del dev "$IFACE" root 2>/dev/null || true
    echo "$(date '+%F %T') $IFACE: impairment cleared"
    ;;
  status) tc qdisc show dev "$IFACE" ;;
  *)
    echo "usage: sudo $0 delay|loss|outage|clear|status [interface]" >&2
    exit 2
    ;;
esac
