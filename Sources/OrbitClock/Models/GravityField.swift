import Foundation

/// Display only. Coordinates are in km in the yaw-rotated ecliptic frame.
/// Positive values represent potential depth (-Phi), in km²/s².
struct GravityField {
    struct Source {
        let id: Int
        let x, y, z, radius, gm: Double
        var core: Double { max(radius, abs(z)) }

        @inline(__always)
        func depth(_ px: Double, _ py: Double) -> Double {
            let dx = px - x, dy = py - y
            let r2 = dx*dx + dy*dy + z*z
            if r2 >= radius*radius { return gm / sqrt(r2) }
            // A uniform solid sphere joins the exterior 1/r potential with a continuous slope.
            return 0.5 * gm / radius * (3 - r2 / (radius*radius))
        }
    }

    static func primary(_ scene: Int) -> Int {
        switch scene {
        case 4: return 3
        case 5: return 5
        case 6: return 4
        case 7: return BodyID.pluto
        default: return 0
        }
    }

    let sources: [Source]
    let host: Int
    let residual: Bool
    private let background, slopeX, slopeY: Double
    private let knee, normalization: Double

    init(frame: Frame, bodies: [Planet], scene: Int, yaw: Double, gain: Double, residual: Bool) {
        let parent = Self.primary(scene)
        host = parent
        self.residual = residual
        let ct = cos(yaw * .pi / 180), st = sin(yaw * .pi / 180)
        var offset = 0.0, gx = 0.0, gy = 0.0
        var terms = [Source]()
        for (i, body) in bodies.enumerated() {
            let r = (frame.positions[i] - frame.positions[parent]) * auKM
            let x = r.x*ct - r.y*st, y = -r.x*st - r.y*ct
            let secondary = i != parent && (parent == 0 || body.parent == parent)
            let weight = residual ? (i == parent ? 0.0 : 1.0) : (secondary ? gain : 1.0)
            terms.append(Source(id: i, x: x, y: y, z: r.z, radius: body.radius, gm: weight * body.mu))
            // In the local view remove the constant and common acceleration from
            // distant bodies, leaving spatially varying tides. Keep the moons intact.
            if parent != 0 && i != parent && !secondary {
                let d2 = r.dot(r), phi = body.mu / sqrt(d2)
                offset += phi
                gx += phi*x/d2
                gy += phi*y/d2
            }
        }
        sources = terms
        background = offset
        slopeX = gx
        slopeY = gy
        // Stable scales within each view. asinh is linear near zero and logarithmic
        // at large depth, preserving both signs of the differential field.
        let surface = bodies[parent].mu / bodies[parent].radius
        let soft = residual ? (parent == 4 ? 1e-7 : 0.025) : (parent == 0 ? 40 : surface/200)
        let reference = residual ? (parent == 0 ? 2000.0 : parent == 4 ? 0.0001 : 5.7) : 1.5*surface
        if residual && parent==BodyID.pluto {
            knee=0.001
            normalization=asinh(0.27/knee)
            return
        }
        knee = soft
        normalization = asinh(reference/soft)
    }

    @inline(__always)
    func depth(_ x: Double, _ y: Double) -> Double {
        var value = -(background + x*slopeX + y*slopeY)
        for source in sources { value += source.depth(x,y) }
        return value
    }

    func scaled(_ depth: Double) -> Double {
        asinh(depth/knee) / normalization
    }

    func height(_ x: Double, _ y: Double) -> Double {
        scaled(depth(x,y))
    }
}
