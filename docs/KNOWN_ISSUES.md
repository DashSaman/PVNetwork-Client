# Known Issues / Failed Attempts

Last updated: 2027-01-01 (+03:30)

## Repeated login after non-authentication failures

Build 38 bypassed valid saved logins after every start failure. On Android the short-lived authentication failure event could also disappear before polling. Five new regression cases failed on 18d62ac, covering the stale build label, import selection and three credential scenarios. Build 39 checks only the current attempt's Android failure category, preserves logins after permission or transport errors, and invalidates an explicitly rejected login. Raw error text stays out of the UI. Reopening the same file keeps the original login binding. The previous latency change missed the active Xray path. An isolated TLS test now verifies the response clock excludes a deliberate connection delay.

## Panel OpenVPN export and repeated prompts

Build 37 recognized a certificate-only UDP profile but rejected the compatibility hint `ignore-unknown-option block-outside-dns` at engine validation. Build 38 consumes only that exact hint and retains the allowlist for all other directives. Verified all four import names and the certificate-only plugin handoff with a synthetic peer double. Live UDP transport availability is a separate test. Profile logins were previously requested each time. New regression tests cover consent, secure recovery and invalidation. On the device HTTPS path, a controlled 260 ms setup plus a 20 ms request was measured as 284 ms. The new timer starts after connection setup and still requires a 204 response.

## Trojan XHTTP failed to transfer traffic

Build 36 generated valid JSON but a local XHTTP peer rejected nested TCP mux with “unexpected network TCP”. The receiver observed zero requests twice. The same synthetic accounts and transport transferred a request and response twice after removing mux from XHTTP only. Build 37 covers both XHTTP spellings in Dart and runs the actual XHTTP exchange in the cross-platform loopback suite.

## iPhone Simulator extension link

[Run 52956176731, job 163957610209](https://github.com/DashSaman/PVNetwork-Client/actions/runs/52956176731/job/163957610209) at 66506852cb445ddaca708ed47838d03774935542 produced the unsigned device archive. The separate “Launch the iPhone simulator build twice” step failed before launch. Xcode reported all nine PV packet symbols undefined, including _PVStart and _PVStop. The simulator archive reported only arm64. The likely cause was a missing x86_64 slice for the generic simulator build. Build both simulator architectures with matching Clang targets and verify the slices and nine exports separately. Recheck the generic link and two launches on the next hosted run. Leave the physical iPhone archive arm64 only.

## Build 36 import and device validation

The same valid OpenVPN configuration passed with its original suffix but failed with three provider-assigned names on build 35. Android FileUtils may derive an extension from MIME. With content detection the four cases passed through the picker boundary, secure restore and adapter validation, including all routing directives. The actual filename delivered by the reporting device was unavailable. A local development host selected an older AAR missing the PPP methods. Verified the current staged Go sources and used the PPP-enabled artifact. Hosted Android continues to build the AAR from its checkout. The phone camera, signed Apple VPN entitlements and external VPN egress require separate device tests.

## Button glyph fallback

At 4c0bf18 (run 52886450442), a separate local Flutter render displayed bare icons for Chinese, Japanese and Russian actions with platform font fallback disabled. The labels existed in the widget tree. Body text inherited a fallback in the harness, whereas individual button styles specified only Vazirmatn. Build 35 includes named static subsets for Latin, Cyrillic, Chinese and Japanese and applies the same fallback to each button and tile. Check bundled files, glyph coverage and both rendered states using the bundled fonts. Dynamic server names outside the included UI character set still rely on system fonts.

## Build 34 validation

The eight-language request supersedes build 33 from run 52884714680. Use new binaries only. Legacy proxy URLs can refer to subscription endpoints. Use explicit https-proxy or socks5s links for TCP forwarding. The client blocks unmatched UDP on these links, and never starts a plain SOCKS UDP association. WireGuard links accept a bounded subset of fields. Bare PPP, TUIC, PPTP, arbitrary sing-box or Clash configurations and multi-peer WireGuard are outside this build. A working loopback peer does not certify external routing or payment.

## Regional routing and launch scope

Run 52882283658 at 4bd94ab passed all jobs, including Android emulator job 163719335743 after the service teardown change, and the two Apple version gates. Build 33 requires a new run. The old Iran rule referenced an unbundled geoip.dat. The new selector uses an embedded CC0 snapshot. Country registration and domain suffixes cannot guarantee physical location, particularly for CDNs and shared hosting. No automatic updates or country overrides from subscriptions. Confirm actual public egress on signed hardware. iOS and store builds exclude external purchasing. Testing the sales link with a captured URI does not confirm order fulfilment.

## Extension version consistency

Run 52881485152, SHA 68e377570691ca31f9f1abb8e01d3034ded33ca6, macOS job 163711108386, artifact 18294384024. The compile job passed but local inspection failed at the CFBundleShortVersionString equality assertion. The app reported 0.5.0+32 while its packet tunnel reported 0.4.0+31. The shared Apple host generator hard-coded the earlier values. Read both fields from the actual Flutter host manifest and verify the compiled plists on both Apple platforms before packaging. Rebuild all targets and re-run the independent artifact checks.

## Go module permissions on hosted runners

The same failure also occurred on Linux in Android job 163710163543, Build and test checkout-matched pvxray AAR, line 21 of stage_ppp.py. Emulator job 163710729579 was skipped. The patch and follow-up checks below cover all three affected jobs.

Run 52881041554, SHA 4ebba82c9740a4ad7a75680bf58a610c46efab4b, macOS job 163709552327 and iOS job 163709552504, step Test dual-stack packet flow twice and build the packet engine. Both failed in scripts/stage_ppp.py with PermissionError 13 while writing veepin/dataplane/pv_device.go. The parent directory inherited a read-only mode from the module cache during copytree. Add owner write on that single private copy, leave the original cache intact, then verify both Apple builds and Android AAR staging on POSIX.

## 0.4.0 Android emulator restart

Run 52877205251, SHA 9a85fd6b771004d498d800dcb5e0f7aa48303cc7, job 163702140337, step Install and smoke-test actual Android APK. The application launched and the first probe passed. The next probe hit SocketTimeoutException at ServerSocket.accept in PVVpnLifecycleTest.kt:76. macOS was cancelled before it ran. The suspected timing window is between core state changes, interface teardown and Android routing. The old service could also invoke a second global stop on destruction. The new implementation isolates native ownership per service, waits for descriptor release, allows routing to settle and records each probe. Check the subsequent workflow for three replies, repeat on hardware and retain this as a possible intermittent issue until reproduced under load.

The laptop reserves UDP 4500. Only synthetic tests use a second ephemeral loopback port, with the production L2TP/IPsec client retaining ports 500 and 4500. The first isolated Go staging test also lacked its generated fixtures. Copying the eight synthetic configs into the disposable module restored both passes.

## Large text and small screens

At 320 × 640 and 175% text, the original illustrated layout pushed the action below the fold. A compact text-first variant removes the landscape, keeps server selection and uses paired navigation rows. The English unsupported-server path also needed a compact label at 200%. Both directions now have a hit-test check at 200%. The simulated adapter's broadcast stream teardown requires a separate event-loop turn in widget tests. Check VoiceOver, TalkBack and larger system display settings on hardware.

## Dialog dismissal regression

On 2ba3950 a 320 × 640 Flutter shell test completed a two-profile manual import and hit `A TextEditingController was used after being disposed` in add_connection.dart. The dialog future completed before its route finished animating. Import, subscription and credential fields now use their widget lifecycle. The two-language navigation test passed at five sizes. The permanent tests in dialog_lifecycle_test.dart exercise reopening, cancel and credential submission.

## Apple device acceptance

IKEv2 uses an interactive username and password with system server trust. Verify provisioning, stop, profile deletion and crash recovery on Android 13+ and both Apple OS families. Confirm removal of the temporary Keychain credential. The Windows checkout requires a trusted payment provider on the server. An app session alone cannot prove payment.

A local TLS integration test reproduced HTTP 413 when the client sent chunked receipt data to a WSGI server expecting a bounded Content-Length. The client now specifies the UTF-8 byte length and enforces a 192 KiB request limit. The same test returned 200 for both synthetic issuer flows and Windows restore, and 401 for three unauthorized requests.

The shared extension now has a packet-flow backend. The test target replaces only the system TUN backend in an isolated copy of the exact dependency. It exercises real UDP datagrams through gVisor on loopback. Provisioning, device memory limits, DNS, external server interoperability, network changes and signed installation are separate checks. Android run 50544169554 passed the emulator TCP response on 6cd254b.

## API 35 emulator TUN startup

- [Run 50540217435](https://github.com/DashSaman/PVNetwork-Client/actions/runs/50540217435), job 155950478165, commit 8298e930a5266b97ded40705001e10d2860d9a34. Step `Install and smoke-test actual Android APK` passed release APK installation and launch. The instrumentation APK did not observe a running core within 12 seconds on cycle 1. No exception detail was reported by the service.
- Hypothesis: the pinned core's infra/conf/tun.go GetAvailableTunName calls net.Interfaces for an unnamed TUN. Android may deny route netlink access. Android already supplies the fd, so specify a name in both the generated Android configuration and the synthetic fixture. Leave Windows adapter naming intact. Mirror normal environment initialization, compare legacy parser behavior, and emit only a stage and exception class on service failure. API 24–25 must use startService.
- Confirmed on [run 50542247415](https://github.com/DashSaman/PVNetwork-Client/actions/runs/50542247415), job 155956734791, commit 7b15e15870d5fc1005ff36b08de86990b05ea6f0. The comparison logged `Unnamed TUN rejected during interface enumeration`. All three named TUN cycles passed with unchanged deadlines. Real endpoint traffic, DNS, IPv6 and recovery remain unverified.

## Apple extension system framework linkage

- [Run 50539222112](https://github.com/DashSaman/PVNetwork-Client/actions/runs/50539222112), commit 77e126a8dc532d653c0648a2160e66660f6ed2e0. Job 155943077744 failed at `Validate and build unsigned iOS` after 87 tests. The empty extension name was resolved. The linker then reported undefined UIDevice and SCNetworkReachability symbols.
- macOS job 155943077517 at the same commit failed in `Validate and build macOS`. The PVOpenVPN linker reported unresolved SCNetworkReachability symbols from OpenVPNAdapter.o for x86_64.
- OpenVPNAdapter is linked statically. Add explicit SystemConfiguration and NetworkExtension framework flags to both extension targets and UIKit on iOS. Check the actual Xcode link step and embedded extension directory on the next CI build.

## Empty Apple extension names on the first multiplatform build

- [Run 50538173686](https://github.com/DashSaman/PVNetwork-Client/actions/runs/50538173686), commit 3c4b3ed3deb5c8718a128c420fe4328d5014de99. Job 155939709247 failed in `Validate and build unsigned iOS` after 84 tests. Xcode reported multiple commands producing an unnamed .appex in Release-iphoneos.
- Job 155939709036 failed in `Validate and build macOS` after 84 tests. The PVOpenVPN target reported an empty Swift module name.
- Both errors indicate missing product settings in the xcodeproj-generated extension. Set PRODUCT_NAME and PRODUCT_MODULE_NAME explicitly for all PVOpenVPN configurations. Rebuild both hosts and check that the named extension exists inside each app. A successful unsigned build still needs signed device tests.

## Android instrumentation artifacts missing after successful compilation

- [Run 40894658616, job 123521482165](https://github.com/DashSaman/PVNetwork-Client/actions/runs/40894658616/job/123521482165) on 89423099e6c8d4c234349304ace109e54f6fe874 failed at `Build test-only native Android instrumentation artifacts`.
- Gradle reported `BUILD SUCCESSFUL in 1m 45s` and 169 actionable tasks. The shell returned 1 before upload. The emulator job could not start.
- The generated Flutter root Gradle file redirects subprojects to `buildhost/build/<module>`. The old checks and upload paths pointed at `buildhost/android/app/build`. Both file assertions and upload paths now refer to the redirected build folder. Verify both debug APKs, the release APK with both native engines, the resulting artifact directory layout and the emulator run on the next commit.
- Apple extension and Windows driver execution still require independent device acceptance. See [platform checks](MULTIPLATFORM.md).

## KI-001 — V0.2 dedicated shell is not a VPN engine

- Existing `releases/v0.2/PVNetwork-VPN-v0.2-dedicated-debug.apk` is only the independent UI/config-import foundation.
- It must not be delivered or described as the final VPN client.
- Resolution: V0.3 build path uses real `sing-box-for-android` + pinned `sing-box` sources.

## KI-002 — Real Android CI run #7 failed in engine build

- Workflow: `PVNetwork Android CI`
- Run ID: `31739587023`
- Job ID: `94579420999`
- Commit: `935c4827247b42c6f8c25c1735528fd0c1ba5d98`
- Failed step: `Build dedicated APK from source`
- Runtime: ~9 minutes in the build step before exit code 1.
- GitHub check annotations expose only `Process completed with exit code 1`; the connector's job-log endpoint did not expose the textual tail during this investigation.
- The script at this commit builds pinned `sing-box v1.13.18` and `sing-box-for-android 0a401b6...`, installs `gomobile`/`gobind`, builds libbox, then builds SFA.
- Earlier commits already attempted stable Android API 36 and explicitly exposed gomobile/gobind on PATH. Do NOT repeat those same changes as a blind retry.

### Next diagnostic action

Instrument `scripts/build_real_android.sh` and CI so every major phase writes a persistent diagnostic log and, on failure, uploads it with `if: always()`. Pin Go instead of relying on the moving GitHub runner default. Split libbox and Android app phases so the exact failing command is visible in Actions annotations/artifacts.

## KI-003 — Moving toolchains are unacceptable

- Current real-build script relies on the runner-provided Go version and `GOTOOLCHAIN=auto`.
- This makes failures non-reproducible as GitHub runner images/toolchains move.
- Fix: install/pin the Go version required by the pinned sing-box source and record it in build metadata. Pin SDK/NDK/build-tools as well.

## KI-004 — CI workflow still names/stores V0.2 shell artifact

- `.github/workflows/android-ci.yml` still copies `app-debug.apk` to `PVNetwork-VPN-v0.2-dedicated-debug.apk` and its repository step describes tunnel engines as future work.
- This is stale and dangerous because a successful real V0.3 build could be mislabeled as the shell.
- Fix before final artifact: publish V0.3 real-engine filenames/metadata and never overwrite V0.2 history.

## KI-005 — Legacy sing-box Android CI track is superseded (decision, not a new failure)

- `android-ci.yml` (KI-002) remains red; the source-build sing-box/SFA pipeline is a dead end for V0.3.
- Decision: the first-party `core/xray-mobile` wrapper + `xray-mobile-ci.yml` (AAR artifact) + `universal-release.yml` (Flutter host) is the only engine delivery path.
- Do not invest retries into the sing-box build script unless a new requirement re-opens it.
- Next check: Phase D on-device verification (see `AGENTS.md` tracker); record run IDs here after the next pushes.

## KI-006 — gomobile Java package name for the pvxray AAR is assumption-based until first device log

- `PvxrayBridge.kt` resolves `Pvxray` reflectively over candidate packages (`github.com.pvnetwork.xray_mobile.pvxray`, `github.pvnetwork.xray_mobile.pvxray`, `com.pvnetwork.xray_mobile.pvxray`).
- gomobile derives the Java package from the Go import path; if none of the candidates match on device, every bridge call reports "pvxray core is not bundled" — the fix is adding the actual package string to the candidate list (one line), not a rebuild strategy change.
- Next check: D1/D2 on-device run; capture the AAR's actual package from the CI artifact if resolution fails.

## KI-007 — Run 35175324797 (xray-mobile-ci @ ca4ea41) failed: wrong stats API in pvxray.go

- Run ID: `35175324797`, Job ID: `105055655859`, Commit: `ca4ea41`
- Failed step: `Resolve and test Go wrapper`
- Observed error (GitHub exposed full log):
  - `pvxray.go:135/137/139/141/143`: `stats.ManagerType` undefined in `app/stats`; `impossible type assertion: mgr.(stats.Manager)` — the `Manager` interface lives in `features/stats`, `app/stats` only ships the implementation.
  - `pvxray.go:157`: `Counter has no field or method Get` — the interface method is `Value()`.
- Root cause: imported `app/stats` instead of `features/stats` for the interface types.
- Patch: switch import to `features/stats`, use `stats.ManagerType()` + `counter.Value()`.
- Next check: rerun of `xray-mobile-ci.yml` on the fix commit must go green through `gomobile bind`.

## KI-008 — Run 35175324789 (universal-release @ ca4ea41): analyzer lints + rigid gradle edit

- Run ID: `35175324789`, Commit: `ca4ea41`
- Failed jobs/steps and observed errors:
  - Linux/iOS/macOS `Validate and build...`: `flutter analyze` exited 1 with 3 issues — `unused_import: page_frame.dart` (warning, home_page.dart:6) + `unnecessary_import: dart:async` and `non_constant_identifier_names: XrayAdapterForTest` (infos, controller_test.dart). Note: the Windows runner succeeded with the same code — runners resolved different Flutter stables, and the newer one treats the infos/warning as fatal. Do not rely on per-platform analyzer leniency; keep analyze at zero issues.
  - Android `Generate Android host`: `AssertionError: unexpected build.gradle.kts layout` — the setup script asserted a literal `dependencies {` marker which the current Flutter template does not contain.
- Root cause: (a) PageFrame was dropped from HomePage during the real-connect rewrite, leaving its import unused; test file carried an unnecessary import and a non-lowerCamelCase helper; (b) script edit was marker-fragile.
- Patch: re-wrap HomePage content in `PageFrame`, drop `dart:async`, rename helper to `xrayAdapterForTest`; gradle edit now uses a regex with an append-new-block fallback; manifest patch also declares `foregroundServiceType="systemExempted"` + FGS/POST_NOTIFICATIONS/INTERNET permissions (pre-empting Android 14 startForeground crashes).
- Next check: rerun of `universal-release.yml` must pass analyze on all four runners and build the APK with the AAR wired in.

## KI-009 — Run 35175954550 (universal-release @ b47abd5): Android job failed on generated widget_test.dart

- Run ID: `35175954550`, Job ID: `105057589728`, Commit: `b47abd5`
- Failed step: `Validate and build APK`
- Observed error: `test/widget_test.dart:16:35 • creation_with_non_type — The name 'MyApp' isn't a class`
- Root cause: the Android job now copies `universal/test` before running `setup_host_projects.sh`; `flutter create` then adds the default `widget_test.dart` (which references the non-existent `MyApp`) into the copied suite. The other platform jobs still use the old inline flow with `rm -rf buildhost/test` and stayed green: iOS unsigned, macOS, Windows x64, Linux x64 all passed analyze + test + build.
- Patch: `setup_host_projects.sh` removes `test/widget_test.dart` right after `flutter create` (covers CI and local dev).
- Next check: Android APK job on the next run must reach `flutter build apk` and package `PVNetwork-Android-dev.apk` with the AAR wired in.

## KI-010 — Run 35176483178 (universal-release @ 0061d9d): Android Kotlin compile — missing Intent import

- Run ID: `35176483178`, Job ID: `105059222615`, Commit: `0061d9d`
- Failed step: `Validate and build APK` → `:app:compileReleaseKotlin`
- Observed error: `MainActivity.kt:20:5 'onActivityResult' overrides nothing` + `MainActivity.kt:20:76 Unresolved reference 'Intent'` (missing `android.content.Intent` import made the override signature invalid).
- Root cause: hand-written patch file missed the import; desktop/iOS jobs were unaffected (Kotlin compiles only in the Android job).
- Patch: add `import android.content.Intent` to `universal/patches/android/MainActivity.kt`.
- Next check: Android APK job must pass `assembleRelease`; AAR pickup itself already works (50 MB artifact fetched and appended as a new `dependencies` block, as designed).

## KI-011 — Universal Android CI 35177021596: file_picker plugin class missing (2026-10-27 audit)

- Run ID: 35177021596, Android job ID: 105060854421, head: d6a4aaccbae304ed4acc7c56a621850e969871c6.
- Failed step: Validate and build APK, Gradle :app:compileReleaseJavaWithJavac.
- Observed error: GeneratedPluginRegistrant.java cannot resolve com.mr.flutter.plugin.filepicker.FilePickerPlugin.
- Dependency: universal/pubspec.yaml pins file_picker 11.0.2. Very similar AGP9 class-registration regression is recorded upstream: https://github.com/vicajilau/flutter_file_picker/issues/2002 and https://github.com/vicajilau/flutter_file_picker/issues/2200 .
- Fix not yet attempted in this review. Test a supported plugin migration (v12+ changes API) or a proven compatible toolchain version, then require Android workflow PASS, pinned dependency resolution and APK test. Do not declare a fix from docs alone.

## KI-012 — 2026-10-27 independent security/runtime code review findings

- Possible VPN output socket loop due to unproven VpnService.protect()/network binding (HIGH_RISK_NEEDS_DEVICE).
- Auth-free local HTTP health proxy at 127.0.0.1:19670 routed to proxy outbound can undermine per-app isolation (CONFIRMED_SOURCE_DESIGN; needs cross-app hardware repro).
- AAR 'latest successful' artifact is accepted from a potentially unrelated source commit and an absent AAR is tolerated by CI (CONFIRMED_SOURCE).
- Start cannot be cancelled, profile secret cleanup prefix mismatch, raw secret indirection not used by import, subscription and other engine paths incomplete.
- Complete regression scope/priority/acceptance criteria: docs/audits/2026-10-27-ANDROID-DEFECTS.md.


## KI-013 — Android APK successfully builds but previously could not load pvxray (2026-10-27)

- Exact evidence: Android CI run `40425906428` (SUCCESS as build), generated AAR contains `pvxray/Pvxray.class`, JNI `jni/arm64-v8a/libgojni.so`.
- Actual `universal/patches/android/PvxrayBridge.kt` had guessed candidates `github.com.pvnetwork.xray_mobile.pvxray.Pvxray` etc., excluding the real `pvxray.Pvxray`. Thus APK compilation did NOT prove a usable bridge.
- Fixed on PR #1 via compile-time import `pvxray.Pvxray` and direct calls; Android host now rejects a missing AAR and CI checks exact generated Java class and native arm64 lib inside APK. Latest modified CI is still pending; no device success claimed.
- Device follow-up: AND-001 through AND-024 in `docs/ANDROID_REAL_DEVICE_ACCEPTANCE_2026-10-27.md`.

## KI-014 — Controller lifecycle and legacy credential migration (2026-10-27)

- Previously `disconnect()` returned without action during CONNECTING; a hard-coded default adapter handled all stop/stats even if a different engine was selected. Fixed on PR #1 using an operation queue, intent generations, active adapter tracking and event/sample invalidation.
- Home now offers Cancel during connecting; cancellation waits until an in-flight native start settles, then stops the exact adapter. This is **NOT** a native hard timeout: a hung native start can still delay cancellation; device work remains open.
- Legacy raw config/subscription URLs could remain serialized in profile JSON. `loadProfiles()` now migrates raw fields into SecretStore references, with idempotence unit tests. Backup/migration real device verification is pending.
- Core running state is distinguished from the disabled unauthenticated latency probe (`-1` is unknown, not tunnel failure); native plugin clears pending start on exceptions and stop.
- Existing basic CI run `40425906428` passed. Intermediate controller run `40427581278` failed Flutter analyze (unnecessary_underscores in controller.dart:83) and was fixed by commit a13e916. Later OS-host tests passed on `40428100913` while that run's Android stage was still ongoing during this update.


## KI-015 — 2026-10-27 Stage-2 timeout unit tests bound to wrong channel (FIX COMMITTED, RECHECK PENDING)

- Evidence: Actions `40433330062`, Linux job `Validate and build Linux`. Flutter analyzer PASS. Flutter tests 51 PASS / 4 FAIL at source SHA `c0f2ba7ff1100596bbb15efdd08c4c299a1ba9b7`.
- Failures: `xray_mobile_binding_timeout_test.dart` all four new tests raised `MissingPluginException` on `dev.pvnetwork.xray` instead of using their injected `dev.pvnetwork.xray.timeout-test` mock channel.
- Root cause: `MethodChannelXrayBinding` took `channel` in constructor, but ten methods used private static `_channel` directly. This is a real dependency injection defect that made cancellation/timeout tests invalid.
- Fix commit `ba4514d7ed62521ca29b0d182c796995d204d5da`: route all calls through instance `channel`, retain private `_channel` only as default constructor value.
- Acceptance: latest exact-SHA CI Flutter tests all green, Android Kotlin compile/AAR/APK green, emulator smoke green. The fix is not PASS until that new run succeeds.
