import SwiftUI

extension Projection {
    func field(_ c: inout GraphicsContext, _ frame: Frame, _ data: DataSet, _ positions: [P], _ hazards: Bool) {
        let field = GravityField(frame: frame, bodies: data.planets, scene: scene,
                                 yaw: yaw, gain: gain, residual: residual)
        let pixelsPerKM = scale / (extent * auKM)
        let radius = min(size.width * 0.48, scale * 1.055) / pixelsPerKM
        let sinTilt = si
        let amplitude = min(size.height*0.30, size.width*0.265, size.height/2-100)
        let vertical = amplitude * co
        let spacing = radius / 20
        let visible = field.sources.filter { s in
            s.gm > 0 && hypot(s.x,s.y) <= radius &&
            (displayed.contains(s.id) || (!local && hazards && (9...15).contains(s.id)))
        }
        func point(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(x: cx + x*pixelsPerKM, y: cy + y*pixelsPerKM*sinTilt + vertical*field.height(x,y))
        }

        // Split a grid line near every intersecting core. Even subpixel bodies get
        // samples through their projected centers, including at edge-on angles.
        func trace(_ fixed: Double, _ swap: Bool, _ path: inout Path) {
            let end = sqrt(max(0,radius*radius-fixed*fixed))
            guard end > 0 else {return}
            var samples = (-48...48).map { Double($0)*end/48 }
            for source in visible {
                let across = fixed - (swap ? source.x : source.y)
                if abs(across) > 2*spacing {continue}
                let along = swap ? source.y : source.x
                var dr = 0.22 * hypot(across,source.core)
                if abs(along) < end {samples.append(along)}
                while dr < 2*spacing {
                    if abs(along-dr) < end {samples.append(along-dr)}
                    if abs(along+dr) < end {samples.append(along+dr)}
                    dr *= 1.38
                }
            }
            samples.sort()
            path.move(to: swap ? point(fixed,-end) : point(-end,fixed))
            for t in samples.dropFirst() { path.addLine(to: swap ? point(fixed,t) : point(t,fixed)) }
        }
        var grid = Path()
        for j in -19...19 {
            trace(Double(j)*spacing,false,&grid)
            trace(Double(j)*spacing,true,&grid)
        }
        let opacity = min(1.0,si*5)
        c.stroke(grid,with:.color(.cyan.opacity(0.08 + 0.19*opacity)),lineWidth:0.76)

        // Local radial patches use the same physical slice and summed potential as
        // the base grid. Adapt ring spacing to body size, inclination and zoom.
        for source in visible {
            let primary = source.id == host
            let distance = hypot(source.x,source.y)
            let outer = primary ? radius : min(2.6*spacing, radius-distance, 0.47*distance)
            guard outer > 0 else {continue}
            let q = point(source.x,source.y)
            if displayed.contains(source.id) {
                rule(&c,positions[source.id].foot,q,.mint.opacity(0.74),[2,3])
                c.fill(circle(q,2.3),with:.color(.mint))
            }
            // Skip decorative rings for physically unresolved patches at wide zoom.
            if !primary && !local {
                let value = field.depth(source.x,source.y)
                let without = value - source.depth(source.x,source.y)
                let delta = field.scaled(value) - field.scaled(without)
                if delta*amplitude < 0.4 {continue}
            }
            let tone: Color = primary ? .cyan : .mint
            var rings = Path(), spokes = Path()
            var r = source.core*0.32
            var radii = [0.0]
            var previous = -2.0
            while r < outer {
                radii.append(r)
                if r*pixelsPerKM-previous > 1.8 {
                    let n = min(160,max(32,Int(r*pixelsPerKM*1.8)))
                    for k in 0...n {
                        let t = Double(k)*2 * .pi/Double(n)
                        let q = point(source.x+r*cos(t),source.y+r*sin(t))
                        if k==0 { rings.move(to:q) } else { rings.addLine(to:q) }
                    }
                    previous = r*pixelsPerKM
                }
                r *= primary ? 1.45 : 1.34
            }
            radii.append(outer)
            for k in 0..<12 {
                let theta = Double(k) * .pi/6
                let dx = cos(theta), dy = sin(theta)
                spokes.move(to:point(source.x,source.y))
                for d in radii.dropFirst() {
                    spokes.addLine(to:point(source.x+d*dx,source.y+d*dy))
                }
            }
            c.stroke(rings,with:.color(tone.opacity((primary ? 0.25:0.44)*(0.28+0.72*opacity))),lineWidth:0.8)
            c.stroke(spokes,with:.color(tone.opacity(primary ? 0.16:0.31)),lineWidth:0.8)
            // One continuous cut through the well remains legible from the side.
            if primary || local || (sinTilt < 0.15 && (source.id <= 8 || source.id==BodyID.pluto)) {
                var cut = Path()
                trace(source.y,false,&cut)
                c.stroke(cut,with:.color(tone.opacity(primary ? 0.62:0.25)),lineWidth:1)
            }
        }
    }
}
