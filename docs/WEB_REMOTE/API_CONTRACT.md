# AdminDesk Web Remote — API Contract (v0)

This is the proposed contract for the first implementation. All endpoints require TLS. Authenticated operator endpoints require AdminDesk access token + MFA-backed session. Host endpoints use device credentials; browser access uses one-time session tickets only.

## REST

### POST /api/remote/v1/devices/enroll
Host enrollment. Accepts a one-time enrollment code and device public key. Returns a device ID and renewable device credential. Enrollment codes are single-use, short-lived and scoped to one tenant.

### POST /api/remote/v1/sessions
Create an attended session.
Request:
```json
{
  "device_id": "dev_...",
  "mode": "attended",
  "permissions": {
    "control": true,
    "clipboard": false,
    "file_transfer": false
  }
}
```
Response: session ID, expiry, consent state. Never return a reusable device secret.

### POST /api/remote/v1/sessions/{session_id}/join-ticket
Creates a single-use, short-lived browser ticket bound to the session, operator, origin and role. Ticket is delivered to the authenticated browser and must not be written to logs or analytics.

### POST /api/remote/v1/sessions/{session_id}/terminate
Operator termination. Host can independently terminate at any time.

### GET /api/remote/v1/devices
Tenant-scoped inventory and last-seen status.

### GET /api/remote/v1/sessions/{session_id}
Returns state and permitted capabilities, never media secrets.

## WebSocket signaling

`wss://<control-host>/api/remote/v1/signaling?ticket=<one-time-ticket>`

Messages are JSON envelopes with a strict schema and size limits:
- `offer` / `answer`: SDP payload
- `ice_candidate`: candidate + mid + m-line index
- `host_state`: consent, connected, disconnected, capability changes
- `viewer_state`: viewer ready, control requested, disconnect
- `heartbeat`: liveness

The signaling service validates that both endpoints belong to the same session and tenant. It rejects expired/replayed tickets, unexpected message types, oversized SDP/candidates, and messages after termination. The one-time ticket is consumed at WebSocket upgrade.

## Session states

`created -> waiting_for_host -> awaiting_consent -> negotiating -> active -> terminating -> ended`

Terminal states: `rejected`, `expired`, `failed`. Every transition is server-validated and audited.

## Data channels

Use separate channels and explicit capability negotiation:
- `input.v1`: keyboard/mouse events; enabled only after consent and control permission.
- `clipboard.v1`: disabled by default; text only in initial release.
- `file.v1`: deferred until authorization, quotas, malware scanning policy and audit design exist.

Do not trust client-supplied tenant/device/operator IDs. Derive identity from authenticated credentials and session state.
