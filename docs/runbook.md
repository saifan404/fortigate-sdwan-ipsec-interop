# Runbook: build, verify and failover tests

Evidence file names refer to [EVIDENCE-TODO.md](../EVIDENCE-TODO.md). Record every number from real output only.

## 1. Build

1. In PNETLab, add the nodes and links from [topology.md](topology.md). Give PA-FW1 at least six data interfaces so ethernet1/6 exists. Power off PA-FW2, DC-01 and CLIENT-01 from P1.
2. Configure ISP1 Gi0/2, ISP2, the switch port, IMPAIR-01 and both Linux hosts from [configs/lab-support.txt](../configs/lab-support.txt). Copy [scripts/impair.sh](../scripts/impair.sh) to IMPAIR-01 and `chmod +x` it.
3. Pick two strong pre-shared keys (for example `openssl rand -base64 24`). Keep them in your password manager only.
4. PA-FW1: in configure mode, paste [configs/paloalto-ipsec-set.txt](../configs/paloalto-ipsec-set.txt) with the real keys in place of the placeholders, then `commit`. Enabling ECMP restarts the virtual router, so expect a brief routing blip on PA-FW1.
5. FGT-BR: paste [configs/fortigate.conf](../configs/fortigate.conf) section by section with the real keys. If the CLI complains about the `#` comment lines, paste a copy stripped with `grep -v '^ *#' fortigate.conf`.
6. Screenshot the running PNETLab canvas: `01-pnetlab-topology.png`.

## 2. Verify the underlay

| From | Command | Expect |
|---|---|---|
| FGT-BR | `execute ping-options source 198.51.100.130` then `execute ping 198.51.100.2` | Replies via ISP1 |
| FGT-BR | `execute ping-options source 203.0.113.66` then `execute ping 203.0.113.2` | Replies via ISP2 |
| PA-FW1 | `ping source 203.0.113.2 host 203.0.113.66` | Replies via ISP2 |

## 3. Verify the tunnels

FortiGate:

```
get vpn ipsec tunnel summary
diagnose vpn ike gateway list
diagnose vpn tunnel list name to-hq-isp1
```

Both tunnels show `selectors(total,up): 1/1`. Screenshot: `02-fgt-tunnels-up.png`.

Palo Alto:

```
show vpn ike-sa
show vpn ipsec-sa
show vpn flow
show running tunnel flow all
```

Both gateways show an IKEv2 SA, both tunnels an active IPsec SA with `des` / `sha256`, and tunnel monitor `up`. Screenshot: `03-pa-ike-ipsec-sa.png`.

Check the negotiated values on each side against the parameter sheet in [topology.md](topology.md) and paste both outputs into the thread.

## 4. Verify SD-WAN

```
diagnose sys sdwan health-check
diagnose sys sdwan service
diagnose sys sdwan member
get router info routing-table all
```

Expect all four members alive, `hq-server` within SLA on both tunnels, and rules `ssh-critical` and `icmp-test` selecting `to-hq-isp1` first. Screenshot: `04-sdwan-health-normal.png`.

## 5. Failover tests

Run each test the same way:

1. On the branch client start a timestamped continuous ping that prints misses:

   ```
   ping -D -O -i 1 10.10.20.20 | tee test-<name>.log
   ```

2. Optional second check: keep an SSH session open from the branch client to HQ-SRV-01 (`ssh user@10.10.20.20`) and note whether it survives.
3. On FGT-BR, watch which tunnel carries the traffic:

   ```
   diagnose sys sdwan service 2
   diagnose sniffer packet any 'icmp and host 10.10.20.20' 4 0 l
   ```

4. On IMPAIR-01 apply the impairment, wait 60 s, then clear it:

   ```
   sudo ./impair.sh <delay|loss|outage>
   sudo ./impair.sh clear
   ```

5. Stop the ping with Ctrl+C. Count lost replies with `grep -c 'no answer yet' test-<name>.log`; at one ping per second that is the outage in seconds.
6. On PA-FW1, confirm return traffic followed: `show running tunnel flow all`, `show routing route destination 10.20.10.0/24`, and Monitor > Logs > Traffic filtered on `( zone.src eq vpn )`.

| Test | Impairment | Expected behaviour (to be confirmed) | Evidence |
|---|---|---|---|
| A. Delay | `impair.sh delay` (+200 ms on ISP1) | `hq-server` latency on `to-hq-isp1` exceeds 150 ms; `ssh-critical` and `icmp-test` move to `to-hq-isp2`; ping RTT returns to normal | `05-sdwan-delay-steering.png` |
| B. Loss | `impair.sh loss` (5% on ISP1) | Packet loss on `to-hq-isp1` exceeds 2%; same steering as test A | thread notes |
| C. Outage | `impair.sh outage` (100% loss on ISP1) | `to-hq-isp1` marked dead after 3 missed probes; PA tunnel monitor takes tunnel.11 down; traffic on `to-hq-isp2` | `06-sdwan-outage-failover.png`, `07-ping-during-outage.png`, `08-pa-traffic-log-vpn.png` |

Record the results here and in the README:

| Test | Lost pings | Failover time (s) | Link carrying traffic during test | Back on ISP1 after clear (s) |
|---|---|---|---|---|
| A. Delay | <measured> | <measured> | <measured> | <measured> |
| B. Loss | <measured> | <measured> | <measured> | <measured> |
| C. Outage | <measured> | <measured> | <measured> | <measured> |

## 6. Roll back

- FGT-BR: `config system sdwan` > `set status disable` removes SD-WAN steering (delete the rules and routes that reference it first).
- PA-FW1: `load config version <n>` to the pre-P3 version, or delete the objects in this file, then commit. Disabling ECMP restarts the virtual router again.
