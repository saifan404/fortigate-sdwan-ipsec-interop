# Topology, addressing and tunnel parameters

Fictional company: **Acme Corp**. Branch (FortiGate) connects to HQ (Palo Alto, PA-FW1 from [paloalto-enterprise-edge-ha](https://github.com/saifan404/paloalto-enterprise-edge-ha)) over two route-based IPsec tunnels, one per ISP. All "internet" addresses are RFC 5737 documentation ranges, so no real public IP appears in this repo.

## Diagram

```mermaid
flowchart LR
    BC["Branch client<br/>10.20.10.10"] --- FGT["FGT-BR (FortiGate)<br/>port4 10.20.10.1"]
    FGT ---|"port2 (wan1)<br/>198.51.100.130"| IMP["IMPAIR-01<br/>Linux bridge + tc netem"]
    IMP ---|"198.51.100.128/26"| ISP1["ISP1 (IOSv)"]
    FGT ---|"port3 (wan2)<br/>203.0.113.66"| ISP2["ISP2 (IOSv)"]
    ISP1 ---|"198.51.100.0/26"| PA["PA-FW1 (HQ)<br/>e1/1 198.51.100.2"]
    ISP2 ---|"203.0.113.0/26"| PA2["PA-FW1 (HQ)<br/>e1/6 203.0.113.2"]
    PA ---|"e1/2.20"| HS["HQ-SRV-01 (Linux)<br/>10.10.20.20"]
    PA2 --- HS
    FGT <-. "tunnel 1 via ISP1: 10.255.10.0/30" .-> PA
    FGT <-. "tunnel 2 via ISP2: 10.255.11.0/30" .-> PA2
```

PA-FW1 is one firewall; it is drawn twice only to keep the two ISP paths readable.

## Addressing

| Device | Interface | IP / mask | Gateway | Purpose |
|---|---|---|---|---|
| FGT-BR | port1 | 192.168.100.41/24 | - | Lab management (PNETLab cloud) |
| FGT-BR | port2 (alias `wan1-isp1`) | 198.51.100.130/26 | 198.51.100.129 | ISP1 via the impairment box |
| FGT-BR | port3 (alias `wan2-isp2`) | 203.0.113.66/26 | 203.0.113.65 | ISP2 |
| FGT-BR | port4 (alias `lan`) | 10.20.10.1/24 | - | Branch LAN |
| FGT-BR | `to-hq-isp1` (IPsec) | 10.255.10.1/30 | - | Tunnel 1 |
| FGT-BR | `to-hq-isp2` (IPsec) | 10.255.11.1/30 | - | Tunnel 2 |
| Branch client (Linux) | eth0 | 10.20.10.10/24 | 10.20.10.1 | Test client |
| IMPAIR-01 (Ubuntu) | ens3 + ens4 in `br0` | no IP on the bridge | - | Transparent bridge between FGT port2 and ISP1 Gi0/2 |
| IMPAIR-01 | ens5 | 192.168.100.42/24 | - | Lab management (optional) |
| ISP1 (IOSv) | Gi0/0 | 198.51.100.1/26 | - | To PA-FW1 e1/1 (as in P1) |
| ISP1 (IOSv) | Gi0/1 | 198.51.100.65/26 | - | Internet host segment (as in P1) |
| ISP1 (IOSv) | Gi0/2 | 198.51.100.129/26 | - | To IMPAIR-01, then FGT port2 |
| ISP2 (IOSv) | Gi0/0 | 203.0.113.1/26 | - | To PA-FW1 e1/6 |
| ISP2 (IOSv) | Gi0/1 | 203.0.113.65/26 | - | To FGT port3 |
| PA-FW1 | ethernet1/1 (untrust) | 198.51.100.2/26 | 198.51.100.1 | ISP1 (as in P1) |
| PA-FW1 | ethernet1/6 (untrust) | 203.0.113.2/26 | 203.0.113.1 | ISP2 (new for P3) |
| PA-FW1 | ethernet1/2.20 (trust-servers) | 10.10.20.1/24 | - | HQ servers (as in P1) |
| PA-FW1 | tunnel.11 (vpn) | 10.255.10.2/30 | - | Tunnel 1 |
| PA-FW1 | tunnel.12 (vpn) | 10.255.11.2/30 | - | Tunnel 2 |
| HQ-SRV-01 (Linux) | eth0 | 10.10.20.20/24 | 10.10.20.1 | Probe target and test server (SSH, ICMP); P1 core switch Gi1/0, access VLAN 20 |

Notes:

- The playbook draws the HQ server as 10.10.20.10. That address is DC-01 in P1, and Windows blocks inbound ICMP by default, so P3 adds a small Linux server at 10.10.20.20 instead.
- ISP1 and ISP2 are not connected to each other. Each ISP only links a branch WAN to the matching HQ WAN, so a dead ISP really takes its tunnel down and nothing leaks across.
- PA-FW1 needs a sixth data interface (ethernet1/6) in PNETLab. P1's HA links (e1/4, e1/5) are left alone; shut PA-FW2 down for this lab to save RAM and FW1 stays active on its own.

## Tunnel parameter sheet

Both sides must match exactly. Values in **bold** are the ones most often mismatched between FortiOS and PAN-OS.

| Parameter | Tunnel 1 (ISP1) | Tunnel 2 (ISP2) |
|---|---|---|
| FortiGate phase 1 name | `to-hq-isp1` | `to-hq-isp2` |
| PAN-OS IKE gateway / IPsec tunnel | `GW-FGT-BR-ISP1` / `IPSEC-FGT-BR-ISP1` | `GW-FGT-BR-ISP2` / `IPSEC-FGT-BR-ISP2` |
| FortiGate local address (interface) | 198.51.100.130 (port2) | 203.0.113.66 (port3) |
| PAN-OS local address (interface) | 198.51.100.2 (ethernet1/1) | 203.0.113.2 (ethernet1/6) |
| **IKE version** | IKEv2 | IKEv2 |
| Authentication | Pre-shared key `<PSK-TUNNEL1>` (placeholder, never committed) | Pre-shared key `<PSK-TUNNEL2>` |
| **Local / remote IKE ID** | Default on both: the interface IP address | Same |
| **Phase 1 proposal** | DES, SHA-256 (PRF and integrity), lab-only, see below | Same |
| **Phase 1 DH group** | 14 (MODP-2048) | 14 |
| Phase 1 lifetime | 28800 s (8 h) | 28800 s |
| **Phase 2 proposal** | DES with SHA-256 integrity, lab-only | Same |
| **PFS** | On, DH group 14 | On, DH group 14 |
| Phase 2 lifetime | 3600 s (1 h) | 3600 s |
| **Traffic selectors / proxy IDs** | 0.0.0.0/0 to 0.0.0.0/0 (route-based, PAN-OS has no proxy IDs) | Same |
| NAT-T | Not needed (no NAT in the path); FortiOS `nattraversal enable` left on, harmless | Same |
| Dead peer detection | FortiGate DPD on-idle, 5 s; PAN-OS IKEv2 liveness check 5 s | Same |
| Tunnel interface IPs | FGT 10.255.10.1, PA 10.255.10.2 (/30) | FGT 10.255.11.1, PA 10.255.11.2 (/30) |
| PAN-OS tunnel monitor | Ping 10.255.10.1, profile `TM-FAILOVER` (2 s, threshold 3, action fail-over) | Ping 10.255.11.1 |

### Lab-only limitation: evaluation licence

The FortiGate runs FortiOS 6.4 on an evaluation licence, which allows **low-strength encryption only**. Both tunnels therefore use **DES** with SHA-256 and DH group 14. DES is broken and must never protect real traffic; it is used here only because the licence allows nothing stronger, and the same configs with AES-256 (for example `aes256-sha256` and `aes256gcm` on FortiOS, `aes-256-cbc` and `aes-256-gcm` on PAN-OS) are the production version.

Fortinet's later FortiOS 7.2+ permanent trial also caps a VM at three interfaces, three firewall policies and three routes. This design uses one policy and three routes, but six interfaces counting the two tunnels. If the image enforces an interface cap, fall back to a single tunnel over ISP1 and record that in the README.

## RAM budget (PNETLab host, 32 GB)

| Node | RAM |
|---|---|
| PA-FW1 | ~6.5 GB |
| FGT-BR | 2 GB |
| ISP1, ISP2 (IOSv) | 2 × 512 MB |
| Core switch from P1 (vIOS-L2) | 1 GB |
| IMPAIR-01, branch client, HQ-SRV-01 (Ubuntu server, no GUI) | 3 × 1 GB |
| **Total** | **~13.5 GB** (PA-FW2, DC-01 and CLIENT-01 from P1 stay off) |
