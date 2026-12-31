# PVNetwork Project State

PVNetwork version: `0.8.3-dev`
Integration branch: `feat/stage0-reliability-20261027` (draft PR #1)
Last updated: 2027-01-01 (+03:30)

## Current engineering handoff

Build 39 fixes Android login reuse after permission and network failures, classifies delayed authentication errors without exposing native logs, and reuses an identical OpenVPN file when reimporting. A new file is selected only when idle. Settings and licenses now share a tested build label. Xray measures only the HTTPS request after connection setup. The emulator debug target checks encrypted persistence across two separate processes with a synthetic session. The previous 18d62ac passed all seven jobs in run 53030670744. Physical devices and live provider egress remain separate checks.

Build 38 accepts the specific OpenVPN DNS compatibility hint from panel exports. Saved OpenVPN logins are optional, stored after a successful handshake, tied to the configuration and removable from the server menu. Certificate-only profiles skip the login prompt. Manual non-Xray tests reuse one HTTP client and time the request after connection setup. Local analysis and two rounds of 188 tests passed. The prior build 37 at 3dabc6c passed all seven jobs in run 52959137057. Keep device egress and publication checks separate.

Build 37 supersedes build 36. Repeated local traffic tests found Trojan over XHTTP rejected the additional TCP mux layer. The client now leaves XHTTP multiplexing to the transport. Dart construction checks cover desktop, Android and Apple and the ninth encrypted peer fixture checks request and response twice. Run 52958424237 at c67cf93 was an intermediate simulator build. Use the next revision for the combined verification.

Run 52956176731 at 66506852 built the unsigned iPhone device app but failed linking its separate generic simulator extension in job 163957610209. The next run verifies both simulator slices and all nine packet exports before launching twice. See [known issues](KNOWN_ISSUES.md). Two launch checks each on Windows and macOS and two rounds of the eight encrypted loopbacks on Linux, Windows and macOS passed. These are independent of the signed device gates.

Build 36 uses the original PRIVATE NETWORK artwork from the official bot in the UI, Android adaptive and legacy launchers, Windows ICO and Apple catalogs. The provided reference copy is 320 square. The full master checksum remains a separate publication check. Android can replace an unfamiliar configuration extension with a MIME-derived suffix. Configuration import now detects bounded document content and shares the clipboard and QR import path. HTTPS subscriptions still require preview and approval. Custom domain and network routes apply to Xray on reconnect, with DNS and VPN exceptions first, excluding WireGuard. Quality tests use HTTPS, require a connected session and never imply verified egress. Added encrypted peer exchanges on hosted machines and separate application launch checks. Build 35 at 7c18246 passed all seven jobs in run 52887373519.

Build 35 bundles the glyphs required by the eight translated interfaces. Earlier headless screenshots exposed blank buttons when platform font fallback was unavailable. The UI now declares explicit fallback for action and list styles. Bundled subsets and attribution are in universal/lib/assets/locales. Confirm both Connect and Disconnect visually in addition to the widget tests. Earlier build 34 artifacts are superseded.

Build 34 adds German, Turkish and Japanese, the three separate Telegram contact actions in direct builds, full-tunnel WireGuard links, and TLS-protected HTTPS CONNECT and SOCKS5 TCP proxies. The device language and the region for direct traffic stay independent. The superseded [build 33 run](https://github.com/DashSaman/PVNetwork-Client/actions/runs/52884714680) is not release evidence for build 34. Local protocol peers verified two independent rounds for each of the two new proxy types.

[Run 52882283658](https://github.com/DashSaman/PVNetwork-Client/actions/runs/52882283658) at 4bd94ab completed all seven jobs including the extension version checks. Build 33 adds Persian, English, Arabic, Russian and Simplified Chinese, a larger primary action, and a manual country selector for Xray routing. See [interface and routing](UI_DESIGN.md) and [distribution channels](MOBILE_PPP_AND_SALES.md). The language choice never enables direct routing. Verify fresh binaries before relying on these changes.

## Prior build history

The [next macOS build](https://github.com/DashSaman/PVNetwork-Client/actions/runs/52881485152/job/163711108386) passed both PPP loopback rounds and all three Swift/Go cycles. Its archive failed our independent extension version comparison. Both Apple hosts now derive versions from the copied Flutter manifest and check the compiled app and extension plists before upload. Use only a later matched archive.

Android job 163710163543 also hit the staging error at 4ebba82. The next revision must rebuild the AAR before the emulator test can run.

The [first build 32 run](https://github.com/DashSaman/PVNetwork-Client/actions/runs/52881041554) failed to stage the TUN bridge in a read-only copy of the Go module directory on macOS and iOS. The follow-up fixes permissions in the disposable build copy only. Local Android ARM64, test instrumentation compilation, two PPP loopback rounds, the separate packet bridge and three rounds of 126 Flutter tests passed.

Build 32 restores the project gold and black Android mark and aligns the illustration, controls and navigation with it. [PPP setup and purchase channels](MOBILE_PPP_AND_SALES.md) describes the two PPP transports on Android and Apple. Windows retains native RAS. Telegram is opt-in for direct builds, with a publisher-selected destination. Store builds default to store billing.

The previous run [52877205251](https://github.com/DashSaman/PVNetwork-Client/actions/runs/52877205251) at 9a85fd6 built Android, iOS and Windows. The second local emulator probe timed out in [job 163702140337](https://github.com/DashSaman/PVNetwork-Client/actions/runs/52877205251/job/163702140337). The macOS job was cancelled. Do not distribute those artifacts as this version.

The 0.4.0+31 redesign combines account and plan controls in one tab. The main action changes with the actual controller state. On large-text or short layouts the illustration yields to the action. The 13 additional accessibility and navigation tests use a stub tunnel, five window sizes, two directions, large text, tap-target, contrast and labeling checks. See [design sources](UI_DESIGN.md). Check the PR run for each revision before distributing its files.

The previous run [52872401352](https://github.com/DashSaman/PVNetwork-Client/actions/runs/52872401352) passed all seven jobs at b7e00e4. The entries below describe prior builds.

After the dialog fix, Dart analysis reported no issues and each of three consecutive Flutter runs passed all 102 tests. The earlier Windows job 163676665184 launched the app successfully twice on 2ba3950. Recheck the latest workflow for the final artifacts.

The manual import, subscription and credentials forms now let Flutter manage the text fields for the full dismissal transition. Manual and URL import ignore repeated submissions while busy. An async response cannot dismiss an unrelated route. Local shell navigation passed in English and Persian at widths of 320, 390, 768, 980 and 1440 logical pixels with synthetic profiles.

The first Apple packet-engine run [52868909892](https://github.com/DashSaman/PVNetwork-Client/actions/runs/52868909892) on e8421ee passed all seven jobs. This predates the IKEv2 and store changes below. Check the latest PR run for their exact build evidence.

The client uses system IKEv2/EAP where supported, in addition to the packet tunnel and OpenVPN. Enter a bare server hostname as `ikev2://vpn.example.org`. Android needs API 33 and IPsec tunnel support. Apple needs both Personal VPN and the existing Network Extension capability. Sales require an operator-controlled HTTPS origin and a private account code. Disabled by default. Local validation passed 99 Flutter tests on three runs, two native interoperability runs and a local HTTPS session and restore fixture. System provisioning, actual paid orders, store distribution and real traffic remain unverified.

Run 50544169554 at 6cd254b passed all seven checks, including the emulator TCP response. The new Apple binding uses NEPacketTunnelFlow with the pinned core through a bounded gVisor channel. The Go packet-flow test passed repeated IPv4 and IPv6 UDP exchanges and three teardown cycles per run on Windows. The Flutter suite now exercises Apple availability, rejection, ownership and recovery. Confirm Xcode archive integrity, signed device paths, consent, real egress, DNS, IPv6 and purchases separately. The following entries are historical.

[Run 50542247415](https://github.com/DashSaman/PVNetwork-Client/actions/runs/50542247415) at 7b15e15 passed all seven jobs, including API 35 APK installation/launch and three native TUN cycles in the instrumentation build. The old parser failure reproduced with the unnamed input. The next test-only change uses a separate shell UID with an emulator-local TCP challenge and response. The listener binds to loopback. A single TEST-NET destination maps to this listener and other traffic is blocked. The new instrumentation package compiled locally. Only a passing emulator run proves the packet check. No real external VPN was contacted.

Run 50540217435 at 8298e93 produced working build artifacts for all requested targets. The unsigned iOS and macOS archives each contain a matching OpenVPN extension. Windows packaged both native helpers. The API 35 emulator installed and launched the Android APK, then the separate instrumentation build timed out on the first TUN start (job 155950478165). The Android parser now receives an explicit TUN name. Confirm the comparative diagnostic and all three lifecycle cycles on CI before marking this fixed. Sales, device testing, publisher signing and public distribution remain open.

The Windows x64 package with embedded OpenVPN was uploaded as artifact 17330244259 in run 50539222112. The macOS extension reported missing SCNetworkReachability references in the same run. The follow-up links the missing frameworks and builds Apple and Windows icons from the product's existing vector painter. The local packaging test decoded all generated icon sizes. Verify both Apple builds and the Android emulator separately on the new revision.

Run 50539222112 on 77e126a progressed beyond Apple product naming. Xcode reported missing system framework symbols during iOS linking. The follow-up explicitly links frameworks in the extension. Locally the Android debug APK and instrumentation APK built in 225 tasks under the expected Flutter output folder. No device traffic result is implied.

Follow-up local candidate passed 87 Flutter tests and both Windows helper tests. Windows artifacts uploaded on the preceding commit do not include the new OpenVPN runtime. Theme and navigation language preferences are persisted. Periodic HTTPS latency checks are opt-in. The local APK is a test build using debug signing.

PR run 50538173686 on 3c4b3ed passed the pinned core contract and Linux build. iOS and macOS failed due to an unnamed extension product. See KNOWN_ISSUES.md. A local ARM64 development APK was built with version 0.3.0+30, its v2 signature verified, the two VPN services and native engines were present and all ten native libraries had LOAD alignment of at least 16 KiB. Physical-device checks remain open. The next revision sets explicit Apple product names and adds the Windows OpenVPN runtime.

Universal run [40894658616](https://github.com/DashSaman/PVNetwork-Client/actions/runs/40894658616) failed in Android job 123521482165 at 89423099e6c8d4c234349304ace109e54f6fe874 after Gradle completed. See the failed step and new path check in KNOWN_ISSUES.md. The previous core-only run 35175954590 was for an older revision.

The local candidate passed Dart analysis, 84 Flutter tests, the separate Windows engine test, Go package tests and a VLESS loopback transfer. The Android arm64 native library was built. No production signing, device acceptance, live payment or store submission is represented by those results. Check the latest PR run and [current matrix](MULTIPLATFORM.md) before continuing. Older checkpoints follow.

## Last verified state
- `xray-mobile-ci.yml` green at `87f82af` (run 31756228916): first-party gomobile AAR builds with pinned Xray-core.
- `v0.2.0-alpha.1` remains a UI/import foundation only and must never be presented as a usable VPN client.
- Universal Flutter pipeline (`universal-release.yml`) validates `flutter analyze`, `flutter test`, and packages dev builds for Android/Windows/Linux/macOS/unsigned iOS on every `universal/**` push.

## Current milestone
First real tunnel engine end-to-end: core wrapper -> config generation -> adapter -> host wiring -> on-device verification (Phase D in `AGENTS.md`).

## Last completed work (this iteration)
1. `PVProfile` v2 schema with transport/security/dnsPolicy/routingPolicy/engineRequirements/secretRefs; v1 documents stay readable.
2. `ProfileDetector` fills v2 fields; each profile declares its required engine; unsupported families (Hysteria/Hysteria2/TUIC/WireGuard/OpenVPN/Mihomo) map to future adapters instead of Xray.
3. `SecretStore` indirection (secure-storage backend + `$ref{field}` placeholder resolution) wired through `ProfileRepository`.
4. `XrayConfigBuilder` completed: Shadowsocks/SOCKS/HTTP outbounds, DNS strategies with port-53 hijack, private-direct routing + opt-in `bypassIR`, stats/policy blocks.
5. `pvxray` Go wrapper extended: `InitEnvironment`, `QueryUplink`/`QueryDownlink`/`ResetStats`, `MeasureDelay` (through the running tunnel) + `MeasureDirectDelay`; Go tests added and executed by CI.
6. `XrayMobileBinding` (MethodChannel contract) + `XrayAdapter` implementing `VpnCoreAdapter` as pure Dart.
7. Android host patches (reflective `PvxrayBridge`, start-blocking `PvxrayPlugin`, `PVVpnService` foreground TUN service + permission flow) applied via `scripts/setup_host_projects.sh` in local dev and CI.
8. `universal-release.yml` Android job now downloads the latest AAR artifact from `xray-mobile-ci` and injects it into the build host.
9. Controller/HomePage: real connect/disconnect/migrate lifecycle, engine registry, live stats, honest errors.

## Working features
- Profile import (13 URI schemes, VMess JSON, Xray/sing-box JSON, Clash YAML, .ovpn, .conf), local secure persistence.
- Config generation for VLESS/VMess/Trojan/Shadowsocks/SOCKS/HTTP with REALITY/TLS and common transports.
- Connect/disconnect lifecycle against the native core on Android (requires the AAR artifact); graceful "engine unavailable" everywhere else.
- Live latency + traffic statistics once the tunnel is up.

## Experimental / incomplete
- Device-level E2E verification of the tunnel (Phase D) is pending.
- `bypassIR` routing needs bundled `geoip.dat`/`geosite.dat` assets.
- sing-box family (Hysteria/Hysteria2/TUIC), WireGuard and OpenVPN adapters are intentionally not started; profiles for them are refused with a clear message.

## Broken / not implemented
- `android-ci.yml` (legacy sing-box/SFA track, KI-002) still fails; it is superseded by the first-party `xray-mobile-ci` + `universal-release` path and is not a blocker.
- No production PVNetwork account/login/store backend integration yet.
- No signed release artifacts; debug/dev builds only until the release rule gate passes.

## Current task
Phase D: push this branch, watch `xray-mobile-ci` (Go tests) and `universal-release` (analyze/test + Android APK with AAR), then verify a real connection on a device and record run IDs in `docs/KNOWN_ISSUES.md`.

## Release rule
Do not publish another user-facing release merely because the UI builds. The next download offered as a usable VPN client must contain at least one real, verified connection adapter.

## 2026-10-27 external defect review (not a code fix)

- Head reviewed before documentation writes: d6a4aaccbae304ed4acc7c56a621850e969871c6.
- Universal Android CI remains FAILED at 35177021596; Go AAR workflow 35175954590 passed but there is no device traffic receipt.
- Independent prioritized source/CI findings and compiler root cause: docs/audits/2026-10-27-ANDROID-DEFECTS.md.
- Competitor benchmark and full feature acceptance backlog: docs/audits/2026-10-27-COMPETITOR-PARITY.md.
- New P0 review item: local unauthenticated HTTP health proxy accessible at 127.0.0.1:19670 and routed into the proxy outbound. Must be disabled/isolated and device-tested before public release.
- No production-readiness or verified device connection claim was added; application code unchanged during this audit.

## Product feature baseline — 2026-10-27

Feature inventory expanded to 503 individually trackable requested capabilities across 25 areas. See `docs/product/PVNETWORK_UNIVERSAL_FEATURE_MASTER_2026-10-27.md`. This is backlog only; no functionality is newly built or device-verified by the catalog update. All capability checkbox gates remain open unless separate evidence establishes success. Prioritize CI/safety and one actual device tunnel before broad feature parity.


## 2026-10-27 Stage 0 code branch / PR #1 (NOT MERGED)

- Branch: `feat/stage0-reliability-20261027`; PR: https://github.com/DashSaman/PVNetwork-Client/pull/1 .
- Replaced AGP9-broken `file_picker 11.0.2` with official `file_selector 1.1.0` and SAF-compatible read for .ovpn/.conf/.json/.yaml/.yml/.txt.
- Android workflow now compiles Xray AAR from its exact checked-out commit, verifies SHA256 and bound Java class, and is PR-triggered. No "latest unrelated AAR" success or allow-missing-native-core path is accepted for Android CI.
- Android VpnService own-UID exclusion added to reduce tunnel recursive socket risk. No native socket-protection device proof.
- Removed unauthenticated localhost HTTP health proxy inbound and its routing rule. Core MeasureDelay reports -1 until a secure alternative exists.
- New imports put raw config and subscription URL in SecretStore references; explicit deletion, legacy prefix and resolved-config validation corrected; regression tests committed.
- GitHub PR CI is RUNNING as of the in-chat review; first observed Linux result success. No Android APK pass or on-device VPN validation claimed yet.
- Safe follow-on: real device handshake/packet traces, native fd resource ownership, controller cancellation, legacy profile migration, Android signing/Store rules and secure latency probes.


## 2026-10-27 Stage 1 implementation follow-on (PR #1 remains DRAFT)

- Full five-job PR CI at `40425906428`: **SUCCESS** at commit `7f5a23f5d2a99cbb2fbc101134069a1feb9f6460`. This is a build proof, not real VPN connectivity. Native AAR found to export `pvxray.Pvxray`.
- Subsequently found a genuine startup blocker: Android bridge was reflectively looking up wrong package names; switched it to direct Java class linkage against `pvxray.Pvxray` and fail-closed native packaging.
- Controller lifecycle operation queue, cancel while connecting, active engine switching and stale event/stat rejection added, with unit tests. Native start hangs still need device-level bounded timeout and cancellation.
- Imported legacy profiles now migrate sensitive raw URIs/subscription tokens to SecretStore references on read, idempotently, with regression tests.
- Android plugin releases waiting startup result on stop/errors; UI Cancel is no longer disabled while CONNECTING.
- Dedicated real-device gate `docs/ANDROID_REAL_DEVICE_ACCEPTANCE_2026-10-27.md` defines 24 checks. No physical device or authorized server was accessible via the GitHub connector, so none was falsely marked passed.
- CI result for **latest branch head including compile-time native bridge** must be consulted before merge; prior green CI at an earlier SHA is not an approval to publish.
