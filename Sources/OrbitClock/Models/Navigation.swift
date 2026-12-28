import Foundation

enum BodyID {
    static let pluto=23, charon=24
    static let solarOrbiters=Array(1...8)+[pluto]
}

let auKM = 149597870.7
extension Point3 {
    static let zero = Point3(x:0,y:0,z:0)
    static func -(a:Self,b:Self)->Self { Self(x:a.x-b.x,y:a.y-b.y,z:a.z-b.z) }
    static func +(a:Self,b:Self)->Self { Self(x:a.x+b.x,y:a.y+b.y,z:a.z+b.z) }
    static func *(a:Self,k:Double)->Self { Self(x:a.x*k,y:a.y*k,z:a.z*k) }
    func dot(_ b:Self)->Double { x*b.x+y*b.y+z*b.z }
    var length:Double { sqrt(dot(self)) }
    func cross(_ b:Self)->Self { Self(x:y*b.z-z*b.y,y:z*b.x-x*b.z,z:x*b.y-y*b.x) }
    var unit:Self { self * (1/length) }
}
extension Frame {
    // Polar form of the instantaneous osculating ellipse, starting at the current position.
    func ellipse(_ i:Int,_ bodies:[Planet])->[Point3] {
        let parent=bodies[i].parent
        let center=positions[parent]
        var position=positions[i], velocity=velocities[i], mass=bodies[i].mu
        // The solar ellipse follows the binary barycenter. Pluto alone has
        // a short-period reflex velocity that would distort the long orbit.
        if i==BodyID.pluto {
            let moon=BodyID.charon
            mass+=bodies[moon].mu
            let fraction=bodies[moon].mu/mass
            position=position+(positions[moon]-position)*fraction
            velocity=velocity+(velocities[moon]-velocity)*fraction
        }
        let r=(position-center)*auKM, v=velocity-velocities[parent]
        let h=r.cross(v), u=r.unit, w=h.unit.cross(u)
        let gm=bodies[parent].mu+mass
        let e=v.cross(h)*(1/gm)-u, l=h.dot(h)/gm/auKM
        return (0...360).map{ j in
            let angle=Double(j) * .pi/180
            let direction=u*cos(angle)+w*sin(angle)
            return center+direction*(l/(1+e.dot(direction)))
        }
    }
}
struct Approach: Codable {
    let id:Int,day:Double,distance:Double,frame:Int
    var group:String {
        switch id {
        case 9...11:return "Near-Earth"
        case 13:return "Dwarf planet"
        case 21,22:return "Mars satellite"
        case 16:return "Earth satellite"
        case 17...20:return "Jupiter satellite"
        default:return "Main belt"
        }
    }
}
func rangeText(_ au:Double)->String {
    if au<0.01 {return String(format:"%.0f km",au*auKM)}
    return String(format:"%.2f M km",au*149.5978707)
}
