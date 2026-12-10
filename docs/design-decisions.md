# Design decisions

| Decision | Why |
|---|---|
| Route-based IPsec (tunnel interfaces) on both sides, not policy-based | SD-WAN can only steer across interfaces, and PAN-OS is route-based by design. Route-based also avoids proxy-ID matching, the most common FortiGate-to-Palo Alto failure. |
| Two tunnels, one per ISP, each pinned with a /32 route to its peer | Each tunnel has a fixed underlay path, so an ISP fault breaks exactly one tunnel and SD-WAN has a clean choice. Without the pin, IKE to the ISP1 peer could leave over ISP2. |
| Separate SD-WAN zones: `underlay` (ISPs) and `overlay` (tunnels) | Branch-to-HQ steering happens between tunnels, where the health check measures the whole path to HQ. Underlay health checks only prove the local ISP hop is alive. |
| Health check pings HQ-SRV-01 through the tunnels, not the ISP gateway | A probe to the ISP gateway misses faults further along the path. Probing the destination measures what users feel. |
| SLA thresholds: latency 150 ms, jitter 30 ms, loss 2% | Common starting values for interactive traffic. The 200 ms delay and 5% loss tests are chosen to break them clearly. |
| Probe every 500 ms, fail after 3 misses | Dead-link detection near 1.5 s on paper. The outage test measures the real figure, including PA-FW1's side. |
| One critical rule (SSH) in SLA mode, everything else load-balanced by source IP | Matches the playbook brief. SSH is easy to test by hand. ICMP gets its own SLA rule only so the ping tests are repeatable; on a real branch it would fall into the load-balanced default. |
| Static routes, not BGP over the tunnels | Two tunnels and one subnet each side do not need a routing protocol. Failover on the FortiGate comes from SD-WAN health checks and on PA-FW1 from tunnel monitoring, both faster than default BGP timers. BGP is the next step if more branches are added. |
| ECMP with symmetric return on PA-FW1 | Both tunnel routes are installed; the reply leaves on the tunnel the request arrived on. So FortiGate SD-WAN alone picks the path, and a steered session never comes back over the impaired ISP. |
| PAN-OS tunnel monitor with action fail-over | Takes a dead tunnel interface down so its ECMP route is withdrawn, instead of waiting for IKE DPD. |
| Blackhole route for 10.10.20.0/24 at distance 254 on FGT-BR | If both tunnels fail, HQ traffic is dropped instead of following the default route out of an ISP unencrypted. |
| IKEv2, AES-256, SHA-256, DH group 20, PFS on, AES-256-GCM for ESP | Strong, widely supported by both vendors, and avoids the IKEv1 aggressive-mode and DH group 2/5 defaults some older templates still carry. |
| Default IKE IDs (interface IP) on both sides | Both peers have static addresses, so explicit FQDN or user IDs add a mismatch risk for no gain. |
| Impairment box as a transparent bridge, outage as 100% loss | The FortiGate port stays up, so failover depends only on health checks, like a real upstream failure. Pulling a link would test link-down detection instead, which is easier. |
| Linux HQ server at 10.10.20.20, not P1's DC-01 | Windows drops inbound ping by default, and the DC should not be the probe target. |
| Only branch users to HQ servers: one FortiGate policy, one PA rule (plus the probe rule) | Least privilege in both directions. Nothing at HQ can start a session to the branch. |
