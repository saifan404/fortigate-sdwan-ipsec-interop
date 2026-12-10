# Design decisions

| Decision | Why |
|---|---|
| Route-based IPsec (tunnel interfaces) on both sides, not policy-based | SD-WAN can only steer across interfaces, and PAN-OS is route-based by design. Route-based also avoids proxy-ID matching, the most common FortiGate-to-Palo Alto failure. |
| Two tunnels, one per ISP, each pinned with a /32 route to its peer | Each tunnel has a fixed underlay path, so an ISP fault breaks exactly one tunnel and SD-WAN has a clean choice. Without the pin, IKE to the ISP1 peer could leave over ISP2. |
| SD-WAN members are the two tunnels only, not the WAN ports | Steering happens between tunnels, where the health check measures the whole path to HQ. FortiOS 6.4 static routes cannot target one SD-WAN zone (added in 7.0.1): `set sdwan enable` uses every member, so WAN ports as members could send HQ traffic out of an ISP unencrypted. |
| Health check pings HQ-SRV-01 through the tunnels, not the ISP gateway | A probe to the ISP gateway misses faults further along the path. Probing the destination measures what users feel. |
| SLA thresholds: latency 150 ms, jitter 30 ms, loss 2% | Common starting values for interactive traffic. The 200 ms delay and 5% loss tests are chosen to break them clearly. |
| Probe every 500 ms, fail after 3 misses | Dead-link detection near 1.5 s on paper. The outage test measures the real figure, including PA-FW1's side. |
| One critical rule (SSH) in SLA mode, everything else load-balanced by source IP | Matches the playbook brief. SSH is easy to test by hand. ICMP gets its own SLA rule only so the ping tests are repeatable; on a real branch it would fall into the load-balanced default. |
| Static routes, not BGP over the tunnels | Two tunnels and one subnet each side do not need a routing protocol. Failover on the FortiGate comes from SD-WAN health checks and on PA-FW1 from tunnel monitoring, both faster than default BGP timers. BGP is the next step if more branches are added. |
| ECMP with symmetric return on PA-FW1 | Both tunnel routes are installed; the reply leaves on the tunnel the request arrived on. So FortiGate SD-WAN alone picks the path, and a steered session never comes back over the impaired ISP. |
| PAN-OS tunnel monitor with action fail-over | Takes a dead tunnel interface down so its ECMP route is withdrawn, instead of waiting for IKE DPD. |
| No default route on FGT-BR, three routes in total | No internet breakout is in scope. Without a default route, HQ traffic with both tunnels down has nowhere to go and is dropped. Three routes also stays inside the evaluation licence limit. |
| IKEv2, SHA-256, DH group 14, PFS on; DES for encryption | The FortiGate evaluation licence allows low-strength encryption only, so DES is the strongest cipher both sides accept. Lab-only: production uses AES-256 (GCM for ESP) and DH group 19 or 20 with the same design. Group 14 is the floor both vendors still recommend. |
| Default IKE IDs (interface IP) on both sides | Both peers have static addresses, so explicit FQDN or user IDs add a mismatch risk for no gain. |
| Impairment box as a transparent bridge, outage as 100% loss | The FortiGate port stays up, so failover depends only on health checks, like a real upstream failure. Pulling a link would test link-down detection instead, which is easier. |
| Linux HQ server at 10.10.20.20, not P1's DC-01 | Windows drops inbound ping by default, and the DC should not be the probe target. |
| Only branch users to HQ servers: one FortiGate policy, one PA rule (plus the probe rule) | Least privilege in both directions. Nothing at HQ can start a session to the branch. |
