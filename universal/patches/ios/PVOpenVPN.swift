#if os(macOS)
import FlutterMacOS
#else
import Flutter
#endif
import NetworkExtension

/// Only the provider ID and display label are saved in Network Extension
/// preferences. Pass profile data and credentials in transient start options.
final class PVOpenVPN {
    private let ike = PVIkev2()
    private let provider = (Bundle.main.bundleIdentifier ?? "") + ".OpenVPN"
    private var manager: NETunnelProviderManager?
    private var channel: FlutterMethodChannel?
    private var generation = 0

    func register(_ registrar: FlutterPluginRegistrar) {
        #if os(macOS)
        let messenger = registrar.messenger
        #else
        let messenger = registrar.messenger()
        #endif
        ike.register(messenger)
        let control = FlutterMethodChannel(name: "com.pvnetwork.vpn/openvpn", binaryMessenger: messenger)
        channel = control
        control.setMethodCallHandler { [weak self] call, reply in
            guard let self = self else { reply(FlutterError(code: "engine-unavailable", message: nil, details: nil)); return }
            self.handle(call, reply)
        }
    }

    private func handle(_ call: FlutterMethodCall, _ reply: @escaping FlutterResult) {
        switch call.method {
        case "available":
            let observed = generation
            NETunnelProviderManager.loadAllFromPreferences { [weak self] managers, error in
                guard let self = self, error == nil else { reply(false); return }
                let existing = managers?.first {
                    ($0.protocolConfiguration as? NETunnelProviderProtocol)?.providerBundleIdentifier == self.provider
                }
                if observed == self.generation && self.manager == nil { self.manager = existing }
                let folder = Bundle.main.builtInPlugInsURL?.appendingPathComponent("PVOpenVPN.appex")
                reply(folder.flatMap { Bundle(url: $0)?.bundleIdentifier } == self.provider)
            }
        case "stage":
            switch manager?.connection.status ?? .invalid {
            case .connected: reply("connected")
            case .connecting, .reasserting: reply("connecting")
            case .disconnecting: reply("disconnecting")
            default: reply("disconnected")
            }
        case "status", "probe", "reset":
            guard let session = manager?.connection as? NETunnelProviderSession else { reply(nil); return }
            do {
                let command = call.method == "status" ? "stats" : call.method
                try session.sendProviderMessage(Data(command.utf8)) { data in
                    reply(data.flatMap { String(data: $0, encoding: .utf8) })
                }
            } catch { reply(nil) }
        case "disconnect":
            generation += 1
            manager?.connection.stopVPNTunnel()
            reply(nil)
        case "connect":
            guard let input = call.arguments as? [String: Any], let config = input["config"] as? String else {
                reply(false); return
            }
            let state = manager?.connection.status ?? .invalid
            guard state == .invalid || state == .disconnected else { reply(false); return }
            generation += 1
            let attempt = generation
            let manager = self.manager ?? NETunnelProviderManager()
            self.manager = manager
            let settings = NETunnelProviderProtocol()
            settings.providerBundleIdentifier = provider
            settings.serverAddress = "PVNetwork"
            settings.disconnectOnSleep = false
            manager.protocolConfiguration = settings
            manager.localizedDescription = "PVNetwork"
            manager.isEnabled = true
            var options: [String: NSObject] = ["config": Data(config.utf8) as NSData]
            if input["engine"] as? String == "xray" { options["engine"] = "xray" as NSString }
            for key in ["username","password","privateKeyPassword"] {
                if let value = input[key] as? String, !value.isEmpty { options[key] = value as NSString }
            }
            manager.saveToPreferences { [weak self] error in
                guard error == nil, self?.generation == attempt else { reply(false); return }
                manager.loadFromPreferences { [weak self] error in
                    guard error == nil, self?.generation == attempt else { reply(false); return }
                    do { try manager.connection.startVPNTunnel(options: options); reply(true) }
                    catch { reply(false) }
                }
            }
        default: reply(FlutterMethodNotImplemented)
        }
    }
}
