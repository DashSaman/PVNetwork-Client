# PVNetwork interface

The primary action is Add a server on first use, then Connect, Cancel, Disconnect or recovery. A connected label reflects the VPN engine. An HTTPS probe is separately identified in the details sheet. No synthetic country, connection, price or performance figures appear in the client.

- The [Mullvad Android connection flow](https://mullvad.net/en/help/using-mullvad-vpn-on-android) and [repository](https://github.com/mullvad/mullvadvpn-app) informed keeping status and switching servers separate.
- [Proton VPN Android](https://protonvpn.com/support/best-android-vpn-app) and its [repository](https://github.com/ProtonVPN/android-app) informed an immediately accessible main action and a separate list of servers. The app does not promise a fastest server.
- [Flutter Material samples](https://github.com/flutter/samples/tree/main/material_3_demo) informed the compact navigation and desktop sidebar. [Flutter accessibility tests](https://docs.flutter.dev/ui/accessibility/accessibility-testing) cover target size, labeling and text contrast. The design prioritizes plain wording, legibility, consistent locations and a visible result as described by [W3C guidance for older users](https://www.w3.org/WAI/older-users/).
- [Vazirmatn v33.003](https://github.com/rastikerdar/vazirmatn/tree/v33.003) ships locally in four unmodified weights with the upstream OFL.txt and a Flutter license registry entry.
- The alpine illustration was generated for this app. The app and launchers use the black and gold shield, orbit and stars from the project’s existing Android vector. Both checked-in JPEG copies are truncated and do not match the master hash in BRAND_GUIDELINES.md. No other VPN app's code, logos or screenshots were copied.

Run `flutter test test/accessible_shell_test.dart` from universal. Physical assistive technology and observed task completion with older adults still need evaluation.
