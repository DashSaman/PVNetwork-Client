#if os(macOS)
import FlutterMacOS
#else
import Flutter
#endif
import NetworkExtension
import Security

/// Personal VPN uses system certificate trust and EAP username/password.
/// The system receives a Keychain persistent reference, never a saved password string.
final class PVIkev2 {
    private let manager = NEVPNManager.shared()
    private var channel: FlutterMethodChannel?
    private var generation = 0
    private var reserved = false
    private let label = "PVNetwork IKEv2"

    func register(_ messenger: FlutterBinaryMessenger) {
        let control = FlutterMethodChannel(name: "com.pvnetwork.vpn/ikev2", binaryMessenger: messenger)
        channel = control
        control.setMethodCallHandler { [weak self] call, reply in
            guard let self = self else { reply(false); return }
            self.handle(call, reply)
        }
    }

    private var query: [String: Any] {
        var q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: (Bundle.main.bundleIdentifier ?? "") + ".ikev2",
            kSecAttrAccount as String: "system-vpn-eap"
        ]
        #if os(macOS)
        q[kSecUseDataProtectionKeychain as String] = true
        #endif
        return q
    }

    private func clearPassword() -> Bool {
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }

    private func storePassword(_ password: String) -> Data? {
        guard clearPassword() else { return nil }
        var attrs = query
        attrs[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        attrs[kSecValueData as String] = Data(password.utf8)
        attrs[kSecReturnPersistentRef as String] = true
        var item: CFTypeRef?
        guard SecItemAdd(attrs as CFDictionary, &item) == errSecSuccess else { return nil }
        return item as? Data
    }

    private func handle(_ call: FlutterMethodCall, _ reply: @escaping FlutterResult) {
        switch call.method {
        case "available":
            manager.loadFromPreferences { error in reply(error == nil) }
        case "stage":
            switch manager.connection.status {
            case .connected: reply("connected")
            case .connecting, .reasserting: reply("connecting")
            case .disconnecting: reply("disconnecting")
            default: reply("disconnected")
            }
        case "connect":
            guard let fields = call.arguments as? [String: String],
                  let server = fields["server"], let user = fields["username"],
                  let pass = fields["password"], !reserved, !pass.isEmpty, !user.isEmpty, !server.isEmpty,
                  manager.connection.status == .invalid || manager.connection.status == .disconnected,
                  manager.protocolConfiguration == nil || manager.localizedDescription == label
            else { reply(false); return }
            guard let ref = storePassword(pass) else { reply(false); return }
            reserved = true
            generation += 1
            let attempt = generation
            let settings = NEVPNProtocolIKEv2()
            settings.serverAddress = server
            settings.remoteIdentifier = server
            settings.localIdentifier = user
            settings.username = user
            settings.authenticationMethod = .none
            settings.useExtendedAuthentication = true
            settings.passwordReference = ref
            settings.disconnectOnSleep = false
            settings.deadPeerDetectionRate = .medium
            manager.localizedDescription = label
            manager.protocolConfiguration = settings
            manager.isEnabled = true
            manager.isOnDemandEnabled = false
            manager.saveToPreferences { [self] error in
                guard error == nil, attempt == generation else { reply(false); return }
                manager.loadFromPreferences { [self] error in
                    guard error == nil, attempt == generation else { reply(false); return }
                    do { try manager.connection.startVPNTunnel(); reply(true) }
                    catch { reply(false) }
                }
            }
        case "disconnect":
            generation += 1
            guard reserved else { reply(nil); return }
            manager.connection.stopVPNTunnel()
            finishStop(generation, 35, reply)
        default: reply(FlutterMethodNotImplemented)
        }
    }

    private func finishStop(_ attempt: Int, _ remaining: Int, _ reply: @escaping FlutterResult) {
        let failed = FlutterError(code: "stop-failed", message: nil, details: nil)
        guard generation == attempt, remaining > 0 else { reply(failed); return }
        if manager.connection.status != .invalid && manager.connection.status != .disconnected {
            DispatchQueue.main.asyncAfter(deadline: .now()+0.2) { [self] in
                finishStop(attempt, remaining-1, reply)
            }
            return
        }
        guard clearPassword() else { reply(failed); return }
        manager.loadFromPreferences { [self] error in
            guard error == nil, generation == attempt else { reply(failed); return }
            if manager.protocolConfiguration == nil { reserved = false; reply(nil); return }
            guard manager.localizedDescription == label else { reply(failed); return }
            manager.removeFromPreferences { [self] error in
                guard error == nil else { reply(failed); return }
                reserved = false
                reply(nil)
            }
        }
    }
}
