/// Which screen is showing.
nonisolated enum AppPhase {
    case capturing
    case stitching(progress: Double)
    case finished(PanoramaResult)
}
