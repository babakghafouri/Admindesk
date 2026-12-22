# AdminDesk Web Remote — Deployment Runbook

## Current deployable component

At this stage, only the static Flutter browser bundle is containerized. The API and signaling paths deliberately return HTTP 503. Do not route customer traffic to this service yet.

## Build and smoke-test the static app

From the repository root:

```bash
docker compose -f infra/remote-web/compose.yaml build
docker compose -f infra/remote-web/compose.yaml up -d
curl -fsS http://127.0.0.1:8088/ >/dev/null
docker compose -f infra/remote-web/compose.yaml ps
```

The service binds to localhost by default. Put it behind the existing Admin98 TLS reverse proxy only after the web build succeeds.

## Existing RustDesk-compatible server ports

The AdminDesk native protocol uses its existing rendezvous and relay services. For a dedicated deployment, review the server version's official port requirements before opening firewall rules. Typical RustDesk server deployments use:

| Port | Protocol | Purpose |
|---|---|---|
| 21115 | TCP | NAT type test |
| 21116 | TCP + UDP | ID/rendezvous and hole-punching |
| 21117 | TCP | Relay |
| 21118 | TCP | hbbs WebSocket |
| 21119 | TCP | hbbr WebSocket |

Do not assume these ports are available on the current Admin98 server; inspect running listeners and firewall rules first. Do not replace an existing hbbs/hbbr deployment or overwrite its key volume.

## Reverse-proxy requirements

- Serve the browser app over HTTPS.
- Preserve WebSocket Upgrade and Connection headers for the browser-compatible rendezvous/relay endpoints.
- Configure explicit upstreams to the existing AdminDesk hbbs/hbbr instances; do not proxy these paths to the static Nginx container.
- Set a strict allowed-origin list for the portal.
- Keep server private keys only on the server. Never inject them into Flutter assets, JavaScript, query strings, or browser local storage.
- Apply request size limits, connection limits and rate limits to WebSocket endpoints.
- Ensure proxy idle/read timeouts exceed the expected remote session lifetime and heartbeat cadence.
- Keep the static frontend bound to localhost until the reverse proxy is configured.

## Deployment prerequisites not yet satisfied

1. A successful CI artifact from `admindesk-web-build.yml`.
2. Confirmation that the Flutter browser build includes every required JavaScript bridge asset. The tracked Flutter Dart bridge contains JS interop calls; a successful compile alone does not prove that the browser transport runtime is present.
3. Authentication and one-time session authorization.
4. End-to-end test from a browser to a real Windows host through the chosen hbbs/hbbr deployment.
5. Tests for CGNAT, UDP-restricted networks, relay fallback, reconnect and session termination.

## Remote deployment status

No production host was modified by this change. The registered Admin98 desktop was offline during this work, so there was no authorized live shell session available for checking ports, deploying containers, or validating DNS/TLS. Deployment must remain pending rather than guessing server state.
