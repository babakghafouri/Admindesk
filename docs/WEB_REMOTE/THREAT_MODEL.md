# AdminDesk Web Remote — Threat Model

## Assets
- Customer desktop and data
- Device identity/private key
- Operator identity and privileges
- Session tickets and signaling messages
- Clipboard and transferred files
- Tenant inventory and audit records

## Trust boundaries
1. Browser ↔ control API/signaling
2. Host Agent ↔ control API/signaling
3. Browser ↔ Host media/data channels (DTLS-SRTP / SCTP)
4. Control plane ↔ database/cache
5. AdminDesk tenant ↔ another tenant

## Principal threats and mitigations

| Threat | Required mitigation |
|---|---|
| Stolen join URL | Single-use, short TTL, session/origin/operator binding |
| Unauthorized unattended access | Off by default; local opt-in; local revoke; policy audit |
| Cross-tenant device access | Server-side tenant scoping on every query and signaling route |
| Malicious operator | MFA, RBAC, session notification, consent, audit |
| Replay/signaling injection | Authenticated signaling, nonce/ticket consumption, state machine |
| Malicious file transfer | Disabled in MVP; later quotas, scanning and explicit consent |
| DNS/network interception | TLS, certificate validation, DTLS-SRTP |
| Relay abuse / cost exhaustion | Authenticated TURN credentials, quotas, rate limits |
| Agent replacement/update attack | Signed releases, update signature verification, rollback protection |
| Silent persistence | Visible agent state, local uninstall/revoke, no hidden install |

## Privacy defaults
- No session recording.
- No capture when no session is active.
- No clipboard/file access until authorized.
- Minimal audit metadata and configurable retention.
- Clear local indicator and immediate disconnect control.
