# AdminDesk Web Remote — Repository Audit

Audit target: `babakghafouri/Admindesk`, branch `feature/admindesk-web-remote`.

## Findings

The repository is a RustDesk-derived application, not a clean-room Rust project. The existing Rust media/transport engine and rendezvous/relay architecture are already present. The Flutter tree also contains browser-specific code:

- `flutter/lib/models/web_model.dart`
- `flutter/lib/web/bridge.dart`
- `flutter/lib/web/common.dart`
- `flutter/lib/web/texture_rgba_renderer.dart`
- Web-specific paths in `flutter/lib/common.dart` and `flutter/lib/main.dart`

The web bridge explicitly describes the browser as a controller and the controlled side as a native host. Several native operations intentionally throw `UnimplementedError` on web; that is expected for capabilities unavailable to a browser and must be mapped to clear disabled UI states rather than invoked.

The repository tree did not contain a tracked `flutter/web/` bootstrap directory at the audit point, despite the Flutter source containing web support and the patch script referring to web assets. A minimal Flutter web entry point and a CI build check have therefore been added on this branch. The first CI result is the gate that determines whether the current browser code compiles cleanly.

## Architecture decision

Use the existing AdminDesk/RustDesk native host, protocol, rendezvous and relay stack as the first transport. Do not replace it with TailRemote. TailRemote is optimized for LAN/Tailscale connectivity and its TailRTC engine is a host-only P2P engine; it does not supply the public relay/control-plane features required for an ISP support product.

The first delivery target is an attended browser controller:
1. Customer installs/runs the signed AdminDesk host.
2. Operator signs in to the AdminDesk web portal.
3. Operator requests a session for a customer device.
4. Customer sees and approves the request.
5. Browser joins through the configured rendezvous/relay service.
6. Customer can immediately terminate the session.

Unattended access, clipboard, file transfer, and recording remain disabled until authorization and audit behavior are verified end-to-end.

## Build and deployment added

- `flutter/web/index.html`: Flutter web bootstrap entry point.
- `.github/workflows/admindesk-web-build.yml`: build verification and artifact upload.
- `infra/remote-web/Dockerfile`: reproducible static web image.
- `infra/remote-web/nginx.conf`: static hosting, security headers, and fail-closed API/signaling paths.
- `infra/remote-web/compose.yaml`: local/reverse-proxy deployment service, bound to localhost by default.

The web container is only the static browser application. It is not a signaling server, TURN server, hbbs/hbbr deployment, or a complete customer portal. Those are separate services and must not be represented as operational until deployed and tested.

## Release blockers

- CI must pass for Flutter web.
- Verify that the JavaScript bridge and all required static assets are present in the release build.
- Confirm web controller login/authentication against the chosen AdminDesk service.
- Confirm the exact supported server protocol/version and browser limitations.
- Deploy and test hbbs/hbbr with browser-compatible WebSocket endpoints and TLS.
- Test direct P2P, TURN/relay, CGNAT, UDP-blocked networks, reconnect, expiry, consent and cross-tenant isolation.
- Complete security review and signed Windows host distribution.

## Important deployment note

The Compose service binds to `127.0.0.1:8088` by default. Put it behind the existing Admin98 reverse proxy and TLS termination. Do not expose the container directly to the public internet before authentication, CSP, API routing, and WebSocket origin policy are configured.
