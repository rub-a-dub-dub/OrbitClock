import Foundation

@main struct CheckGravity {
    static func close(_ a: Double, _ b: Double) {
        precondition(abs(a-b) < 1e-8 * max(1,abs(b)), "Expected \(b), got \(a)")
    }
    static func main() throws {
        let data = try DataSet.load()
        let bodies = data.planets
        let sphere = GravityField.Source(id:0,x:0,y:0,z:0,radius:10,gm:200)
        close(sphere.depth(0,0),30)
        close(sphere.depth(10,0),20)
        close(sphere.depth(20,0),10)
        var checks = 0
        for trip in data.departures + data.flights + data.insertions {
            for frame in trip.frames {
                for scene in 0...7 {
                    let host = [0,0,0,0,3,5,4,BodyID.pluto][scene]
                    func make(_ gain: Double, _ residual: Bool = false) -> GravityField {
                        GravityField(frame:frame,bodies:bodies,scene:scene,yaw:62,gain:gain,residual:residual)
                    }
                    let full = make(1), residual = make(500,true), boost = make(10)
                    precondition(full.host == host)
                    let r = bodies[host].radius
                    let companions = bodies.indices.filter { $0 != host && (host == 0 || bodies[$0].parent == host) }
                    for (x,y) in [(0.0,0.0),(r,0.0),(8*r,-34*r)] {
                        let expected = full.sources[host].depth(x,y)
                        close(full.depth(x,y)-residual.depth(x,y),expected)
                        let secondary = companions.reduce(0.0) { $0+full.sources[$1].depth(x,y) }
                        close(boost.depth(x,y)-full.depth(x,y),9*secondary)
                        precondition(full.height(x,y).isFinite && residual.height(x,y).isFinite)
                        checks += 1
                    }
                    if scene == 4 {
                        // Regression for the flat shelf on the anti-solar side of the Earth view.
                        let sun = full.sources[0], d = hypot(sun.x,sun.y)
                        let x = -sun.x/d, y = -sun.y/d
                        let near = full.height(x*350000,y*350000)
                        let far = full.height(x*460000,y*460000)
                        precondition(near>0 && far>0 && near != far)
                    }
                }
            }
        }
        print("Verified \(checks) field samples across all eight scenes and all eight three-phase trips.")
    }
}
