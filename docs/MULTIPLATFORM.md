# PVNetwork development build

The Flutter app in `universal` is the integration target. Older Android and sing-box packaging instructions describe separate builds. No separate VPN app should be installed for these tests.

Development build evidence for 7b15e15 is in [run 50542247415](https://github.com/DashSaman/PVNetwork-Client/actions/runs/50542247415). All requested platform builds passed. The API 35 emulator installed and launched the Android APK and ran three TUN start/stop cycles on the instrumentation build. Windows helper checks were repeated against the downloaded Windows package. Both Apple archives include the packet tunnel extension. These results do not authorize store distribution.

| Target | Integration in this branch | Verification still needed |
| --- | --- | --- |
| Android | VpnService with checkout-built Xray, OpenVPN through openvpn_flutter, Play Billing client | APK integrity, launch and native tests, permission denial, packet flow, disconnect, 16 KB pages and signing |
| Windows x64 | Pipe-controlled Xray and OpenVPN with Wintun, Windows RAS for SSTP, IKEv2 and L2TP/IPsec | Full desktop build, Wintun administrator requirement, credential dialog and route cleanup, device acceptance and signing |
| iOS | NETunnelProviderManager, shared OpenVPN and Xray packet tunnel including single-peer WireGuard, StoreKit | Provisioning, signed device traffic, memory limits and StoreKit tests |
| macOS | Sandboxed app, shared OpenVPN and Xray packet tunnel including single-peer WireGuard, StoreKit | Matching app and extension profiles, Keychain and routing tests |

The client distinguishes import support from engine availability. A positive capability check does not validate the credentials or measure actual traffic. Standalone PPP and PPTP are not offered. Windows RAS negotiates PPP where appropriate inside a protected tunnel. TUIC, Hysteria v1, unrestricted Xray JSON, Clash YAML and WireGuard links require additional engines or safe normalization. Do not silently downgrade transport security.

## Supported inputs for testing

- IKEv2 with a trusted server certificate and username/password EAP uses Android VpnManager on API 33+ with IPsec tunnels, or Apple Personal VPN with the allow-vpn entitlement. The app asks for credentials interactively. Confirm system configuration and credential cleanup after cancel, force quit and reconnect. Keep alternate networks and an isolated test account available.

- Xray covers VLESS including REALITY, VMess, Trojan, Shadowsocks and constrained Hysteria2. Android rejects cleartext endpoints and disabled certificate verification. WireGuard support accepts self-contained single-peer full-tunnel configurations with an IPv4 default route and optional IPv6. No hooks or external programs are executed.
- Use an inline CA, explicit server certificate checks and either an inline certificate/key or interactive credentials for OpenVPN. OpenVPN imports use an allowlist. Check compression and cryptographic policy with the operator before deploying.
- Windows packages the x64 OpenVPN 2.6.20 executable and libraries in a private subdirectory with Wintun. Its signed MSI is hash-checked and extracted without installation. Encrypted private keys are refused in this path. The offline test runs the packaged executable through the helper and requests its cipher list. It must exit without forwarding native output. Check driver access, socket routing, stop on parent exit and cleanup on a disposable machine before distribution.
- Enter `sstp://vpn.example.org`, `ikev2://vpn.example.org` or `l2tp-ipsec://vpn.example.org` on Windows. The connection name is randomized. Check for orphaned entries after forced process termination.
- HTTPS subscription links use explicit download and preview. Up to 256 links are accepted in plain text or Base64. Redirects and HTTP downloads are rejected. This is a snapshot, without scheduled refresh or automatic replacement.
- Personal imports work without a commercial account. A disclosure and affirmative choice precede profile loading, billing and engine probing.
- Settings persist navigation language, theme and the optional external latency probe. The probe defaults to off. On Xray, enabling it permits an HTTPS request to Google through the selected outbound at most once per 30 seconds. Local adapter checks do not start a VPN.

## Build and verification

Immediately before the Ruby host setup, run `python3 scripts/build_packet.py ios --out buildhost/ios/PVOpenVPN` or `python3 scripts/build_packet.py macos --out buildhost/macos/PVOpenVPN` on macOS. This builds the Go static library and its C header. The original bundle identifier remains stable. Only public packet-flow APIs are used. The pinned Xray system TUN source in a temporary dependency copy is replaced by `apple/packet_tun.go.in`, a bounded gVisor link. The module cache stays intact. The test-only target `python scripts/build_packet.py test` exercises both IP families with a loopback UDP responder. An unsigned build cannot prove routing on an Apple device.

Follow the pinned tool versions and checkout-matched native build in [Universal Validation](../.github/workflows/universal-release.yml). Use a fresh generated host for each Apple platform and run `ruby scripts/setup_ios.rb buildhost/ios` or `ruby scripts/setup_ios.rb buildhost/macos` before compiling. Check the embedded extension identifier, signing, matching versions and entitlements. CI outputs are development artifacts. Never install unsigned Apple artifacts as if they were store packages.

The separate Windows test uses `PV_WIN_BIN` pointing to the folder containing pvwin.exe and wintun.dll, plus `PV_FIXTURES` pointing to the eight files from `tool/export_xray_fixtures.dart`. Run `flutter test tool/windows_engine_test.dart`. The test validates these inputs plus WireGuard and Hysteria2 without starting an OS tunnel. Native Go tests include actual local VLESS bytes. Neither verifies device DNS, IPv6, fallback behavior or routing on an external network.

Before shipping, test consent and revocation, actual egress IP and DNS, dual-stack behavior, reconnection after network switching, startup cancellation, forced process termination, traffic accounting and cleanup with an authorized disposable endpoint. See the [Android device checklist](ANDROID_REAL_DEVICE_ACCEPTANCE_2026-10-27.md). Review the licenses and source obligations of OpenVPN, OpenVPNAdapter, Xray, Wintun and transitive dependencies before distributing a binary.

## Commercial contract

The gateway may issue an opaque private account code in the format `pv1_` plus 43 URL-safe base64 characters. This is a sign-in credential, never an entitlement. The app checks it using the Authorization Bearer header on `GET /v1/account`, expects authenticated=true and scopes storage to the exact HTTPS origin. It sends this header on receipt verification and on `POST /v1/purchases/windows/restore` with a productId. The server must determine ownership, storefront and purchase status from trusted records. Return the matching productId, active=true, verified=true, a single profile and future expiresAt in Unix seconds. The browser checkout receives only the product ID and needs independent authentication. Sign-out deletes the local account code while saved connections remain individually removable.

Set `PV_STORE_ORIGIN` with a build-time Dart define only for an operator-controlled HTTPS origin. Unconfigured builds keep sales off. These routes describe the required server, which is not included in this client.

- `GET /v1/catalog/markets.json` returns JSON such as `{"version":1,"markets":{"US":{"play":[],"apple":[],"windows":[]},"USA":{"apple":[]}}}`. List only approved product IDs. Keep two- and three-letter storefront codes synchronized. Prices come from the platform store.
- `POST /v1/purchases/verify` accepts store, productId, transactionId and receipt. The backend must authenticate the store receipt against its issuer, enforce market and product eligibility, prevent replay across accounts, handle expiration and revocation, and return a stable entitlement on restore. The client requires verified and active booleans, matching productId and a valid single profile before acknowledging delivery. Disable logging of receipt and profile bodies. Test cancellation, duplicate delivery, interrupted fulfillment, renewal, refund and restore in the store sandbox.
- Windows checkout uses the same HTTPS origin at `/checkout/<productId>`. The OS locale is only a display hint. The server must decide eligibility. Windows service delivery and purchase recovery need independent verification.

Store review requires a published privacy policy, disclosure, package identifiers and signing, appropriate organization accounts, review access, regional eligibility and any relevant local authorizations. Check [Apple VPN review requirements](https://developer.apple.com/app-store/review/guidelines/#vpn-apps) and [Google Play VPN policy](https://support.google.com/googleplay/android-developer/answer/12564964?hl=en) before submission.
