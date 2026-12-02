import AppKit
import Combine
import MetalKit
import SwiftUI

enum SculptureViewport {
    static let scroll = "editorial-sculpture-viewport"

    static func isVisible(_ frame: CGRect, height: CGFloat) -> Bool {
        frame.width > 0 && frame.height > 0 && height > 0 && frame.maxY > 0 && frame.minY < height
    }
}

private struct EditorialFrame {
    var camera: SIMD4<Float>
    var state: SIMD4<Float>
    var movement: SIMD4<Float>
    var accent: SIMD4<Float>
    var scanner: SIMD4<Float>
    var orbit: SIMD4<Float>
    var eventColor: SIMD4<Float>
}

private enum SculptureError: Error {
    case resource, invalidMesh, pipeline
}

// Metal's buffer is not declared Sendable. It is filled once in the loader and used only as vertex input.
private struct SculptureResources: @unchecked Sendable {
    let device: MTLDevice
    let queue: MTLCommandQueue
    let bodyPipeline: MTLRenderPipelineState
    let sparkPipeline: MTLRenderPipelineState
    let orbitPipeline: MTLRenderPipelineState
    let depth: MTLDepthStencilState
    let sparkDepth: MTLDepthStencilState
    let orbitDepth: MTLDepthStencilState
    let vertices: MTLBuffer
    let counts: [Int]
    let guide: [[SIMD3<Float>]]

    init(device: MTLDevice) throws {
        self.device = device
        let bundle = Bundle.main.url(forResource: "NexusMasterSync_NexusMasterSync", withExtension: "bundle")
            .flatMap(Bundle.init(url:)) ?? .module
        guard let queue = device.makeCommandQueue(),
              let meshURL = bundle.url(forResource: "escultura", withExtension: "mesh", subdirectory: "EditorialAssets"),
              let shaderURL = bundle.url(forResource: "Chrome", withExtension: "metal", subdirectory: "EditorialAssets")
        else { throw SculptureError.resource }
        self.queue = queue
        let data = try Data(contentsOf: meshURL)
        guard data.count > 8 else { throw SculptureError.invalidMesh }
        let lengths = data.withUnsafeBytes { source in
            (0..<2).map { Int(UInt32(littleEndian: source.loadUnaligned(fromByteOffset: $0 * 4, as: UInt32.self))) }
        }
        let vertexStride = 7 * MemoryLayout<Float>.stride
        let vertexBytes = lengths.reduce(0, +) * vertexStride
        guard lengths.allSatisfy({ $0 > 0 && $0.isMultiple(of: 3) }), data.count == vertexBytes + 8 else {
            throw SculptureError.invalidMesh
        }
        counts = lengths
        guard let buffer = data.withUnsafeBytes({ source in
            source.baseAddress.flatMap { device.makeBuffer(bytes: $0.advanced(by: 8), length: vertexBytes, options: .storageModeShared) }
        }) else { throw SculptureError.invalidMesh }
        vertices = buffer

        // Reuse the blade's actual vertex path as the guide, one point for each band.
        var guides = Array(repeating: Array(repeating: SIMD3<Float>.zero, count: 65), count: 2)
        var filled = Array(repeating: Set<Int>(), count: 2)
        data.withUnsafeBytes { source in
            for vertex in 0..<lengths.reduce(0, +) {
                let base = 8 + vertex * vertexStride
                let rawT = source.loadUnaligned(fromByteOffset: base + 24, as: Float.self)
                let index = min(64, max(0, Int((rawT * 64).rounded())))
                let side = vertex < lengths[0] ? 0 : 1
                guard filled[side].insert(index).inserted else { continue }
                guides[side][index] = SIMD3(
                    source.loadUnaligned(fromByteOffset: base, as: Float.self),
                    source.loadUnaligned(fromByteOffset: base + 4, as: Float.self),
                    source.loadUnaligned(fromByteOffset: base + 8, as: Float.self))
            }
        }
        guide = guides

        let library = try device.makeLibrary(source: String(contentsOf: shaderURL, encoding: .utf8), options: nil)
        func pipeline(_ vertex: String, _ fragment: String, blend: Bool) throws -> MTLRenderPipelineState {
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = library.makeFunction(name: vertex)
            descriptor.fragmentFunction = library.makeFunction(name: fragment)
            descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
            descriptor.depthAttachmentPixelFormat = .depth32Float_stencil8
            descriptor.stencilAttachmentPixelFormat = .depth32Float_stencil8
            descriptor.colorAttachments[0].isBlendingEnabled = blend
            if blend {
                descriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
                descriptor.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
                // The effects tint an opaque stage; keep its existing alpha for AppKit.
                descriptor.colorAttachments[0].sourceAlphaBlendFactor = .zero
                descriptor.colorAttachments[0].destinationAlphaBlendFactor = .one
            }
            return try device.makeRenderPipelineState(descriptor: descriptor)
        }
        bodyPipeline = try pipeline("ribbon_vertex", "ribbon_fragment", blend: false)
        sparkPipeline = try pipeline("spark_vertex", "spark_fragment", blend: true)
        orbitPipeline = try pipeline("orbit_vertex", "orbit_fragment", blend: true)
        let zBuffer = MTLDepthStencilDescriptor()
        zBuffer.depthCompareFunction = .less
        zBuffer.isDepthWriteEnabled = true
        let mark = MTLStencilDescriptor()
        mark.stencilCompareFunction = .always
        mark.depthStencilPassOperation = .replace
        zBuffer.frontFaceStencil = mark
        zBuffer.backFaceStencil = mark
        // Reuse the depth/stencil texture to confine spark fragments to pixels occupied by chrome.
        let sparkTest = MTLDepthStencilDescriptor()
        sparkTest.depthCompareFunction = .lessEqual
        let clip = MTLStencilDescriptor()
        clip.stencilCompareFunction = .equal
        sparkTest.frontFaceStencil = clip
        sparkTest.backFaceStencil = clip
        let orbitTest = MTLDepthStencilDescriptor()
        orbitTest.depthCompareFunction = .lessEqual
        guard let depth = device.makeDepthStencilState(descriptor: zBuffer),
              let sparkDepth = device.makeDepthStencilState(descriptor: sparkTest),
              let orbitDepth = device.makeDepthStencilState(descriptor: orbitTest) else { throw SculptureError.pipeline }
        self.depth = depth
        self.sparkDepth = sparkDepth
        self.orbitDepth = orbitDepth
    }
}

private enum SculptureResourceCache {
    // Compile once off the main thread. Returning to the Overview only creates a new motion controller.
    static let load = Task.detached(priority: .userInitiated) {
        guard let device = MTLCreateSystemDefaultDevice() else { return nil as SculptureResources? }
        return try? SculptureResources(device: device)
    }
}

/// The sculpture as a still picture, for snapshots (the README pictures and the render tests).
@MainActor
enum SculptureStill {
    private static let renderer: SculptureRenderer? = MTLCreateSystemDefaultDevice()
        .flatMap { try? SculptureResources(device: $0) }.map(SculptureRenderer.init(resources:))
    private static var cache: [String: CGImage] = [:]

    static func image(width: Int, height: Int, dark: Bool) -> CGImage? {
        let key = "\(width)x\(height)-\(dark)"
        if let image = cache[key] { return image }
        let image = renderer?.still(width: width, height: height, dark: dark)
        cache[key] = image
        return image
    }
}

@MainActor
private final class SculptureRenderer: NSObject, MTKViewDelegate {
    private let resources: SculptureResources
    private weak var view: SculptureMetalView?
    private var state: EditorialSculptureState?
    private var dark = false
    private var mode = SculptureAnimation.off
    private var motion = SculptureMotion()
    private var launch: SculptureEntrance?
    private var started = false
    private var events: AnyCancellable?
    private var sendsFile = false
    private var particlePoints = Array(repeating: SIMD4<Float>.zero, count: 6)
    private let stride = 7 * MemoryLayout<Float>.stride

    init(resources: SculptureResources) {
        self.resources = resources
        super.init()
    }

    func attach(to view: SculptureMetalView, launch: SculptureEntrance?,
                events publisher: AnyPublisher<SculptureEvent, Never>?) {
        self.view = view
        self.launch = launch
        view.delegate = self
        events = publisher?.sink { [weak self] event in self?.receive(event) }
    }

    func setState(_ next: EditorialSculptureState, dark: Bool, mode: SculptureAnimation) {
        guard next != state || dark != self.dark || mode != self.mode else { return }
        let previous = state
        let visible = view?.exposed == true
        let policyChanged = mode != self.mode
        let themeChanged = dark != self.dark
        let peerChanged = previous?.peer != next.peer
        let justConnected = visible && next.active && previous?.active == false
        if previous == nil || peerChanged || policyChanged || !visible {
            motion.reset(gap: justConnected && !policyChanged ? (previous?.gap ?? next.gap) : next.gap,
                         fraction: next.transfer?.fraction ?? 0)
        } else if let transfer = next.transfer, previous?.transfer?.id != transfer.id {
            motion.resetProgress(transfer.fraction)
        }
        if let transfer = next.transfer { sendsFile = transfer.sending }
        self.state = next
        self.dark = dark
        self.mode = mode
        if justConnected { receive(.connected) }
        if next.error != nil, next.error != previous?.error, visible { receive(.error) }
        if policyChanged { view?.updateDrawableSize() }
        if mode == .off { view?.finishReveal() }
        // In static mode only a change that affects the still image requires a drawable.
        if mode == .off, !policyChanged, !themeChanged, previous != nil { return }
        wake()
    }

    private func receive(_ event: SculptureEvent) {
        guard mode != .off, view?.exposed == true else { return }
        motion.receive(event)
        wake()
    }

    func pointer(_ point: SIMD2<Float>) {
        guard mode != .off else { return }
        motion.setPointer(SIMD2(max(-1, min(1, point.x)), max(-1, min(1, point.y))))
        wake(active: true)
    }

    func wake(active: Bool = false) {
        guard let view, view.exposed, state != nil else { return }
        if !started {
            started = true
            motion.begin(entrance: (launch?.consume() ?? true) && mode != .off)
        }
        if mode == .off {
            view.isPaused = true
            view.needsDisplay = true
        } else if view.isPaused || active {
            view.preferredFramesPerSecond = mode.frameRate(active: active)
            view.isPaused = false
        }
    }

    func pause() {
        view?.isPaused = true
        motion.suspend()
    }

    func processingMode() -> SculptureAnimation { mode }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) { wake() }

    func draw(in view: MTKView) {
        guard let view = view as? SculptureMetalView, view.exposed else { pause(); return }
        guard let state, let desc = view.currentRenderPassDescriptor, let drawable = view.currentDrawable else { return }
        let pose = motion.sample(at: CACurrentMediaTime(), mode: mode, targetGap: state.gap,
                                 isConnecting: state.connecting, fraction: state.transfer?.fraction ?? 0,
                                 transferring: state.transfer?.verifying == false, charging: state.charging && state.active,
                                 mediaSpeed: state.active ? state.mediaSpeed : 0,
                                 scanning: state.transfer?.scan == true, takingPhoto: state.takingPhoto,
                                 verifyingTransfer: state.transfer?.verifying == true)
        let rate = mode.frameRate(active: pose.active)
        if rate > 0, view.preferredFramesPerSecond != rate { view.preferredFramesPerSecond = rate }
        let background = dark ? 0.0 : 1.0
        desc.colorAttachments[0].clearColor = MTLClearColorMake(background, background, background, 1)
        if let command = encode(desc, width: drawable.texture.width, height: drawable.texture.height, pose: pose,
                                sendsFile: sendsFile) {
            command.present(drawable)
            command.commit()
            view.revealFirstFrame(animate: mode != .off)
        }
    }

    /// Draws one frame in the "animation off" pose into an offscreen texture. Snapshots use it, since a Metal layer does not
    /// show up in ImageRenderer or cacheDisplay.
    func still(width: Int, height: Int, dark: Bool) -> CGImage? {
        guard width > 0, height > 0 else { return nil }
        let device = resources.device
        let colorDescriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
        colorDescriptor.usage = .renderTarget
        colorDescriptor.storageMode = .managed
        let depthDescriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth32Float_stencil8, width: width, height: height, mipmapped: false)
        depthDescriptor.usage = .renderTarget
        depthDescriptor.storageMode = .private
        guard let color = device.makeTexture(descriptor: colorDescriptor), let depth = device.makeTexture(descriptor: depthDescriptor) else { return nil }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = color
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        let background = dark ? 0.0 : 1.0
        pass.colorAttachments[0].clearColor = MTLClearColorMake(background, background, background, 1)
        pass.depthAttachment.texture = depth
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .dontCare
        pass.depthAttachment.clearDepth = 1
        self.dark = dark
        var still = SculptureMotion()
        let pose = still.sample(at: 0, mode: .off, targetGap: 0.025, isConnecting: false, fraction: 0, transferring: false,
                                charging: false, mediaSpeed: 0)
        guard let command = encode(pass, width: width, height: height, pose: pose, sendsFile: false),
              let blit = command.makeBlitCommandEncoder() else { return nil }
        blit.synchronize(resource: color)
        blit.endEncoding()
        command.commit()
        command.waitUntilCompleted()
        let bytesPerRow = width * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)
        color.getBytes(&pixels, bytesPerRow: bytesPerRow, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: bytesPerRow,
                       space: CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    private func encode(_ pass: MTLRenderPassDescriptor, width: Int, height: Int, pose: SculptureMotion.Pose,
                        sendsFile: Bool) -> MTLCommandBuffer? {
        pass.stencilAttachment.texture = pass.depthAttachment.texture
        pass.stencilAttachment.loadAction = .clear
        pass.stencilAttachment.storeAction = .dontCare
        pass.stencilAttachment.clearStencil = 0
        guard let command = resources.queue.makeCommandBuffer(),
              let encoder = command.makeRenderCommandEncoder(descriptor: pass)
        else { return nil }
        var frame = EditorialFrame(camera: SIMD4(Float(width) / Float(max(height, 1)),
                                                 -0.21 + pose.tilt.x, -0.23 + pose.tilt.y, pose.gap),
                                   state: SIMD4(dark ? 1 : 0, pose.path, 0, pose.fit),
                                   movement: SIMD4(pose.roll, pose.twist, pose.drift, pose.sheen),
                                   accent: SIMD4(pose.effect.x, pose.effect.y, pose.transfer.y, 0),
                                   scanner: SIMD4(pose.scanner.x, pose.scanner.y, 0, 0),
                                   orbit: SIMD4(pose.transfer.x, pose.orbit, pose.particlePhase, sendsFile ? 1 : -1),
                                   eventColor: SIMD4(pose.eventColor.x, pose.eventColor.y, pose.eventColor.z, 0))
        let frameSize = MemoryLayout<EditorialFrame>.stride
        encoder.setDepthStencilState(resources.depth)
        encoder.setStencilReferenceValue(1)
        encoder.setRenderPipelineState(resources.bodyPipeline)
        for side in 0..<2 {
            frame.state.z = Float(side)
            encoder.setVertexBuffer(resources.vertices, offset: side == 0 ? 0 : resources.counts[0] * stride, index: 0)
            encoder.setVertexBytes(&frame, length: frameSize, index: 1)
            encoder.setFragmentBytes(&frame, length: frameSize, index: 1)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: resources.counts[side])
        }
        if pose.transfer.y > 0 {
            let side = sendsFile ? 0 : 1
            for index in particlePoints.indices {
                let head = 0.13 + 0.87 * pose.transfer.x
                let phase = (pose.particlePhase + Float(index) / Float(particlePoints.count))
                    .truncatingRemainder(dividingBy: 1)
                let travel = head - (1 - phase) * min(head, 0.17)
                let t = sendsFile ? travel : 1 - travel
                let step = t * 64
                let lower = min(63, Int(step))
                let mix = step - Float(lower)
                let point = resources.guide[side][lower] * (1 - mix) + resources.guide[side][lower + 1] * mix
                particlePoints[index] = SIMD4(point.x, point.y, point.z, sin(phase * .pi))
            }
            frame.state.z = Float(side)
            encoder.setRenderPipelineState(resources.sparkPipeline)
            encoder.setDepthStencilState(resources.sparkDepth)
            particlePoints.withUnsafeBytes { bytes in
                if let start = bytes.baseAddress { encoder.setVertexBytes(start, length: bytes.count, index: 0) }
            }
            encoder.setVertexBytes(&frame, length: frameSize, index: 1)
            encoder.setFragmentBytes(&frame, length: frameSize, index: 1)
            encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: particlePoints.count)
        }
        if pose.orbit > 0 {
            encoder.setRenderPipelineState(resources.orbitPipeline)
            encoder.setDepthStencilState(resources.orbitDepth)
            encoder.setVertexBytes(&frame, length: frameSize, index: 1)
            encoder.setFragmentBytes(&frame, length: frameSize, index: 1)
            // 80 segments, with two vertices per endpoint for the glowing edge.
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 162)
        }
        encoder.endEncoding()
        return command
    }

}

@MainActor
private final class SculptureMetalView: MTKView {
    private(set) var renderer: SculptureRenderer?
    private var preparing: Task<Void, Never>?
    private var configuration: (state: EditorialSculptureState, dark: Bool, mode: SculptureAnimation)?
    private var hasPresented = false
    private var tracking: NSTrackingArea?
    var withinViewport = true { didSet { if oldValue != withinViewport { visibilityChanged() } } }
    private var visibilityNames: [Notification.Name] {
        [NSWindow.didChangeOcclusionStateNotification, NSWindow.didMiniaturizeNotification, NSWindow.didDeminiaturizeNotification]
    }

    var exposed: Bool {
        guard let window else { return false }
        return withinViewport && !visibleRect.isEmpty && !window.isMiniaturized && window.isVisible && window.occlusionState.contains(.visible) &&
               !isHiddenOrHasHiddenAncestor && !NSApp.isHidden
    }

    func prepare(launch: SculptureEntrance?, events: AnyPublisher<SculptureEvent, Never>?) {
        // Keep the fallback outline visible until the shared Metal resources arrive.
        isHidden = true
        alphaValue = 0
        preparing = Task { [weak self] in
            guard let resources = await SculptureResourceCache.load.value, !Task.isCancelled, let self else { return }
            device = resources.device
            let renderer = SculptureRenderer(resources: resources)
            self.renderer = renderer
            renderer.attach(to: self, launch: launch, events: events)
            isHidden = false
            updateDrawableSize()
            if let configuration {
                renderer.setState(configuration.state, dark: configuration.dark, mode: configuration.mode)
            }
        }
    }

    func update(state: EditorialSculptureState, dark: Bool, mode: SculptureAnimation, withinViewport: Bool) {
        configuration = (state, dark, mode)
        self.withinViewport = withinViewport
        renderer?.setState(state, dark: dark, mode: mode)
    }

    func stop() {
        preparing?.cancel()
        renderer?.pause()
    }

    func revealFirstFrame(animate: Bool) {
        guard !hasPresented else { return }
        hasPresented = true
        if animate {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.16
                animator().alphaValue = 1
            }
        } else {
            alphaValue = 1
        }
    }

    func finishReveal() {
        if hasPresented { alphaValue = 1 }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self)
        if let window {
            for name in visibilityNames {
                NotificationCenter.default.addObserver(self, selector: #selector(visibilityChanged), name: name, object: window)
            }
            for name in [NSApplication.didHideNotification, NSApplication.didUnhideNotification] {
                NotificationCenter.default.addObserver(self, selector: #selector(visibilityChanged), name: name, object: NSApp)
            }
        }
        visibilityChanged()
    }

    override func layout() {
        super.layout()
        updateDrawableSize()
        visibilityChanged()
    }

    func updateDrawableSize() {
        let backing = convertToBacking(bounds).size
        let longest = max(backing.width, backing.height)
        guard longest > 0 else { return }
        let limit: CGFloat = renderer?.processingMode() == .gentle ? 680 : 920
        let scale = min(1, limit / longest)
        let target = CGSize(width: max(1, (backing.width * scale).rounded()),
                            height: max(1, (backing.height * scale).rounded()))
        if drawableSize != target { drawableSize = target }
    }

    @objc private func visibilityChanged() {
        if exposed { renderer?.wake() }
        else { renderer?.pause() }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseMoved(with event: NSEvent) {
        let position = convert(event.locationInWindow, from: nil)
        guard bounds.width > 0, bounds.height > 0 else { return }
        renderer?.pointer(SIMD2(Float(position.x / bounds.width * 2 - 1), Float(1 - position.y / bounds.height * 2)))
    }

    override func mouseExited(with event: NSEvent) { renderer?.pointer(.zero) }
}

struct EditorialSculptureState: Equatable {
    struct Transfer: Equatable {
        let id: String
        let name: String
        let fraction: Float
        let sending: Bool
        let verifying: Bool
        let scan: Bool

        init(_ progress: FileTransfers.Progress) {
            id = progress.id
            name = progress.name
            fraction = Float(min(1, max(0, progress.fraction)))
            sending = progress.sending
            verifying = progress.verifying
            scan = progress.scan && !progress.sending
        }
    }

    var peer: String? = nil
    var active = false
    var connecting = false
    var transfer: Transfer? = nil
    var charging = false
    var mediaSpeed: Float = 0
    var takingPhoto = false
    var error: String?

    var gap: Float { active ? 0.025 : connecting ? 0.12 : 0.29 }
}

struct EditorialSculpture: View {
    let state: EditorialSculptureState
    var launch: SculptureEntrance? = nil
    var events: AnyPublisher<SculptureEvent, Never>? = nil
    var withinViewport = true
    @AppStorage(SculptureAnimation.preference) private var animation = SculptureAnimation.full
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.nexusFlatBackdrop) private var snapshot

    var body: some View {
        let mode = animation.respecting(reduceMotion: reduced)
        ZStack {
            SculptureOutline(separated: !state.active && mode != .off)
                .fill(NexusPalette(scheme: scheme).muted)
                .padding(.vertical, 9)
                .scaleEffect(0.84)
                .visualEffect { content, geometry in
                    let reference = min(geometry.size.width, geometry.size.height)
                    return content.offset(x: reference * 0.021, y: reference * 0.016)
                }
            if snapshot {
                GeometryReader { stage in
                    if let still = SculptureStill.image(width: Int(stage.size.width * 2), height: Int(stage.size.height * 2),
                                                        dark: scheme == .dark) {
                        Image(decorative: still, scale: 2).resizable()
                    }
                }
            } else {
                MetalSculpture(state: state, dark: scheme == .dark, mode: mode,
                               launch: launch, events: events, withinViewport: withinViewport)
            }
        }
        .overlay {
            GeometryReader { stage in
                // Compress a radial falloff into the contact plane beneath the mesh.
                let radius = min(stage.size.width * 0.42, stage.size.height * 0.62)
                let tint: Color = scheme == .dark ? .white : .black
                Circle()
                    .fill(RadialGradient(stops: [
                        .init(color: tint.opacity(scheme == .dark ? 0.40 : 0.24), location: 0),
                        .init(color: tint.opacity(scheme == .dark ? 0.14 : 0.08), location: 0.48),
                        .init(color: tint.opacity(0.025), location: 0.78),
                        .init(color: .clear, location: 1)
                    ], center: .center, startRadius: 0, endRadius: max(1, radius)))
                    .frame(width: radius * 2, height: radius * 2)
                    .scaleEffect(x: 1, y: 0.155)
                    .position(x: stage.size.width / 2, y: stage.size.height * 0.96)
            }
            .allowsHitTesting(false)
        }
        .accessibilityHidden(true)
    }
}

private struct MetalSculpture: NSViewRepresentable {
    let state: EditorialSculptureState
    let dark: Bool
    let mode: SculptureAnimation
    let launch: SculptureEntrance?
    let events: AnyPublisher<SculptureEvent, Never>?
    let withinViewport: Bool

    func makeNSView(context: Context) -> NSView {
        let view = SculptureMetalView(frame: .zero, device: nil)
        view.colorPixelFormat = .bgra8Unorm
        view.depthStencilPixelFormat = .depth32Float_stencil8
        view.autoResizeDrawable = false
        view.enableSetNeedsDisplay = true
        view.isPaused = true
        view.preferredFramesPerSecond = 60
        view.prepare(launch: launch, events: events)
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        guard let view = view as? SculptureMetalView else { return }
        view.update(state: state, dark: dark, mode: mode, withinViewport: withinViewport)
    }

    static func dismantleNSView(_ view: NSView, coordinator: Void) {
        (view as? SculptureMetalView)?.stop()
    }
}

private struct SculptureOutline: Shape {
    let separated: Bool

    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width / (separated ? 545 : 480), rect.height / 400)
        var path = Path()
        for side in [CGFloat(1), -1] {
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: rect.midX + side * (x - 280 - (separated ? 23 : 0)) * scale,
                        y: rect.midY + side * (y - 207 + (separated ? 8 : 0)) * scale)
            }
            path.move(to: point(249, 80))
            path.addCurve(to: point(48, 275), control1: point(170, 98), control2: point(49, 184))
            path.addCurve(to: point(288, 375), control1: point(47, 359), control2: point(177, 442))
            path.addCurve(to: point(153, 250), control1: point(220, 350), control2: point(153, 302))
            path.addCurve(to: point(260, 130), control1: point(153, 205), control2: point(205, 150))
            path.closeSubpath()
        }
        return path
    }
}
