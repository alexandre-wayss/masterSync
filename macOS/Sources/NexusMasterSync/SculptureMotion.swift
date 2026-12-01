import Foundation
import simd

enum SculptureAnimation: String, CaseIterable {
    static let preference = "editorial-sculpture-animation"
    case full, gentle, off

    var label: String {
        switch self {
        case .full: "Completa"
        case .gentle: "Suave"
        case .off: "Desativada"
        }
    }

    func respecting(reduceMotion: Bool) -> Self { reduceMotion ? .off : self }
    var amplitude: Float { self == .full ? 1 : self == .gentle ? 0.36 : 0 }

    func frameRate(active: Bool) -> Int {
        switch self {
        case .full: active ? 60 : 30
        case .gentle: active ? 30 : 20
        case .off: 0
        }
    }
}

/// Owned by the app, so switching sections or hiding the window never replays the entrance.
@MainActor
final class SculptureEntrance {
    private var seen = false

    func consume() -> Bool {
        guard !seen else { return false }
        seen = true
        return true
    }
}

enum SculptureEvent: Int {
    case notice, clipboard, sms, connected, transferComplete, error
    case quickControl, torchOn, torchOff, scanRequested, scanReceived, photoReceived

    // The raw value identifies the light pattern in Metal. Priority is independent of that value.
    var priority: Int {
        switch self {
        case .error: 7
        case .scanReceived, .photoReceived: 6
        case .transferComplete: 5
        case .torchOn, .torchOff: 4
        case .quickControl, .scanRequested: 3
        case .connected: 4
        case .notice, .clipboard, .sms: rawValue
        }
    }

    var duration: Double {
        switch self {
        case .notice: 0.68
        case .clipboard, .sms: 0.76
        case .connected: 0.88
        case .transferComplete: 0.92
        case .error: 1.05
        case .quickControl: 0.54
        case .torchOn, .torchOff: 0.72
        case .scanRequested, .photoReceived: 0.62
        case .scanReceived: 0.94
        }
    }

    var light: Float {
        switch self {
        case .notice: 0.50
        case .clipboard: 0.39
        case .sms: 0.56
        case .connected: 0.68
        case .transferComplete: 0.76
        case .error: -0.32
        case .quickControl: 0.43
        case .torchOn: 0.85
        case .torchOff: -0.43
        case .scanRequested: 0.44
        case .scanReceived, .photoReceived: 0.82
        }
    }

    var color: SIMD3<Float> {
        switch self {
        case .connected, .transferComplete: SIMD3(0.25, 0.91, 0.66)
        case .scanRequested, .scanReceived: SIMD3(0.70, 0.43, 1)
        case .torchOn, .torchOff: SIMD3(1, 0.67, 0.24)
        case .notice, .sms: SIMD3(0.95, 0.48, 0.80)
        case .clipboard: SIMD3(0.24, 0.86, 0.85)
        case .photoReceived: SIMD3(0.43, 0.70, 1)
        case .quickControl: SIMD3(0.46, 0.72, 1)
        case .error: SIMD3(1, 0.30, 0.34)
        }
    }
}

struct SculptureMotion {
    static let entranceDuration = 1.75

    struct Pose {
        let tilt: SIMD2<Float>
        let roll: Float
        let drift: Float
        let twist: Float
        let gap: Float
        let fit: Float
        let effect: SIMD2<Float>
        let path: Float
        let sheen: Float
        let transfer: SIMD2<Float>
        let particlePhase: Float
        let scanner: SIMD2<Float>
        let orbit: Float
        let eventColor: SIMD3<Float>
        let active: Bool
    }

    private struct Accent {
        let kind: SculptureEvent
        let start: Double
        var interrupted: Double?
    }

    private var elapsed = 0.0
    private var lastFrame: Double?
    private var entrance = false
    private var accent: Accent?
    private var nextAccent: SculptureEvent?
    private var gap: Float = 0.29
    private var pointer = SIMD2<Float>.zero
    private var tilt = SIMD2<Float>.zero
    private var progress: Float = 0
    private var particles: Float = 0
    private var media: Float = 0
    private var charge: Float = 0
    private var connecting: Float = 0
    private var scanner: Float = 0
    private var camera: Float = 0
    private var orbit: Float = 0

    mutating func begin(entrance: Bool) { self.entrance = entrance }

    mutating func suspend() {
        lastFrame = nil
        pointer = .zero
        accent = nil
        nextAccent = nil
    }

    mutating func reset(gap: Float, fraction: Float = 0) {
        self.gap = gap
        progress = fraction
        particles = 0
        media = 0
        charge = 0
        connecting = 0
        scanner = 0
        camera = 0
        orbit = 0
        tilt = .zero
        suspend()
    }

    mutating func resetProgress(_ fraction: Float) { progress = fraction }

    mutating func setPointer(_ position: SIMD2<Float>) { pointer = position }

    mutating func receive(_ kind: SculptureEvent) {
        guard var current = accent else {
            accent = Accent(kind: kind, start: elapsed)
            return
        }
        // One visible accent and one pending priority event keep bursts from stacking light.
        guard kind.priority > current.kind.priority ||
            (kind.priority == current.kind.priority && kind != current.kind) else { return }
        if let nextAccent, nextAccent.priority > kind.priority || nextAccent == kind { return }
        if current.interrupted == nil { current.interrupted = elapsed }
        accent = current
        nextAccent = kind
    }

    mutating func sample(at time: Double, mode: SculptureAnimation, targetGap: Float, isConnecting: Bool,
                         fraction: Float, transferring: Bool, charging: Bool, mediaSpeed: Float,
                         scanning: Bool = false, takingPhoto: Bool = false, verifyingTransfer: Bool = false) -> Pose {
        guard mode != .off else {
            // Connection remains readable next to the chrome mark without moving its silhouette.
            reset(gap: 0.025)
            entrance = false
            return Pose(tilt: .zero, roll: 0, drift: 0, twist: 0, gap: 0.025, fit: 0.47,
                        effect: .zero, path: 0, sheen: 0, transfer: .zero, particlePhase: 0,
                        scanner: .zero, orbit: 0, eventColor: .zero, active: false)
        }

        let dt = lastFrame.map { min(0.10, max(0, time - $0)) } ?? 0
        lastFrame = time
        elapsed += dt
        let follow = Float(1 - exp(-dt / 0.16))
        let settle = Float(1 - exp(-dt / 0.24))
        gap += (targetGap - gap) * settle
        tilt += (pointer - tilt) * follow
        if transferring || scanning || verifyingTransfer { progress += (fraction - progress) * follow }
        let orbitTarget: Float = scanning ? 0 : verifyingTransfer ? 0.52 : transferring ? 1 : 0
        orbit += (orbitTarget - orbit) * settle
        if orbitTarget == 0, orbit < 0.01 { orbit = 0 }
        let particleBlend = Float(1 - exp(-dt / 0.055))
        particles += ((transferring ? 1 : 0) - particles) * particleBlend
        if !transferring, particles < 0.01 { particles = 0 }
        media += (mediaSpeed - media) * settle
        charge += ((charging ? 1 : 0) - charge) * settle
        connecting += ((isConnecting ? 1 : 0) - connecting) * settle
        scanner += ((scanning ? 1 : 0) - scanner) * follow
        camera += ((takingPhoto ? 1 : 0) - camera) * settle

        if let current = accent {
            let naturallyFinished = elapsed - current.start >= current.kind.duration
            let faded = current.interrupted.map { elapsed - $0 >= 0.12 } ?? false
            if naturallyFinished || faded {
                accent = nextAccent.map { Accent(kind: $0, start: elapsed) }
                nextAccent = nil
            }
        }
        let event = accent?.kind
        let eventPhase = accent.map { Float((elapsed - $0.start) / $0.kind.duration) } ?? 0
        let fade = accent?.interrupted.map { 1 - Self.ease(Float((elapsed - $0) / 0.12)) } ?? 1
        let strength = Self.ease(eventPhase / 0.18) * (1 - Self.ease((eventPhase - 0.32) / 0.68)) * fade
        let error = event == .error ? strength : 0

        let entry = entrance ? Float(elapsed / Self.entranceDuration) : 1
        let assembly = 1 - Self.ease(entry)
        let idle = Self.ease(entry / 0.85) * mode.amplitude * (1 - 0.5 * error)
        let t = Float(elapsed)
        let pitch = idle * (0.064 * sin(t * 0.68) + 0.028 * media * sin(t * 2.5))
        let yaw = idle * (0.085 * sin(t * 0.49) + 0.035 * connecting * sin(t * 1.9))
        let rotation = SIMD2(pitch, yaw) + tilt * SIMD2(0.14, 0.22) * mode.amplitude
            + SIMD2(0.32, -0.52) * assembly * mode.amplitude
        let spread = (0.43 * assembly + 0.12 * error) * mode.amplitude
        let speed = simd_length_squared(pointer - tilt)
        let busy = entry < 1 || event != nil || transferring || particles > 0 || speed > 0.0004 || abs(targetGap - gap) > 0.003
        return Pose(
            tilt: rotation, roll: idle * 0.043 * sin(t * 0.85) - 0.20 * assembly * mode.amplitude,
            drift: idle * (0.044 * sin(t * 0.91) + media * 0.016 * sin(t * 2.3)),
            twist: idle * (0.055 * sin(t * 0.81) + connecting * 0.055) + 0.34 * assembly * mode.amplitude,
            gap: gap + spread, fit: 0.47 - mode.amplitude * (0.058 * assembly + 0.022 * error),
            effect: SIMD2(Float(event?.rawValue ?? 0), (event?.light ?? 0) * strength * mode.amplitude),
            path: eventPhase,
            sheen: idle * (0.017 * sin(t * 0.77) + 0.09 * charge * pow(0.5 + 0.5 * sin(t * 1.35), 3) + 0.065 * camera * sin(t * 2.0)),
            transfer: SIMD2(progress, particles * mode.amplitude * (0.38 + 0.62 * progress) * (1 - 0.7 * error) * (1 - scanner)),
            particlePhase: (t * 0.9).truncatingRemainder(dividingBy: 1),
            scanner: SIMD2(progress, scanner * idle), orbit: orbit * mode.amplitude,
            eventColor: event?.color ?? .zero, active: busy)
    }

    private static func ease(_ value: Float) -> Float {
        let t = min(1, max(0, value))
        return t * t * (3 - 2 * t)
    }
}
