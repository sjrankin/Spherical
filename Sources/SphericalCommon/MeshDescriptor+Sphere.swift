import RealityKit
import simd

/// Meshes for a unit sphere. An image must read left to right whether it is
/// seen from outside or from the center, so the two need mirrored meshes.
/// Outside, longitude 0 faces +z, toward the viewer. Inside, it faces -z,
/// ahead of the camera.
extension MeshDescriptor {
    private static func point(
        longitude: Float,
        latitude: Float,
        from viewpoint: SphereViewpoint
    ) -> SIMD3<Float> {
        SIMD3(
            cos(latitude) * sin(longitude),
            sin(latitude),
            cos(latitude) * cos(longitude)
                * (viewpoint == .outside ? 1 : -1)
        )
    }

    /// The part of a sphere that an image covers, centered on the front,
    /// with texture coordinates spanning the image. The default is the
    /// whole sphere, for an equirectangular image.
    public static func panoramaSphere(
        from viewpoint: SphereViewpoint,
        longitudeSpan: Float = 2 * .pi,
        latitudeSpan: Float = .pi,
        columns: Int = 96,
        rows: Int = 48
    ) -> MeshDescriptor {
        var positions: [SIMD3<Float>] = []
        var coordinates: [SIMD2<Float>] = []
        for row in 0...rows {
            let v = Float(row) / Float(rows)
            for column in 0...columns {
                let u = Float(column) / Float(columns)
                positions.append(point(
                    longitude: (u - 0.5) * longitudeSpan,
                    latitude: (v - 0.5) * latitudeSpan,
                    from: viewpoint
                ))
                coordinates.append(SIMD2(u, v))
            }
        }
        var indices: [UInt32] = []
        for row in 0..<rows {
            for column in 0..<columns {
                let first = UInt32(row * (columns + 1) + column)
                let above = first + UInt32(columns + 1)
                indices += [first, first + 1, above + 1,
                            first, above + 1, above]
            }
        }
        var mesh = MeshDescriptor(name: "panorama")
        mesh.positions = MeshBuffer(positions)
        mesh.textureCoordinates = MeshBuffer(coordinates)
        mesh.primitives = .triangles(indices)
        return mesh
    }

    /// Meridians and parallels as thin ribbons lying just beyond the image
    /// from the viewpoint, so that they show only where nothing covers it.
    public static func sphereWireframe(
        from viewpoint: SphereViewpoint,
        spacingDegrees: Int = 15,
        halfWidth: Float = 0.002
    ) -> MeshDescriptor {
        var positions: [SIMD3<Float>] = []
        var indices: [UInt32] = []
        let segments = 96
        let radius: Float = viewpoint == .outside ? 0.99 : 1.01

        /// `line` gives a point on the line and the direction across it.
        func addRibbon(_ line: (Float) -> (SIMD3<Float>, SIMD3<Float>)) {
            let start = UInt32(positions.count)
            for segment in 0...segments {
                let (center, across) = line(Float(segment) / Float(segments))
                positions.append(center * radius + across * halfWidth)
                positions.append(center * radius - across * halfWidth)
            }
            for segment in 0..<UInt32(segments) {
                let first = start + segment * 2
                indices += [first, first + 1, first + 3,
                            first, first + 3, first + 2]
            }
        }

        let flip: Float = viewpoint == .outside ? 1 : -1
        for degrees in stride(from: 0, to: 360, by: spacingDegrees) {
            let longitude = Float(degrees).degreesAsRadians
            addRibbon { fraction in
                (point(longitude: longitude,
                       latitude: (fraction - 0.5) * .pi,
                       from: viewpoint),
                 SIMD3(cos(longitude), 0, -sin(longitude) * flip))
            }
        }
        for degrees in stride(from: -90 + spacingDegrees, to: 90,
                              by: spacingDegrees) {
            let latitude = Float(degrees).degreesAsRadians
            addRibbon { fraction in
                let longitude = fraction * 2 * .pi
                return (
                    point(longitude: longitude, latitude: latitude,
                          from: viewpoint),
                    SIMD3(-sin(latitude) * sin(longitude),
                          cos(latitude),
                          -sin(latitude) * cos(longitude) * flip)
                )
            }
        }
        var mesh = MeshDescriptor(name: "wireframe")
        mesh.positions = MeshBuffer(positions)
        mesh.primitives = .triangles(indices)
        return mesh
    }
}
