# PVNetwork 0.7.0 development build

## Additional links

Use the paste action for explicit `https-proxy://user:password@host:port` or `socks5s://user:password@host:port` links. SOCKS5 also accepts the `socks5+tls` scheme. The server must support TLS with a trusted certificate. Optional `sni` overrides the certificate name. Omit credentials when no login is required. Only TCP is forwarded through these proxies. DNS is handled before the UDP block. Ordinary HTTPS links are still subscriptions.

Single-peer WireGuard links use `wireguard://privateKey@host:port?address=10.4.0.2%2F32&publickey=peerKey`. The `wg` prefix is also supported. Percent-encode key material, including +, / and =. Optional fields are dns, mtu, keepalive, presharedkey and allowedips. The file importer's full-tunnel and key checks apply. Keep all links private.

## Connections

Choose Add a server and Server address. Enter a bare DNS name or IPv4 address. The text importer also accepts `sstp://vpn.example.org`, `l2tp-ipsec://vpn.example.org`, `l2tp://vpn.example.org` and `ikev2://vpn.example.org`. Both L2TP spellings require IPsec. Keep credentials out of links. The sign-in prompt collects them at connection time.

Windows keeps system RAS. For Android and Apple, the build stages [Veepin 1.0.0](https://github.com/xen0bit/veepin/tree/v1.0.0) in a disposable module, verifies its Go checksum and connects its PPP clients to the OS-owned packet interface. See scripts/stage_ppp.py and the MIT notice. The library handles TLS, IPsec, MS-CHAPv2 and PPP. The app supplies no certificate override. SSTP uses TLS on port 443. L2TP uses IKEv1 with a shared key and NAT-T. Only use these legacy protocols with a trusted service. The server must issue IPv4 and a usable DNS address over IPCP. IPv6 is captured and dropped for these IPv4-only sessions. There is no bare PPP dial-up link or unencrypted L2TP.

Android stages the bridge before gomobile bind. Apple uses scripts/build_packet.py. Use Go 1.27.2 for those jobs. Local testing runs two loopback tunnel handshakes per transport, compares the IP packet in both directions, checks an untrusted TLS certificate is rejected and verifies cleanup. None of these tests configures the host's network. Also check actual hardware with an authorized endpoint, IPv6 and DNS routing, system consent, mobile data changes and stop/reconnect before production use.

## Sales

The public [channel](https://t.me/pvnetwork0) lists [support](https://t.me/pvnetwork1) separately from the [sales bot](https://t.me/pvnetwork_bot). All three actions are confined to the direct distribution sales panel. None opens without a tap.

- Configure a verified HTTPS origin with `--dart-define=PV_STORE_ORIGIN=https://store.example.org` for account, product, receipt and restore flows. Replace the example with the publisher's service. Actual prices and availability come from the configured catalog and storefront. Missing configuration leaves direct profile import available.
- For a privately distributed Android APK, Windows or macOS build only, use `PV_DIRECT_DISTRIBUTION=true` and `PV_TELEGRAM_SALES=pvnetwork_bot` as Dart build defines. The internal workflow uses this sales bot unless the publisher sets a different PV_TELEGRAM_SALES repository variable. The public channel is separate. Changes require a rebuild. Plain builds omit both flags.
- In the direct build, the order button opens only the fixed HTTPS t.me address, with no imported URL, account ID, plan, VPN password or receipt. If the OS cannot open it, the user can copy the link. Returning from Telegram never grants an entitlement. The customer enters their purchased subscription link.
- For App Store or Google Play packaging omit both direct-sale defines. The iOS client always suppresses Telegram. Review applicable [Apple](https://developer.apple.com/app-store/review/guidelines/) and [Google Play](https://support.google.com/googleplay/android-developer/answer/9858738) requirements for each launch market. Store billing requires actual merchant accounts and server-side validation.
