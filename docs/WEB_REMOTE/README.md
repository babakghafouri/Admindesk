# AdminDesk Web Remote

AdminDesk Web Remote is a browser-first remote-support product. The browser is the operator/viewer; a small native Host Agent runs on the customer's computer. It is not a browser-only remote desktop: browsers cannot capture/control another machine without a host-side agent and explicit OS permissions.

## Product goals

- Operator connects from a modern browser; no viewer application is required.
- Customer installs a signed, small Host Agent for Windows first, then Linux/macOS.
- Each device is enrolled to an AdminDesk tenant/account and has a stable device identity.
- Sessions are short-lived, explicitly authorized, auditable, and revocable.
- Works over public internet, including CGNAT, using direct ICE where possible and TURN relay when required.
- RustDesk remains available as a compatibility/fallback path until browser sessions pass production acceptance.

## Architecture decision

Use a modular control plane in Rust and a separately deployable media plane:

1. **Control API (Rust):** identity, enrollment, device inventory, operator RBAC, session lifecycle, one-time join tickets, audit events.
2. **Signaling (WebSocket):** authenticated SDP/ICE exchange; no long-lived shared device secrets in the browser.
3. **Host Agent:** native capture/input/clipboard/file-transfer adapter. TailRemote/TailRTC is an evaluated candidate, not an assumed drop-in SDK.
4. **Browser Viewer:** TypeScript/Web UI using WebRTC browser APIs; remote video, input, clipboard and file-transfer data channels.
5. **Connectivity:** STUN for discovery and TURN (UDP/TCP/TLS, including 443) for restrictive NAT/firewalls. Direct P2P is an optimization, never a requirement.
6. **Persistence:** PostgreSQL for tenants/devices/sessions/audit; Redis only if needed for ephemeral presence and signaling fan-out.
7. **Operations:** metrics, structured logs, rate limits, abuse controls, retention policy, backups and key rotation.

## TailRemote assessment

TailRemote is attractive for its tiny native host and browser viewer, but its upstream README describes a Tailscale/LAN-oriented, zero-relay P2P design. Its TailRTC component is a host-side C11 WebRTC engine, not a general-purpose WebRTC SDK: the TailRTC README explicitly lists no receive stack, no SFU and no TURN relay. It also enforces Tailscale address ranges in the C engine. Therefore:

- Do not embed TailRTC unchanged and claim public-internet/CGNAT support.
- First build a reproducible spike: compile host, identify/remove or configure transport restrictions only in a compliant fork, implement authenticated signaling, and prove standard-browser interop.
- Add a separately tested TURN path. TURN is required for reliable service to CGNAT customers.
- Keep a clean adapter interface so a different WebRTC engine or RustDesk relay can replace the media transport.

Upstream references:
- https://github.com/LewisOrton/tailremote
- https://github.com/LewisOrton/tailremote/tree/main/tailrtc
- https://github.com/LewisOrton/tailremote/blob/main/LICENSE

## Security requirements (release blockers)

- Explicit consent by default for attended support; unattended access is opt-in, separately enabled, and revocable locally.
- One-time, short-lived, audience-bound session tickets; no permanent passwords in URLs.
- Mutual device enrollment, signed agent updates, TLS for control/signaling, DTLS-SRTP for media.
- RBAC, tenant isolation, operator MFA, session notifications, visible local disconnect control.
- No silent recording. Recording, if added, requires explicit policy and consent.
- Clipboard/file transfer disabled by default until separately authorized; audit metadata without logging file contents.
- Rate limits, brute-force protection, replay protection, CSRF/origin checks, and audit trails.

## Initial milestones

### M0 — feasibility spike
- Build TailRemote host from pinned upstream commit.
- Verify browser video + input on Windows 10/11 and one Linux target.
- Verify the viewer works without installing a viewer app.
- Test direct connection and TURN relay under symmetric NAT/CGNAT and UDP-blocked networks.
- Produce measured binary size, CPU, bandwidth, latency, reconnect and compatibility reports.

### M1 — control plane
- Rust API, PostgreSQL schema, enrollment, presence, session tickets, audit events.
- WebSocket signaling with strict authorization and expiry.

### M2 — browser MVP
- Browser viewer with video, keyboard/mouse, local consent, disconnect.
- TURN fallback and observable connection diagnostics.

### M3 — support features
- Clipboard, file transfer, multi-monitor, remote reboot/reconnect, unattended access with local policy.
- Signed installers and auto-update.

### M4 — production
- Load test; tenant isolation/security review; backup/restore; observability; staged rollout.

## Acceptance criteria for the first usable release

- Operator opens AdminDesk in Chrome/Firefox/Edge and starts a session without installing a viewer.
- Customer agent displays a consent prompt and the customer can reject or terminate the session.
- Successful session over direct P2P and via TURN relay.
- Session cannot be joined after ticket expiry or from another tenant.
- Browser refresh/reconnect does not silently grant a new session.
- Audit records operator, device, start/end, transport path and consent outcome.
- Tested with CGNAT and UDP-blocked cases; failures are explicit and diagnosable.

## Scope boundary

This document creates the product and architecture baseline. It does not claim that a working server, TURN deployment, browser viewer, or CGNAT support already exists. Those require implementation and end-to-end testing.
