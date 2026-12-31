# PVNetwork Agent Continuation Protocol

### Build 39 · 2027-01-01

- [x] Reproduce stale build labels, incorrect idle selection, and login prompts after network or permission failures. Keep native error text private. Include the Xray HTTPS path in response timing checks.
- [ ] Check the two-process Android secure storage test separately from the synthetic tunnel and the actual native TUN instrumentation. Do not infer live OpenVPN reachability from these tests.

### Build 38 · 2026-12-31

- [x] Exercise certificate-only panel profiles, the exact Windows DNS compatibility hint, opt-in secure login reuse, failure cleanup and timings after HTTPS connection setup. Two local runs of 188 tests passed.
- [ ] Recheck all hosted targets. A successful import is independent from server availability. Never send customer files to hosted tests.

### Build 37 · 2026-12-31

- [x] A local Trojan XHTTP peer rejected nested TCP mux twice at build 36. Keep XHTTP multiplexing native and verify the real data path in both regression rounds. Raw Trojan retains its existing mux setting.
- [ ] Check the new four-platform revision, including the iPhone simulator slices and launch checks. Keep version 36 results separate from 37.

### Build 36 · 2026-12-31

- [x] Reproduce a provider-renamed OpenVPN file and verify the same bytes with four display names, without checking any customer data into Git. Keep configuration detection independent of suffix and preserve every route.
- [x] Test local custom route selection, QR decoding, clipboard consent, latency and jitter. Verify embedded brand artwork in launcher and in-app assets. Build 35 passed seven jobs in run 52887373519.
- [~] Run 52956176731 produced all four device archives but job 163957610209 could not link the simulator extension. Verify both simulator slices, nine exports per slice and two launches on the next run. Report simulator launches, local loopbacks and live VPN egress separately. Never upload client profiles, keys or credentials for a hosted test.

### Multiscript controls · 2026-12-31

- [x] A headless render of revision 4c0bf18 showed missing button glyphs in Chinese, Japanese and Russian when no system fallback was available. Text-finder checks had passed. Include and verify the three licensed UI subsets, with fallback on buttons as well as body text.
- [ ] Use build 35 archives and compare rendered actions across all eight locales. Do not mix in superseded run 52886450442.

### Eight-language client · 2026-12-31

- [x] Build 34 supersedes the five-language preview from run 52884714680 at 171b894. Recheck all platform archives at the new revision. Preserve store restrictions and verify the language declarations in both Apple bundles.
- [x] Test the two new TLS proxy protocols twice with local authenticated peers. Keep raw UDP disabled on those links. Reject unrecognized WireGuard URI options and retain the single-peer full-tunnel restriction.

### Public client preparation · 2026-12-31

- [x] Run 52882283658 at 4bd94ab completed 7/7 jobs including emulator job 163719335743 and the Apple archive checks. Retain the native ownership, staging and version checks.
- [x] Build 33 adds five languages, an 80 logical pixel minimum primary button, opt-in offline routing for four regions, and a publisher-specified Telegram destination for direct builds. Keep regional routing disabled unless selected on this device. Preserve the full tunnel for WireGuard.
- [ ] Check the actual build 33 binaries, emulator and loopback evidence. Live payments, production signing, external egress and physical accessibility testing stay separate.

### Gold interface and PPP · 2026-12-31

- [x] Reject the macOS artifact from run 52881485152 at 68e3775. Automate the app, packet extension and Flutter version comparison for both Apple jobs. See docs/KNOWN_ISSUES.md for the reproduced mismatch.

- [x] Run 52881041554 at 4ebba82 failed staging the verified read-only module on hosted Apple runners. Grant owner write permission on the disposable dataplane directory only. Recheck all hosted results.

- [x] Run 52877205251 at 9a85fd6. The release APK launched. Job 163702140337 failed in the second TUN probe at ServerSocket.accept after one successful reply. macOS was cancelled. See docs/KNOWN_ISSUES.md.
- [x] Add per-service native ownership and wait for teardown before the next probe. Retain the three real request/reply checks. Verify the two PPP carriers twice with loopback peers.
- [~] Recheck the next revision on the emulator, Apple and Windows hosts. Hardware, external connectivity, verified publisher artwork, payment activation and signing remain separate.

### Accessible interface · 2026-12-31

- [x] Run 52872401352 at b7e00e4 passed 7/7 checks before the visual redesign. Three TCP replies in emulator job 163687052489, two Windows launches and three Swift/Go replies on macOS.
- [x] Replace the dashboard with a single primary action, four destinations and adaptive large-print layout. Exercise navigation and controller state changes in both directions with a stub. Bundle Vazirmatn and its license.
- [~] Recheck all artifacts at 0.4.0+31. Signed hardware, physical screen reader testing, real egress, live payments and user research remain separate.

### Packet-flow milestone · 2026-12-31

- [x] Reproduce the focused text-field dismissal error on 2ba3950, correct all three dialog lifetimes and retest navigation in both directions at five widths. Add regression tests for repeating cancel and submitting credentials.
- [~] Use the newest PR run for distribution checks. Older workflow builds predate these dialog fixes.

- [x] Run 52868909892 at e8421ee passed 7/7 checks including both Apple packet extension builds and Android emulator job 163675325795.

- [x] Add system IKEv2/EAP using VpnManager on Android 13+ and Personal VPN on Apple. Windows keeps its RAS adapter. Verify refusal and three start/stop cycles with injected channels.
- [x] Secure account code storage scoped to the store origin, HTTPS account check, authenticated receipt verification and Windows order recovery. Preserve damaged profile storage and test disabled stores in both languages.
- [x] Local static analysis clean, three consecutive 99-test passes, two native helper and OpenVPN TLS runs and repeated Go protocol round trips. Store integration requires a private gateway and issuer accounts.
- [~] Recheck the macOS Swift bridge, Windows launch, Android packet proof on every cycle, provisioning, native IKEv2 and real server egress on signed devices.

- [x] Run 50544169554 at 6cd254b passed all seven jobs including three API 35 TUN cycles and the local TCP reply.
- [x] Add an isolated, dual-stack, in-memory Xray backend for Apple NetworkExtension, an app binding and tests for ownership, timeouts, counters, IPv4/IPv6 packet return and restart.
- [~] Verify checkout-built Apple archives on CI and IPv6 address assignment in the Android emulator. Signed device routing, store and operator tests remain open.

### Current milestone · Multiplatform development · 2026-12-20

- [x] Run 50540217435 built all four requested development targets. Both Apple app archives contain the OpenVPN extension. Android APK install and process launch passed on API 35.
- [x] Run 50542247415 completed 7/7 checks. The old unnamed TUN configuration was rejected at interface enumeration, the named configuration started and stopped cleanly three times on API 35.
- [~] Test a TCP request and response from a separate UID through the emulated TUN to a local fixture. No external VPN, DNS, IPv6 or physical-device checks are implied.
- [x] Windows x64 with bundled OpenVPN packaged by run 50539222112. Local launcher packaging test passed on Flutter's Apple and Windows templates.
- [ ] Confirm native icons and device behavior on physical hardware.

- [x] Local Android debug and instrumentation APKs compiled under the redirected Flutter output directory. Execution on an emulator is a separate check.
- [x] Apple linker errors observed on run 50539222112 resolved in run 50540217435.

- [x] Local Android follow-up passes 88 Flutter tests. Two Windows helper checks passed against the downloaded 7b15e15 package. Test Persian layout, theme/language persistence and the opt-in probe again on hardware.

- [x] Local Android arm64 APK construction, signature, service and library alignment checks. Physical-device acceptance stays open.
- [~] Follow up run 50538173686, explicitly name both Apple extension products and verify Windows OpenVPN startup from the packaged runtime.

- [x] Record Android output-path regression on PR #1 and change all producer/consumer paths together.
- [x] Local Dart analysis and 84 tests, Windows helper validation with ten synthetic inputs and native VLESS loopback data transfer.
- [~] Android OpenVPN and Xray, Windows Xray and RAS, Apple packet tunnel extension and gated store integration. See [platform evidence and gaps](docs/MULTIPLATFORM.md).
- [ ] Check the newest workflow, current packages, physical-device routing, recovery and purchase sandbox receipts. Keep production distribution locked until signing, privacy, licensing and device checks are satisfied.

This repository is the source of truth for continuation. Before changing code or CI, every agent MUST read:

1. `docs/PROJECT_STATE.md`
2. `docs/KNOWN_ISSUES.md`
3. the latest GitHub Actions runs for `.github/workflows/xray-mobile-ci.yml` and `.github/workflows/universal-release.yml`

## Non-negotiable workflow

- Never ask the user to write or debug code that can be handled in this repository.
- Do not repeat a failed build strategy without new evidence.
- For every failed CI run, record: run ID, job ID, commit SHA, failed step, observed error (or explicitly state when GitHub did not expose the detailed log), root-cause hypothesis, patch, and next check in `docs/KNOWN_ISSUES.md` and update `docs/PROJECT_STATE.md`.
- Continue the loop: inspect -> patch -> push -> CI -> inspect until a real installable APK artifact succeeds.
- A UI-only/shell APK is NOT a final VPN client.
- Final Android gate requires a real VPN tunnel engine and configuration import/connect path. Never relabel a shell/preview APK as final.
- Never embed OV-Panel/3x-ui administrator credentials or private backend secrets in the app.
- Keep signing secrets out of Git. Debug signing may be used for CI installable APKs; release keys belong in GitHub Secrets.
- Preserve third-party license notices and source obligations for reused GPL/open-source components.

## Product direction

PVNetwork is a public + commercial VPN client. Public users can import their own supported configurations; PVNetwork users can later authenticate and receive products/profiles through the PVNetwork gateway API. Commercial catalog names must be decoupled from tunnel protocols. Tunnel engines are registered through a protocol/engine abstraction rather than hard-coded product categories.

## Task tracker

Status legend: `[x]` done · `[~]` in progress · `[ ]` open. Update this table in the same commit that changes code.

### Phase A — Core data & storage
- [x] A1 Cross-platform Flutter foundation under `universal/`
- [x] A2 `VpnCoreAdapter` contract locked (`universal/lib/core/engine/vpn_core_adapter.dart`)
- [x] A3 `PVProfile` v2: transport/security/dnsPolicy/routingPolicy/engineRequirements/secretRefs + v1 back-compat
- [x] A4 `ProfileDetector`: 13 URI schemes + JSON/YAML/.ovpn/.conf detection, v2 field population, per-family engine requirements
- [x] A5 `ProfileRepository` on `flutter_secure_storage` + `SecretStore` indirection (`$ref{field}` placeholders)
- [x] A6 Host bootstrap script (`scripts/setup_host_projects.sh`) for local dev and CI
- [x] A7 Android host patches: `PvxrayBridge`/`PvxrayPlugin`/`PVVpnService`/`MainActivity` under `universal/patches/android/`

### Phase B — UI shell wired to real state
- [x] B1 Responsive shell, exact branding, page frame
- [x] B2 Home / Connections / Add Connection / Account / Store / Settings pages
- [x] B3 `PVController` real connection lifecycle (connect/disconnect/switchProfile/reconnect)
- [x] B4 `EngineRegistry`: profiles resolve to adapters; unknown engines refused honestly
- [x] B5 Live status: link state, error banner, latency + traffic stats polling
- [x] B6 Clipboard/file/subscription/manual import paths
- [x] B7 Desktop platforms degrade gracefully (engine reported unavailable, no fake states)

### Phase C — First-party Xray engine
- [x] C1 `core/xray-mobile/pvxray`: version/validate/start/stop/isRunning + InitEnvironment/QueryUplink/QueryDownlink/ResetStats/MeasureDelay (+ Go tests)
- [x] C2 Xray-core version pinned in `go.mod`; AAR checksum emitted by CI (`SHA256SUMS.txt`)
- [x] C3 `XrayConfigBuilder`: VLESS/VMess/Trojan/Shadowsocks/SOCKS/HTTP + REALITY/TLS + raw/ws/grpc/xhttp/httpupgrade + DNS strategies + routing (private-direct, bypassIR) + stats/policy
- [x] C4 `xray-mobile-ci.yml`: gomobile bind AAR artifact (green as of `87f82af`)
- [x] C5 `XrayAdapter` + `XrayMobileBinding` (MethodChannel contract) in Dart

### Phase D — Device-level verification (NEXT)
- [ ] D1 Run `universal-release.yml` on this branch; confirm Android job picks up the AAR artifact and the APK builds with the patched host
- [ ] D2 On-device E2E: import a real VLESS/VMess/Trojan/SS profile, grant VPN permission, verify live traffic through the tunnel (not just state flags)
- [ ] D3 Ship `geoip.dat`/`geosite.dat` assets for `bypassIR` routing (copy-to-app-data + `InitEnvironment` wiring)
- [ ] D4 Refresh stats latency probe path with `measureDelay` from the UI (manual "test latency" affordance)
- [ ] D5 Update `docs/PROJECT_STATE.md` + `docs/KNOWN_ISSUES.md` with the run IDs and outcomes; only then update release naming per the release rule


### Stage 0 — universal client reliability/security (2026-10-27; PR #1, IN PROGRESS)

- [~] S0-1 Replace broken Android AGP9 file-picker implementation; CI Android APK proof pending.
- [~] S0-2 Always build required Xray native AAR from exact checkout and verify checksum/class rather than downloading an unrelated CI artifact; current pull-request run pending.
- [~] S0-3 Prevent app UID outbound VPN loop via `VpnService.Builder.addDisallowedApplication(packageName)`; still requires on-device packet and per-app isolation tests.
- [~] S0-4 Remove the unauthenticated HTTP proxy previously used to test latency; secure replacement probe pending. UI currently receives latency unavailable (-1), not fake success.
- [~] S0-5 Protect newly imported raw configuration and subscription URL by encrypted SecretStore references; test added. Existing stored legacy profiles still require explicit safe migration.
- [~] S0-6 Correct deletion of secret references including legacy namespace and validate resolved config; unit regression added.
- [ ] S0-7 Android VPN real-device E2E proof: test TUN fd ownership, outbound socket exclusion, DNS/IPv6, link resilience and proper connected/disconnected state.
- [ ] S0-8 Implement secure latency measurement, controller cancellation while connecting and multi-adapter lifecycle.
- [ ] S0-9 Merge only after validated release gates and recorded CI/device receipts. PR: https://github.com/DashSaman/PVNetwork-Client/pull/1

Do not promote any Stage 0 item from in-progress to PASS merely because source changed. Details: `docs/audits/2026-10-27-ANDROID-DEFECTS.md` and `docs/product/PVNETWORK_UNIVERSAL_FEATURE_MASTER_2026-10-27.md`.


### Continuation milestone — Stage 1 lifecycle and bridge (PR #1)

- [~] S1-1 Compile-time native `pvxray.Pvxray` binding replacing guess-based reflective loader; latest Android CI not yet verified.
- [x] S1-2 Controller event-generation/serialized-operation implementation and regression unit tests committed; host Linux tests passed at intermediate CI `40428100913` (separate latest-commit recheck pending).
- [~] S1-3 UI Cancel while connecting plus pending MethodChannel start callback cleanup; native hard timeout and device checks pending.
- [~] S1-4 Idempotent old-profile secret migration with regression tests; a real installed-app upgrade and corrupted-store recovery check pending.
- [ ] S1-5 Secure native latency probe without localhost open proxy.
- [ ] S1-6 End-to-end real VPN on Android; 24-case test matrix: `docs/ANDROID_REAL_DEVICE_ACCEPTANCE_2026-10-27.md`.
- [ ] S1-7 Release gate: latest exact-SHA green CI + native APK package integrity + successful physical-device traffic/DNS/cleanup validation.

**Never report a full feature PASS based only on source commits or the green old-sha CI receipt.**

### Stage 2 resume pointer — 2026-10-27

Authoritative latest technical handoff: `docs/CHECKPOINT_2026-10-27_STAGE2_NATIVE_LIFECYCLE.md`.

- Stage-0/early Stage-1 source builds have an exact-SHA five-job PASS receipt (`40429012502`); initial native worker start design also passed (`40431948797`).
- Later Stage-2 source changes require a **new exact-head** CI PASS, including the newly added Android emulator smoke job. In-progress/cancelled runs are not passes.
- Native service start/stop now run on serial background worker; native Stop completion waits for worker cleanup; false DISCONNECTED is blocked; legacy credentials and active profile deletion guards have regression tests.
- Latest change includes Android emulator boot/startup smoke. This does **not** validate a working VPN; the full 24-case device acceptance remains open.
- Exact next action: inspect latest PR CI logs, fix any errors, and then test real-device VPN egress/DNS/IPv6/FD lifecycle with an authorized disposable endpoint. Do not merge this draft PR based solely on compiler success.
