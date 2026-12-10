# FortiGate dual-ISP SD-WAN and multi-vendor IPsec to Palo Alto

[![CI](https://github.com/saifan404/fortigate-sdwan-ipsec-interop/actions/workflows/ci.yml/badge.svg)](https://github.com/saifan404/fortigate-sdwan-ipsec-interop/actions/workflows/ci.yml)

**Problem:** Acme's branch needs a VPN to HQ that survives an ISP failure or a degraded link, and the branch runs FortiGate while HQ runs Palo Alto.
**Built:** two route-based IKEv2 tunnels from a FortiGate branch to a Palo Alto HQ firewall, one per ISP, with SD-WAN health checks that steer critical traffic to the healthier tunnel and PAN-OS tunnel monitoring with ECMP symmetric return at HQ. A Linux netem box injects delay, loss and outage on demand.
**Result:** <measured value>-second failover on a full ISP1 outage; critical SSH and ICMP moved off a 200 ms-delayed link in <measured value> s. *(Lab in progress: results are filled in only from measured output.)*

**Skills and tools:** FortiGate (FortiOS 6.4) · SD-WAN · Performance SLA · Palo Alto NGFW (PAN-OS 11.1) · IPsec IKEv2 · Route-based VPN · ECMP · Multi-vendor interop · Linux tc netem · Cisco IOSv · PNETLab · GitHub Actions · ShellCheck · gitleaks

## Architecture

```mermaid
flowchart LR
    BC["Branch client<br/>10.20.10.10"] --- FGT["FGT-BR<br/>FortiGate"]
    FGT ---|"wan1"| IMP["IMPAIR-01<br/>tc netem"]
    IMP --- ISP1["ISP1<br/>198.51.100.0/24"]
    FGT ---|"wan2"| ISP2["ISP2<br/>203.0.113.0/24"]
    ISP1 --- PA["PA-FW1<br/>Palo Alto (HQ)"]
    ISP2 --- PA
    PA --- HS["HQ-SRV-01<br/>10.10.20.20"]
    FGT <-. "IPsec tunnel 1 (ISP1) + tunnel 2 (ISP2)" .-> PA
```

| Segment | Subnet | Notes |
|---|---|---|
| Branch LAN | 10.20.10.0/24 | FGT-BR port4 10.20.10.1 |
| HQ servers | 10.10.20.0/24 | PA-FW1 e1/2.20 10.10.20.1 (from [P1](https://github.com/saifan404/paloalto-enterprise-edge-ha)) |
| ISP1 | 198.51.100.0/26 (HQ), 198.51.100.128/26 (branch) | Branch side runs through the impairment bridge |
| ISP2 | 203.0.113.0/26 (HQ), 203.0.113.64/26 (branch) | |
| Tunnel 1 / tunnel 2 | 10.255.10.0/30 / 10.255.11.0/30 | FGT .1, PA .2 |

Full interface table, tunnel parameter sheet and RAM budget: [docs/topology.md](docs/topology.md).

## What I built

1. **Route-based IPsec, FortiOS to PAN-OS:** IKEv2 with SHA-256, DH group 14 and PFS (DES because of the evaluation licence, see below), 0.0.0.0/0 selectors so no proxy-ID matching ([fortigate.conf](configs/fortigate.conf), [paloalto-ipsec-set.txt](configs/paloalto-ipsec-set.txt)). Both sides are checked against one [parameter sheet](docs/topology.md#tunnel-parameter-sheet).
2. **SD-WAN on FGT-BR:** the two tunnels form the `overlay` zone; each tunnel is pinned to its own ISP with a /32 route. The `hq-server` performance SLA pings HQ-SRV-01 through both tunnels every 500 ms (latency 150 ms, jitter 30 ms, loss 2%).
3. **Steering:** SSH to HQ (the critical application) and test ICMP use tunnel 1 while it meets the SLA, else tunnel 2. Everything else is load-balanced by source IP.
4. **HQ side:** both tunnel routes in ECMP with symmetric return, so replies follow the tunnel FortiGate chose; tunnel monitoring takes a dead tunnel's route away.
5. **Least privilege:** one FortiGate policy and one PA rule allow branch users to HQ servers only (SSH, ping, HTTPS); nothing starts from HQ to the branch. The branch has no default route, so if both tunnels fail HQ traffic is dropped, never sent unencrypted.
6. **Impairment:** [scripts/impair.sh](scripts/impair.sh) adds 200 ms delay, 5% loss or a full outage on the ISP1 path with `tc netem`, keeping the link up so only health checks can notice.

Why each choice was made: [docs/design-decisions.md](docs/design-decisions.md).

## Verification

<!-- screenshot pending: evidence/02-fgt-tunnels-up.png (both tunnels up on FortiGate) -->
<!-- screenshot pending: evidence/03-pa-ike-ipsec-sa.png (matching SAs on Palo Alto) -->
<!-- screenshot pending: evidence/04-sdwan-health-normal.png (both links healthy) -->

Tunnel and SD-WAN output will be added here from the lab. See [EVIDENCE-TODO.md](EVIDENCE-TODO.md).

## Failover tests

Continuous ping from the branch client to HQ-SRV-01 (one per second), impairment applied on ISP1 for 60 s ([runbook](docs/runbook.md#5-failover-tests)).

| Test | Impairment | Lost pings | Failover time (s) | Link used during test |
|---|---|---|---|---|
| A. Delay | +200 ms | <measured> | <measured> | <measured> |
| B. Loss | 5% | <measured> | <measured> | <measured> |
| C. Outage | 100% loss | <measured> | <measured> | <measured> |

<!-- screenshot pending: evidence/05-sdwan-delay-steering.png -->
<!-- screenshot pending: evidence/06-sdwan-outage-failover.png -->
<!-- screenshot pending: evidence/07-ping-during-outage.png -->
<!-- screenshot pending: evidence/08-pa-traffic-log-vpn.png -->

## Troubleshooting

[docs/troubleshooting.md](docs/troubleshooting.md) covers the usual FortiGate-to-Palo Alto mismatches (proposals, PFS, proxy IDs, IKE IDs, NAT-T, asymmetric return) with the debug commands for each side. Issues hit during this build are added there as they happen.

## Security notes and production changes

- Pre-shared keys are placeholders here. In production use certificate authentication, or at least long random keys stored in a vault.
- **Lab-only cipher:** the FortiGate evaluation licence allows low-strength encryption only, so both tunnels use DES. DES is broken; production uses the same design with AES-256 ([details](docs/topology.md#lab-only-limitation-evaluation-licence)).
- Production would add BGP over the tunnels for more sites, a second HQ firewall (P1's HA pair), and logs from both firewalls to a SIEM (P6).

## Reproduce

1. Build the topology in [docs/topology.md](docs/topology.md); support configs in [configs/lab-support.txt](configs/lab-support.txt).
2. Follow [docs/runbook.md](docs/runbook.md): apply both configs, verify tunnels and SD-WAN, run the three tests.
3. Install the pre-commit hook before committing anything: `pip install pre-commit && pre-commit install` (runs gitleaks).

## Licence

[MIT](LICENSE)
