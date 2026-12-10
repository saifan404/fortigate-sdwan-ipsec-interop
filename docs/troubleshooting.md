# Troubleshooting FortiGate to Palo Alto IPsec

Common mismatches and the commands that show them. The "Issues hit in this lab" section at the end is filled in from real problems during the build only.

## Debug commands

FortiGate:

```
diagnose debug reset
diagnose vpn ike log filter rem-addr4 198.51.100.2
diagnose debug application ike -1
diagnose debug console timestamp enable
diagnose debug enable
# reproduce, then stop:
diagnose debug disable
```

Also: `diagnose vpn ike gateway list`, `diagnose vpn tunnel list`, `get vpn ipsec tunnel details`, `diagnose vpn ike gateway clear name to-hq-isp1` (forces renegotiation).

Palo Alto:

```
show vpn ike-sa gateway GW-FGT-BR-ISP1
show vpn ipsec-sa tunnel IPSEC-FGT-BR-ISP1
test vpn ike-sa gateway GW-FGT-BR-ISP1
test vpn ipsec-sa tunnel IPSEC-FGT-BR-ISP1
less mp-log ikemgr.log
tail follow yes mp-log ikemgr.log
```

Also: Monitor > Logs > System, filter `( subtype eq vpn )`. `debug ike global on debug` adds detail; turn it off afterwards with `debug ike global on normal`.

## Mismatches

| Symptom | Likely cause | Where to look | Fix |
|---|---|---|---|
| Phase 1 never comes up; PA log `IKEv2 SA_INIT ... no suitable proposal` or FGT `no proposal chosen` | Encryption, hash/PRF or DH group differ | FGT `diagnose debug application ike -1`; PA `ikemgr.log` | Match the parameter sheet: DES, SHA-256, group 14 (lab); on an evaluation FortiGate, AES proposals are not available at all |
| Phase 1 up, phase 2 fails with `TS_UNACCEPTABLE` | Traffic selectors (proxy IDs) differ: FGT phase 2 has subnets set, PA has none or different ones | FGT `diagnose vpn tunnel list` (`src`/`dst` lines); PA tunnel > Proxy IDs | Route-based: 0.0.0.0/0 both ways on FGT and no proxy IDs on PA, or the exact same pair on both |
| Phase 2 fails with `NO_PROPOSAL_CHOSEN` after phase 1 is up | PFS on one side only, or PFS group differs | Both debug logs, CHILD_SA exchange | PFS on, group 14, on both |
| Phase 2 fails on GCM | PA IPsec profile has an authentication hash with AES-GCM, or FGT proposal is `aes256gcm` while PA is CBC | PA IPsec crypto profile | With AES-GCM, PAN-OS authentication must be `none` |
| `AUTHENTICATION_FAILED` | Pre-shared key differs, or IKE ID mismatch | FGT debug `peer ID`; PA `ikemgr.log` | Re-enter both keys; keep default IP-address IDs on both sides |
| PA logs `peer ID mismatch` | FGT `localid` set, or PA peer identification set | PA IKE gateway > Advanced; FGT `show vpn ipsec phase1-interface` | Clear both, or set the same type and value on both |
| Tunnel flaps every few minutes | Lifetimes or DPD differ greatly; one side rekeys while the other drops it | `diagnose vpn ike gateway list` (lifetimes); PA system log | 28800 s / 3600 s on both; DPD on-idle 5 s and liveness 5 s |
| IKE works but no ESP traffic; UDP 4500 seen | NAT-T kicked in because a NAT device sits in the path | Sniffer on FGT `diagnose sniffer packet port2 'udp port 500 or udp port 4500'` | Allow UDP 500, 4500 and ESP (protocol 50) through any NAT/firewall in the path |
| SAs up, ping fails one way | Route missing on one side, or a security rule/policy drops it | FGT `diagnose debug flow` (`trace` filter on 10.10.20.20); PA traffic log, `show routing route` | Add the route; check the PA rule `vpn-branch-to-hq-servers` sits above the cleanup rule |
| SAs up, PA drops replies after a steer | Return traffic leaves over the other tunnel (asymmetric); PA sees TCP out of state | PA `show counter global filter delta yes severity drop` | ECMP symmetric return on PA-FW1, as in this design |
| Tunnel monitor shows down while traffic works | FGT tunnel interface does not answer ping | FGT `show system interface to-hq-isp1` | `set allowaccess ping` on the tunnel interface |
| SD-WAN health check always dead on overlay members | PA rule `vpn-fgt-sla-probe` missing, or HQ-SRV-01 has no route back to 10.255.x.x | PA traffic log for 10.255.10.1; server `ip route` | Add the rule; server default gateway 10.10.20.1 |

## Issues hit in this lab

_To be filled in during the build: symptom, command used to diagnose it, root cause, fix._
