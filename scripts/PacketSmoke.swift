import Foundation

// Run only on a disposable macOS builder. Use the actual C archive and Swift
// import surface linked into the extension. All packets go to a local fixture.
let port = Int(CommandLine.arguments[1])!
precondition((1...65535).contains(port))
var config = Data("""
{"log":{"loglevel":"none"},"inbounds":[{"tag":"tun-in","protocol":"tun","settings":{"name":"pvpacket","mtu":1500}}],"outbounds":[{"protocol":"freedom","tag":"proof","settings":{"redirect":"127.0.0.1:\(port)","finalRules":[{"action":"allow","ip":["127.0.0.1/32"]}]}}]}
""".utf8)
for cycle in 1...3 {
    let id = config.withUnsafeMutableBytes { (b: UnsafeMutableRawBufferPointer) in
        PVStart(b.baseAddress, Int32(b.count))
    }
    precondition(id != 0)
    let message = Array("PV-apple-\(cycle)".utf8)
    var ip: [UInt8] = [69, 0, 0, UInt8(message.count+28), 0, 0, 0, 0, 64, 17, 0, 0,
                       198, 18, 0, 2, 192, 0, 2, 1]
    var sum = 0
    for i in stride(from: 0, to: 20, by: 2) {
        sum += Int(ip[i]) * 256 + Int(ip[i+1])
    }
    while sum > 65535 { sum = (sum & 65535) + (sum >> 16) }
    ip[10] = UInt8((65535 - sum) >> 8)
    ip[11] = UInt8((65535 - sum) & 255)
    ip += [140, 160, 121, 34, 0, UInt8(message.count+8), 0, 0]
    ip += message
    let ok = ip.withUnsafeMutableBytes { (b: UnsafeMutableRawBufferPointer) in
        PVInput(id, b.baseAddress, Int32(b.count))
    }
    precondition(ok == 1)
    var buffer = [UInt8](repeating: 0, count: 1500)
    let count = buffer.withUnsafeMutableBytes { (b: UnsafeMutableRawBufferPointer) in
        PVOutput(id, b.baseAddress, Int32(b.count))
    }
    let reply = Array("reply-PV-apple-\(cycle)".utf8)
    precondition(Int(count) == reply.count + 28 && Array(buffer[28..<Int(count)]) == reply)
    PVStop()
    let stale = ip.withUnsafeMutableBytes { (b: UnsafeMutableRawBufferPointer) in
        PVInput(id, b.baseAddress, Int32(b.count))
    }
    precondition(stale == 0)
    print("Packet archive cycle \(cycle) passed Swift to Go and back")
}
