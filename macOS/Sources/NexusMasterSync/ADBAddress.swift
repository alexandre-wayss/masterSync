import Foundation
import Network

/// Rules for finding a phone's ADB again after its network address changed.
enum ADBAddress {
    /// The saved `IP:port` pointed at [host] instead; nil when there is nothing to change or either side is unusable.
    nonisolated static func rebased(_ saved: String?, onto host: String?) -> String? {
        guard let saved, let endpoint = ADBEndpoint(saved), let port = port(of: endpoint.address),
              !endpoint.address.hasPrefix("["),
              let host, let parsed = IPv4Address(host), isReachableTarget(parsed) else { return nil }
        let current = String(endpoint.address.dropLast(String(port).count + 1))
        return current == host ? nil : "\(host):\(port)"
    }

    /// Loopback, link-local and "any" are never where a phone's ADB answers.
    fileprivate nonisolated static func isReachableTarget(_ address: IPv4Address) -> Bool {
        let bytes = Array(address.rawValue)
        return !(bytes[0] == 127 || bytes[0] == 0 || (bytes[0] == 169 && bytes[1] == 254))
    }

    /// The address to try on attempt [attempt]: the phone's current IP first, then the saved address, alternating, so a
    /// setup where the MasterSync socket's IP is not the one ADB answers on keeps working.
    nonisolated static func candidate(saved: String?, host: String?, attempt: Int) -> String? {
        guard let fresh = rebased(saved, onto: host) else { return saved }
        return attempt % 2 == 0 ? fresh : saved
    }

    nonisolated static func port(of address: String?) -> Int? {
        guard let address, let separator = address.lastIndex(of: ":") else { return nil }
        return UInt16(address[address.index(after: separator)...]).flatMap { $0 > 0 ? Int($0) : nil }
    }

    /// Serials of phones on a cable that the Mac is allowed to use: state "device", and not a network address.
    nonisolated static func usbSerials(from devicesOutput: String) -> [String] {
        devicesOutput.split(whereSeparator: \.isNewline).compactMap { line in
            let fields = line.split(whereSeparator: \.isWhitespace)
            guard fields.count >= 2, fields[1] == "device", !fields[0].contains(":") else { return nil }
            return String(fields[0])
        }
    }
}

/// Connecting a phone over a cable first, then moving ADB to the network: no pairing code, no port to type.
enum ADBCableSetup {
    enum Plan: Equatable {
        case ready(serial: String)
        case noPhone
        case needsAuthorization(message: String)
        case severalPhones
    }

    nonisolated static let port = 5555

    nonisolated static func plan(devicesOutput: String) -> Plan {
        let cable = devicesOutput.split(whereSeparator: \.isNewline).compactMap { line -> (String, String)? in
            let fields = line.split(whereSeparator: \.isWhitespace)
            // Wi-Fi transports are "host:port" or, with wireless debugging, an mDNS name such as
            // "adb-SERIAL-xxxx._adb-tls-connect._tcp": neither is the cable.
            guard fields.count >= 2, !fields[0].contains(":"), !fields[0].contains("._adb"),
                  fields[0] != "List" else { return nil }
            return (String(fields[0]), String(fields[1]))
        }
        let ready = cable.filter { $0.1 == "device" }
        if ready.count > 1 { return .severalPhones }
        if let only = ready.first { return .ready(serial: only.0) }
        if cable.contains(where: { $0.1 == "unauthorized" }) {
            return .needsAuthorization(message: "Olhe a tela do celular e toque em Permitir depuração USB (marque Sempre permitir neste computador). Depois tente de novo.")
        }
        return .noPhone
    }

    /// The first usable IPv4 address in the output of `ip -f inet addr show wlan0`.
    nonisolated static func wifiHost(fromIPOutput output: String) -> String? {
        for line in output.split(whereSeparator: \.isNewline) {
            let fields = line.split(whereSeparator: \.isWhitespace)
            guard let index = fields.firstIndex(of: "inet"), fields.indices.contains(index + 1) else { continue }
            let host = String(fields[index + 1].split(separator: "/").first ?? "")
            if let parsed = IPv4Address(host), ADBAddress.isReachableTarget(parsed) { return host }
        }
        return nil
    }

    nonisolated static func isUsableHost(_ host: String?) -> Bool {
        host.flatMap(IPv4Address.init).map(ADBAddress.isReachableTarget) ?? false
    }

    nonisolated static func address(host: String) -> String { "\(host):\(port)" }
}

/// What to do after the Wi-Fi ADB connection to a known phone failed [failures] times in a row.
enum ADBRecovery {
    enum Step: Equatable {
        case retry(status: String)
        case repairOverUSB(status: String, key: String)
        case waitForCable(status: String)
    }

    nonisolated static func repairKey(serial: String, address: String?) -> String { "\(serial)|\(address ?? "")" }

    /// Restarting a phone's ADB drops everything else using the cable, so it is done once per cable and address, and only
    /// when the phone is actually on this network (otherwise it cannot help).
    nonisolated static func next(failures: Int, usbSerial: String?, hostKnown: Bool, address: String?,
                                 repairedFor: String?) -> Step {
        if failures < 2 { return .retry(status: "Procurando o celular nesta rede…") }
        guard let usbSerial else {
            return .waitForCable(status: "Não achei o ADB do celular nesta rede. Conecte o cabo uma vez: o Mac reativa sozinho.")
        }
        guard hostKnown else {
            return .retry(status: "Abra o MasterSync no celular, conectado à mesma rede do Mac.")
        }
        let key = repairKey(serial: usbSerial, address: address)
        if key == repairedFor {
            return .retry(status: "O celular está no cabo, mas não respondeu pelo Wi-Fi. Confira se o celular e o Mac estão na mesma rede.")
        }
        return .repairOverUSB(status: "Reativando o ADB do celular pelo cabo…", key: key)
    }
}

extension ADBClipboardSession {
    /// `adb tcpip` arguments, or nil when the serial or port could not be what a phone and ADB use.
    nonisolated static func tcpipArguments(serial: String, port: Int) -> [String]? {
        guard !serial.isEmpty, serial.allSatisfy({ $0.isLetter || $0.isNumber || "._-".contains($0) }),
              (1024...65535).contains(port) else { return nil }
        return ["-s", serial, "tcpip", String(port)]
    }
}
