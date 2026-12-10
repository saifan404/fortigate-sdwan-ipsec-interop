# Evidence still needed

Save each screenshot in `evidence/` with the exact file name below. Crop to the relevant pane, keep the hostname or prompt visible, and redact serial numbers, licence details and pre-shared keys before saving. Where the source is CLI output, also paste the text into the thread so it can go into the README as a code block.

| # | File | What it must show | How to capture | Done |
|---|---|---|---|---|
| 01 | `01-pnetlab-topology.png` | PNETLab canvas with all P3 nodes running | PNETLab lab view | ☐ |
| 02 | `02-fgt-tunnels-up.png` | Both tunnels up on FGT-BR | `get vpn ipsec tunnel summary` | ☐ |
| 03 | `03-pa-ike-ipsec-sa.png` | Matching IKE and IPsec SAs on PA-FW1 | `show vpn ike-sa`, `show vpn ipsec-sa` | ☐ |
| 04 | `04-sdwan-health-normal.png` | All members alive, both tunnels within SLA | `diagnose sys sdwan health-check` | ☐ |
| 05 | `05-sdwan-delay-steering.png` | Critical traffic moved off the delayed link | `diagnose sys sdwan service` during test A | ☐ |
| 06 | `06-sdwan-outage-failover.png` | ISP1 tunnel dead, traffic on ISP2 | `diagnose sys sdwan health-check` and `service` during test C | ☐ |
| 07 | `07-ping-during-outage.png` | Lost pings counted | Branch client `ping -D -O` output with Ctrl+C statistics | ☐ |
| 08 | `08-pa-traffic-log-vpn.png` | Branch traffic arriving in the vpn zone | Monitor > Logs > Traffic, filter `( zone.src eq vpn )` | ☐ |

## CLI output to paste back (text, not just screenshots)

- FortiGate: `get system status | grep Version` (version line only), `get vpn ipsec tunnel summary`, `diagnose vpn ike gateway list`, `diagnose sys sdwan health-check`, `diagnose sys sdwan service`
- Palo Alto: `show vpn ike-sa`, `show vpn ipsec-sa`, `show running tunnel flow all`, `show routing route destination 10.20.10.0/24`
- The three `test-<name>.log` ping files and the results table from [docs/runbook.md](docs/runbook.md)
- Any error you hit and how you fixed it, for [docs/troubleshooting.md](docs/troubleshooting.md)

## Sanitised config export

After the lab works, export both configs:

- FGT-BR: `show full-configuration` is long; `show` (non-default settings) is enough.
- PA-FW1: `set cli config-output-format set`, `configure`, `show`.

Hand them over. Keys (`ENC` strings), password hashes, certificates and serials are scrubbed before anything is committed.
