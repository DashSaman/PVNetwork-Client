# PVNetwork interface

PVText, PVHans and PVJapan are static, renamed UI subsets derived from Noto Sans, Noto Sans SC and Noto Sans JP at weight 500. The sources, original file digests and SIL Open Font License texts are included in [the asset registry](../universal/lib/assets/locales/LICENSES.txt). When adding translations, refresh the subsets and check a render with platform fonts disabled. Text finders alone cannot detect missing glyphs.

The disclosure and Settings offer Persian, English, Arabic, Simplified Chinese, German, Turkish, Japanese and Russian. Persian and Arabic use right-to-left layouts. The primary action spans the panel and has an 80 logical pixel minimum height. Screen text follows system scaling, with a compact layout on small screens.

## Internet routing

In Settings, custom routes accept domains, single IPs and aligned IPv4/IPv6 networks. VPN exceptions override direct rules and country lists. DNS interception stays first. A direct rule exposes the device address to the destination. Remove the matching entry to restore normal routing. An imported configuration cannot opt into custom routing.

The connected screen displays HTTPS response time and variation in milliseconds. An explicit test sends four requests to the fixed Google endpoint. A failed request never counts as zero. Automatic checks remain opt-in for the Xray adapter. Other engines use the current system route for manual measurements. This is an application-level measurement, with no ICMP or server-specific claims.

The add menu reads the clipboard only on tap and accepts camera QR on Android and Apple platforms. QR image import is local on all four platforms including Windows. HTTPS links require explicit review before downloading, followed by confirmation before saving.

The selector borrows the idea of simple country rules from [Hiddify](https://hiddify.com/app/Routing-in-Hiddify-app/) and [Karing](https://karing.app/en/app-manual/diversion). It is independent of language and sales region. Internet traffic uses the VPN by default. Local network exceptions are unchanged. Users can choose one of IR, IQ, CN or RU in Settings. On the next Xray connection, matching country suffixes and registered IPv4/IPv6 ranges use the direct outbound. DNS interception precedes the IP rules. Direct sites can see the customer's network address. VPN routes remain unchanged for WireGuard, OpenVPN, IKEv2 and PPP. Reset to all internet via VPN and reconnect to disable.

The [ipverse allocation snapshot](https://github.com/ipverse/country-ip-blocks/tree/27dccf5dc5bb3869ddf479a28f78269b47c27757) is [CC0](COUNTRY_IP_LICENSE.txt). The embedded table uses the aggregated IPv4 and IPv6 files under country/{ir,iq,cn,ru}. These are registry allocations. A CDN or website may be registered elsewhere. Refresh intentionally with a reviewed revision and re-run the routing tests. There is no runtime rule download.

The primary action is Add a server on first use, then Connect, Cancel, Disconnect or recovery. A connected label reflects the VPN engine. An HTTPS probe is separately identified in the details sheet. No synthetic country, connection, price or performance figures appear in the client.

- The [Mullvad Android connection flow](https://mullvad.net/en/help/using-mullvad-vpn-on-android) and [repository](https://github.com/mullvad/mullvadvpn-app) informed keeping status and switching servers separate.
- [Proton VPN Android](https://protonvpn.com/support/best-android-vpn-app) and its [repository](https://github.com/ProtonVPN/android-app) informed an immediately accessible main action and a separate list of servers. The app does not promise a fastest server.
- [Flutter Material samples](https://github.com/flutter/samples/tree/main/material_3_demo) informed the compact navigation and desktop sidebar. [Flutter accessibility tests](https://docs.flutter.dev/ui/accessibility/accessibility-testing) cover target size, labeling and text contrast. The design prioritizes plain wording, legibility, consistent locations and a visible result as described by [W3C guidance for older users](https://www.w3.org/WAI/older-users/).
- [Vazirmatn v33.003](https://github.com/rastikerdar/vazirmatn/tree/v33.003) ships locally in four unmodified weights with the upstream OFL.txt and a Flutter license registry entry.
- The alpine illustration was generated for this app. Use `lib/assets/brand/pvnetwork.jpg` from the official PVNetwork bot for the app and all launcher assets. Avoid the older corrupt JPEGs and approximate vector. The official profile copy and original high-resolution master have different hashes.

Run `flutter test test/accessible_shell_test.dart` from universal. Physical assistive technology and observed task completion with older adults still need evaluation.
