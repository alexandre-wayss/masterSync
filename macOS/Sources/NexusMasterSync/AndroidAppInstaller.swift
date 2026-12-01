import CryptoKit
import Foundation
import NexusCore

/// Installing the complete Android app from the Mac over ADB, which Google Play Protect does not block (it blocks the
/// complete edition, with SMS and notification access, when it is installed from a browser or a chat app).
enum AndroidAppInstaller {
    enum Outcome: Equatable {
        case installed
        /// The app on the phone was signed with another key: it has to be removed (with its data) first.
        case signatureMismatch
        case failed(String)
    }

    static let releaseBase = URL(string: "https://github.com/masterCorehub/masterSync/releases/latest/download/")!
    /// The signed release first; the debug name is what releases built without the signing key carry.
    static let completeAppNames = ["MasterSync-Android-Completo.apk", "MasterSync-Android-Completo-debug.apk"]
    static let completePackage = "com.nexus.mastersync"
    static let directPackage = "com.nexus.mastersync.direct"

    /// The SHA-256 the release lists for [name] in its SHA256SUMS.txt.
    static func checksum(for name: String, in sums: String) -> String? {
        for line in sums.split(whereSeparator: \.isNewline) {
            let parts = line.split(whereSeparator: \.isWhitespace)
            guard parts.count == 2, parts[1].trimmingCharacters(in: CharacterSet(charactersIn: "*")) == name else { continue }
            let hex = parts[0].lowercased()
            return hex.count == 64 && hex.allSatisfy(\.isHexDigit) ? hex : nil
        }
        return nil
    }

    static func outcome(fromInstallOutput output: String) -> Outcome {
        if output.split(whereSeparator: \.isNewline).contains(where: { $0.trimmingCharacters(in: .whitespaces) == "Success" }) {
            return .installed
        }
        if output.contains("INSTALL_FAILED_UPDATE_INCOMPATIBLE") { return .signatureMismatch }
        if output.contains("INSTALL_FAILED_VERIFICATION_FAILURE") || output.contains("INSTALL_FAILED_ABORTED") {
            return .failed("O celular recusou a instalação. Desbloqueie a tela e, se aparecer um aviso do Play Protect, toque em Instalar mesmo assim.")
        }
        if output.contains("INSTALL_FAILED_INSUFFICIENT_STORAGE") { return .failed("Falta espaço no celular para instalar o app.") }
        return .failed("O celular não instalou o app. Confira a conexão pelo cabo e tente de novo.")
    }

    static func hasDirectApp(packageList: String) -> Bool {
        packageList.split(whereSeparator: \.isNewline).contains { $0.trimmingCharacters(in: .whitespaces) == "package:" + directPackage }
    }

    /// The command that opens the complete app on the phone straight in the QR reader, to pair it with the Mac.
    static let openForPairingCommand = "am start -n \(completePackage)/\(completePackage).MainActivity --ez read-qr true"

    /// How far a download is, as a whole percentage, or nil while the size is unknown.
    static func percent(received: Int64, expected: Int64) -> Int? {
        guard expected > 0 else { return nil }
        return Int(min(100, max(0, received * 100 / expected)))
    }

    /// Downloads the complete app from the latest release and checks it against the release's SHA256SUMS.txt.
    /// [progress] gets the percentage downloaded (nil while the size is unknown), once per whole percent.
    static func downloadCompleteApp(session: URLSession = .shared,
                                    progress: @escaping @Sendable (Int?) -> Void = { _ in }) async throws -> URL {
        let (sumsData, sumsResponse) = try await session.data(from: releaseBase.appendingPathComponent("SHA256SUMS.txt"))
        guard (sumsResponse as? HTTPURLResponse)?.statusCode == 200 else {
            throw NexusError.transfer("Não consegui ler a versão mais recente no GitHub. Confira a internet e tente de novo.")
        }
        let sums = String(decoding: sumsData, as: UTF8.self)
        guard let name = completeAppNames.first(where: { checksum(for: $0, in: sums) != nil }),
              let expected = checksum(for: name, in: sums) else {
            throw NexusError.transfer("A versão mais recente não tem o app completo do Android.")
        }
        let (target, response) = try await download(releaseBase.appendingPathComponent(name), session: session, progress: progress)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            try? FileManager.default.removeItem(at: target)
            throw NexusError.transfer("O download do app falhou. Tente de novo.")
        }
        let digest = SHA256.hash(data: try Data(contentsOf: target)).map { String(format: "%02x", $0) }.joined()
        guard digest == expected else {
            try? FileManager.default.removeItem(at: target)
            throw NexusError.transfer("O arquivo baixado não confere com a versão publicada. Nada foi instalado.")
        }
        return target
    }

    /// A download task whose progress is reported while it runs (the async `download(from:)` reports none).
    private static func download(_ url: URL, session: URLSession,
                                 progress: @escaping @Sendable (Int?) -> Void) async throws -> (URL, URLResponse) {
        final class Tracker: @unchecked Sendable {
            let lock = NSLock()
            var task: URLSessionDownloadTask?
            var observation: NSKeyValueObservation?
            var last: Int?? = .none
        }
        let tracker = Tracker()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<(URL, URLResponse), Error>) in
                let task = session.downloadTask(with: url) { location, response, error in
                    tracker.lock.withLock { tracker.observation?.invalidate() }
                    if let error { return continuation.resume(throwing: error) }
                    guard let location, let response else { return continuation.resume(throwing: URLError(.badServerResponse)) }
                    // The system deletes [location] when this handler returns: move it first.
                    let target = FileManager.default.temporaryDirectory.appendingPathComponent("masterSync-\(UUID().uuidString).apk")
                    do {
                        try FileManager.default.moveItem(at: location, to: target)
                        continuation.resume(returning: (target, response))
                    } catch {
                        continuation.resume(throwing: error)
                    }
                }
                let observation = task.observe(\.countOfBytesReceived) { task, _ in
                    let value = percent(received: task.countOfBytesReceived, expected: task.countOfBytesExpectedToReceive)
                    let changed = tracker.lock.withLock { () -> Bool in
                        if case .some(let last) = tracker.last, last == value { return false }
                        tracker.last = .some(value)
                        return true
                    }
                    if changed { progress(value) }
                }
                tracker.lock.withLock {
                    tracker.task = task
                    tracker.observation = observation
                }
                progress(nil)
                task.resume()
            }
        } onCancel: {
            tracker.lock.withLock { tracker.task }?.cancel()
        }
    }
}
