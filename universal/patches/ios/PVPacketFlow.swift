import NetworkExtension
import Darwin

/// Only the public NEPacketTunnelFlow API crosses the OS boundary. Both queues
/// are bounded by back pressure (one pending read per direction).
final class PVPacketFlow {
    private weak var provider: NEPacketTunnelProvider?
    private let worker = DispatchQueue(label: "com.pvnetwork.vpn.packet-control")
    private let output = DispatchQueue(label: "com.pvnetwork.vpn.packet-output")
    private let failure = NSError(domain: "com.pvnetwork.vpn.packet", code: 1)
    private var session: UInt64 = 0
    private var pending: ((Error?) -> Void)?
    private var closed = false

    init(_ provider: NEPacketTunnelProvider) { self.provider = provider }

    func start(_ config: Data, completion: @escaping (Error?) -> Void) {
        worker.async { [self] in
            guard !closed, session == 0, let provider = provider else { completion(failure); return }
            var input = config
            let id = input.withUnsafeMutableBytes { (b: UnsafeMutableRawBufferPointer) in
                PVStart(b.baseAddress, Int32(b.count))
            }
            guard id != 0 else { completion(failure); return }
            session = id
            pending = completion
            let settings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: "198.18.0.1")
            let ppp = (id >> 63) != 0
            func dotted(_ address: UInt32) -> String {
                [24, 16, 8, 0].map { String((address >> $0) & 255) }.joined(separator: ".")
            }
            let assigned = PVAddress(id, 0)
            let resolver = PVAddress(id, 1)
            if ppp && (assigned == 0 || resolver == 0) { close(); return }
            let v4 = NEIPv4Settings(addresses: [ppp ? dotted(assigned) : "198.18.0.2"],
                                    subnetMasks: [ppp ? "255.255.255.255" : "255.255.255.252"])
            v4.includedRoutes = [NEIPv4Route.default()]
            settings.ipv4Settings = v4
            let v6 = NEIPv6Settings(addresses: ["fd42:7076:6e65::2"], networkPrefixLengths: [126])
            v6.includedRoutes = [NEIPv6Route.default()]
            settings.ipv6Settings = v6
            // PPP uses its negotiated resolver. The default v6 route is
            // retained to keep unsupported IPv6 off the underlying network.
            let dns = NEDNSSettings(servers: [ppp ? dotted(resolver) : "198.18.0.1"])
            dns.matchDomains = [""]
            settings.dnsSettings = dns
            settings.mtu = NSNumber(value: ppp ? 1400 : 1500)
            provider.setTunnelNetworkSettings(settings) { [weak self] error in
                guard let flow = self else { return }
                flow.worker.async {
                    guard flow.session == id, let done = flow.pending else { return }
                    flow.pending = nil
                    if error != nil {
                        flow.close()
                        done(flow.failure)
                        return
                    }
                    flow.receive(id)
                    flow.output.async { flow.transmit(id) }
                    done(nil)
                }
            }
        }
    }

    private func receive(_ id: UInt64) {
        provider?.packetFlow.readPackets { [weak self] packets, _ in
            guard let flow = self else { return }
            flow.worker.async {
                guard flow.session == id else { return }
                for var packet in packets where packet.count <= 1500 {
                    _ = packet.withUnsafeMutableBytes { (b: UnsafeMutableRawBufferPointer) in
                        PVInput(id, b.baseAddress, Int32(b.count))
                    }
                }
                flow.receive(id)
            }
        }
    }

    private func transmit(_ id: UInt64) {
        var buffer = [UInt8](repeating: 0, count: 1500)
        while true {
            let count = buffer.withUnsafeMutableBytes { (b: UnsafeMutableRawBufferPointer) in
                PVOutput(id, b.baseAddress, Int32(b.count))
            }
            guard count > 0 else { break }
            let family: Int32 = buffer[0] >> 4 == 6 ? AF_INET6 : AF_INET
            let packet = Data(buffer.prefix(Int(count)))
            let sent = worker.sync {
                session == id && provider?.packetFlow.writePackets([packet], withProtocols: [NSNumber(value: family)]) == true
            }
            if !sent { break }
        }
        worker.async { [self] in
            if session == id {
                close()
                provider?.cancelTunnelWithError(failure)
            }
        }
    }

    private func close() {
        closed = true
        if session != 0 {
            session = 0
            PVStop()
        }
        let done = pending
        pending = nil
        done?(failure)
    }

    func stop(_ completion: @escaping () -> Void) {
        worker.async { [self] in close(); completion() }
    }

    func message(_ command: Data, completion: ((Data?) -> Void)?) {
        worker.async { [self] in
            guard session != 0 else { completion?(nil); return }
            switch String(decoding: command, as: UTF8.self) {
            case "stats":
                let stats = ["byte_in": PVDown(), "byte_out": PVUp()]
                completion?(try? JSONSerialization.data(withJSONObject: stats))
            case "reset":
                PVReset()
                completion?(Data())
            case "probe":
                DispatchQueue.global(qos: .utility).async { completion?(Data(String(PVProbe()).utf8)) }
            default: completion?(nil)
            }
        }
    }
}
