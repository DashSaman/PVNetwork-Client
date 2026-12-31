import NetworkExtension
import OpenVPNAdapter

extension NEPacketTunnelFlow: OpenVPNAdapterPacketFlow {}

final class PacketTunnelProvider: NEPacketTunnelProvider, OpenVPNAdapterDelegate {
    private lazy var engine = OpenVPNAdapter()
    private var packet: PVPacketFlow?
    private var start: ((Error?) -> Void)?
    private var stop: (() -> Void)?
    private var connectedAt: Date?
    private var failure: NSError { NSError(domain: "com.pvnetwork.vpn.OpenVPN", code: 1) }

    override func startTunnel(options: [String: NSObject]?, completionHandler: @escaping (Error?) -> Void) {
        guard var data = options?["config"] as? Data, !data.isEmpty else { completionHandler(failure); return }
        if options?["engine"] as? String == "xray" {
            let flow = PVPacketFlow(self)
            packet = flow
            flow.start(data, completion: completionHandler)
            return
        }
        engine.delegate = self
        let config = OpenVPNConfiguration()
        if !String(decoding: data, as: UTF8.self).contains("<cert>") {
            data.append(Data("\nclient-cert-not-required\n".utf8))
        }
        config.fileContent = data
        config.tunPersist = false
        if let key = options?["privateKeyPassword"] as? String { config.privateKeyPassword = key }
        do {
            let properties = try engine.apply(configuration: config)
            if !properties.autologin {
                guard let user = options?["username"] as? String, let pass = options?["password"] as? String
                    else { completionHandler(failure); return }
                let auth = OpenVPNCredentials()
                auth.username = user
                auth.password = pass
                try engine.provide(credentials: auth)
            }
        } catch { completionHandler(failure); return }
        start = completionHandler
        engine.connect(using: packetFlow)
    }

    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        if let flow = packet {
            flow.stop { [weak self] in
                self?.packet = nil
                completionHandler()
            }
            return
        }
        stop = completionHandler
        engine.disconnect()
    }

    override func handleAppMessage(_ data: Data, completionHandler: ((Data?) -> Void)? = nil) {
        if let flow = packet { flow.message(data, completion: completionHandler); return }
        guard data == Data("stats".utf8) else { completionHandler?(nil); return }
        let counters = engine.interfaceStatistics
        let status: [String: Any] = ["byte_in": counters.bytesIn, "byte_out": counters.bytesOut,
          "connected_on": Int64((connectedAt?.timeIntervalSince1970 ?? 0) * 1000)]
        completionHandler?(try? JSONSerialization.data(withJSONObject: status))
    }

    func openVPNAdapter(_ adapter: OpenVPNAdapter,
        configureTunnelWithNetworkSettings settings: NEPacketTunnelNetworkSettings?,
        completionHandler: @escaping (Error?) -> Void) {
        settings?.dnsSettings?.matchDomains = [""]
        setTunnelNetworkSettings(settings, completionHandler: completionHandler)
    }

    func openVPNAdapter(_ adapter: OpenVPNAdapter, handleEvent event: OpenVPNAdapterEvent, message: String?) {
        switch event {
        case .connected:
            connectedAt = Date()
            reasserting = false
            let handler = start
            start = nil
            handler?(nil)
        case .reconnecting: reasserting = true
        case .disconnected: finish()
        default: break
        }
    }

    private func finish() {
        let pending = start
        let stopping = stop
        start = nil
        stop = nil
        connectedAt = nil
        pending?(failure)
        if let handler = stopping { handler() }
        else if pending == nil { cancelTunnelWithError(failure) }
    }

    func openVPNAdapter(_ adapter: OpenVPNAdapter, handleError error: Error) {
        if (error as NSError).userInfo[OpenVPNAdapterErrorFatalKey] as? Bool == true { finish() }
    }
    func openVPNAdapter(_ adapter: OpenVPNAdapter, handleLogMessage message: String) {
        // Never forward native logs or imported credentials to shared storage.
    }
}
