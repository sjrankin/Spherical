import ARKit
import Observation
import SphericalCommon
import simd

/// Runs ARKit, guides the user from target to target, and takes the photos.
@MainActor
@Observable
final class CaptureSession: NSObject {
    let arSession = ARSession()
    private(set) var plan: CapturePlan?
    private(set) var shots: [CapturedShot] = []
    private(set) var markers: [TargetMarker] = []
    private(set) var aim = AimState()
    private(set) var isTracking = false
    private(set) var isCapturing = false
    /// True between Start and picking the first dot. Nothing is captured.
    private(set) var isChoosingStart = false
    /// Where the next target is relative to the screen, when it is not
    /// visible. Zero radians points right, and positive is downward.
    private(set) var offscreenAngle: Double?
    private(set) var errorMessage: String?

    var viewportSize: CGSize = .zero

    var isSupported: Bool {
        ARWorldTrackingConfiguration.isSupported
    }

    var isStarted: Bool { plan != nil }

    /// The first target in order that has no photo yet. While choosing, this
    /// is the suggested starting point.
    var nextTarget: CaptureTarget? {
        let done = Set(shots.map(\.targetID))
        return order.first { !done.contains($0.id) }
    }

    private var order: [CaptureTarget] = []

    /// ARKit's view rotation angle, in degrees, for the portrait-only UI.
    private static let portraitRotationAngle: CGFloat = 90

    private var store = ShotStore.newShoot()
    private var evaluator = AimEvaluator()
    private var startLongitude: Float = 0
    /// Changes on reset so that late photos are thrown away.
    private var generation = 0

    /// Starts tracking with a fresh world.
    func run() {
        run(options: [.resetTracking, .removeExistingAnchors])
    }

    /// Restarts the camera and keeps the world the photos were taken in.
    func resume() {
        run(options: [])
        if !shots.isEmpty { setCameraLocked(true) }
    }

    private func run(options: ARSession.RunOptions) {
        guard isSupported else { return }
        arSession.delegate = self
        let configuration = ARWorldTrackingConfiguration()
        configuration.worldAlignment = .gravity
        if let format = ARWorldTrackingConfiguration
            .recommendedVideoFormatForHighResolutionFrameCapturing {
            configuration.videoFormat = format
        }
        arSession.run(configuration, options: options)
    }

    func pause() {
        arSession.pause()
    }

    /// Follows the camera until the surrounding task is cancelled.
    func follow() async {
        while !Task.isCancelled {
            update()
            try? await Task.sleep(for: .milliseconds(33))
        }
    }

    /// Makes the current heading the center of the panorama.
    func start() {
        guard let frame = arSession.currentFrame, isTracking else { return }
        let camera = frame.camera
        let intrinsics = CameraIntrinsics(
            matrix: camera.intrinsics,
            imageSize: SIMD2(Float(camera.imageResolution.width),
                             Float(camera.imageResolution.height))
        )
        startLongitude = simd_float3x3(rotationOf: camera.transform)
            .cameraForward.longitude
        plan = CapturePlan(
            horizontalFieldOfView: intrinsics.portraitHorizontalFieldOfView,
            verticalFieldOfView: intrinsics.portraitVerticalFieldOfView
        )
        store = .newShoot()
        shots = []
        order = plan?.targets ?? []
        isChoosingStart = true
        evaluator.reset()
        errorMessage = nil
    }

    /// Makes a dot the next one to photograph, and carries on from there.
    func select(targetID: Int) {
        guard let plan, !isCapturing,
              !shots.contains(where: { $0.targetID == targetID }) else {
            return
        }
        order = plan.order(startingAt: targetID)
        isChoosingStart = false
        evaluator.reset()
    }

    func beginAtSuggestedTarget() {
        if let target = nextTarget { select(targetID: target.id) }
    }

    func undo() {
        guard !shots.isEmpty else { return }
        shots.removeLast()
        evaluator.reset()
        record()
        if shots.isEmpty { setCameraLocked(false) }
    }

    func reset() {
        generation += 1
        plan = nil
        order = []
        isChoosingStart = false
        shots = []
        markers = []
        offscreenAngle = nil
        aim = AimState()
        errorMessage = nil
        setCameraLocked(false)
    }

    /// Takes a photo for the next target now.
    func capture() async {
        guard !isCapturing, !isChoosingStart,
              let target = nextTarget else { return }
        // One exposure and white balance for every photo avoids bands. They
        // are taken from wherever the first photo points.
        if shots.isEmpty { setCameraLocked(true) }
        isCapturing = true
        defer {
            isCapturing = false
            evaluator.reset()
        }
        let startGeneration = generation
        do {
            let frame = try await arSession.captureHighResolutionFrame()
            let camera = frame.camera
            let shot = try await store.save(
                frame.capturedImage,
                targetID: target.id,
                intrinsics: CameraIntrinsics(
                    matrix: camera.intrinsics,
                    imageSize: SIMD2(
                        Float(camera.imageResolution.width),
                        Float(camera.imageResolution.height)
                    )
                ),
                rotation: simd_float3x3(rotationOf: camera.transform)
            )
            guard generation == startGeneration else { return }
            shots.append(shot)
            errorMessage = nil
            record()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// The panorama's center heading, needed by the stitcher.
    var centerLongitude: Float { startLongitude }

    /// Saves the list of photos and poses alongside the photos.
    private func record() {
        do {
            try Shoot(shots: shots, centerLongitude: centerLongitude)
                .write(to: store.directory)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func update() {
        guard let frame = arSession.currentFrame else { return }
        let camera = frame.camera
        isTracking = if case .normal = camera.trackingState {
            true
        } else {
            false
        }
        guard let plan, viewportSize.width > 0 else { return }

        let next = nextTarget
        let done = Set(shots.map(\.targetID))
        let transform = camera.transform
        let rotation = simd_float3x3(rotationOf: transform)
        let position = SIMD3(transform.columns.3.x,
                             transform.columns.3.y,
                             transform.columns.3.z)
        let bounds = CGRect(origin: .zero, size: viewportSize)

        var markers: [TargetMarker] = []
        var isNextVisible = false
        for target in plan.targets {
            let direction = direction(of: target)
            guard rotation.cameraForward.angle(to: direction) < .pi / 3 else {
                continue
            }
            let point = camera.projectPoint(
                position + direction,
                viewRotationAngle: Self.portraitRotationAngle,
                viewportSize: viewportSize
            )
            let isNext = target.id == next?.id
            if isNext, bounds.contains(point) { isNextVisible = true }
            markers.append(TargetMarker(
                id: target.id,
                position: point,
                isNext: isNext,
                isDone: done.contains(target.id)
            ))
        }
        self.markers = markers

        guard let next else {
            offscreenAngle = nil
            aim = AimState()
            return
        }
        let direction = direction(of: next)
        if isNextVisible {
            offscreenAngle = nil
        } else {
            let local = rotation.transpose * direction
            // Portrait screen: right is camera +y and down is camera +x.
            offscreenAngle = Double(atan2(local.x, local.y))
        }

        guard isTracking, !isCapturing, !isChoosingStart else { return }
        aim = evaluator.update(
            rotation: rotation,
            target: direction,
            isPole: next.isPole,
            time: frame.timestamp
        )
        if aim.shouldCapture {
            Task { await capture() }
        }
    }

    private func direction(of target: CaptureTarget) -> SIMD3<Float> {
        .direction(
            longitude: startLongitude + target.yaw,
            latitude: target.pitch
        )
    }

    private func setCameraLocked(_ locked: Bool) {
        guard let device = ARWorldTrackingConfiguration
            .configurableCaptureDeviceForPrimaryCamera else { return }
        do {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }
            let exposure: AVCaptureDevice.ExposureMode =
                locked ? .locked : .continuousAutoExposure
            if device.isExposureModeSupported(exposure) {
                device.exposureMode = exposure
            }
            let balance: AVCaptureDevice.WhiteBalanceMode =
                locked ? .locked : .continuousAutoWhiteBalance
            if device.isWhiteBalanceModeSupported(balance) {
                device.whiteBalanceMode = balance
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

extension CaptureSession: ARSessionDelegate {
    nonisolated func session(
        _ session: ARSession,
        didFailWithError error: any Error
    ) {
        let message = error.localizedDescription
        Task { @MainActor in errorMessage = message }
    }

    nonisolated func sessionWasInterrupted(_ session: ARSession) {
        Task { @MainActor in
            guard isStarted else { return }
            errorMessage = "Tracking was interrupted. "
                + "If the dots have moved, start over."
        }
    }
}
