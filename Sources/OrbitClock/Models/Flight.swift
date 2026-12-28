import Foundation
struct Point3: Codable {let x,y,z:Double}
struct Planet: Codable {
    let name:String
    let radius,mu:Double, parent:Int
}
struct Frame: Codable {
    let ship:Point3, positions:[Point3], velocities:[Point3], rates:[[Double]], contributions:[Double]
    let t,g,k,n,v,netG,alongG,relativeSpeed:Double
}
enum Leg: String, CaseIterable {
    case departure = "Departure", cruise = "Cruise", insertion = "Insertion"
    var next: Leg? {
        switch self {
        case .departure: .cruise
        case .cruise: .insertion
        case .insertion: nil
        }
    }
}
struct Departure: Codable {
    let burnIndex:Int
    let radius,circular,deltaV:Double
}
struct Insertion: Codable {
    let burnIndex:Int
    let approachDV,captureDV,radius,period,entrySpeed,periSpeed,circular:Double
}
struct Flight: Codable {
    let departure:Departure?, insertion:Insertion?
    var leg:Leg { departure != nil ? .departure : insertion != nil ? .insertion : .cruise }
    var eventIndex:Int { departure?.burnIndex ?? insertion?.burnIndex ?? midpoint }
    var ignitionTitle:String { accel==0 ? "Escape burn":"Fusion ignition" }
    var startDay: Double { frames[0].t }
    var legDays: Double { duration-startDay }
    var localScene: Int { departure != nil ? 4 : dest==4 ? 6:5 }
    func phase(_ i:Int) -> String {
        if let burn=departure?.burnIndex {
            if i<burn {return "Parking orbit"}
            if i==burn {return ignitionTitle}
            if i==endIndex {return "Cruise entry"}
            return accel==0 ? "Outbound coast":"Prograde thrust"
        }
        if let burn=insertion?.burnIndex {
            if i==0 {return "Approach burn"}
            if i<burn {return "Approach"}
            if i==burn {return "Circularization"}
            return i==endIndex ? "Orbit complete":"In orbit"
        }
        if i==endIndex {return "Cruise complete"}
        if accel==0 {return "Ballistic coast"}
        return i<midpoint ? "Accelerating" : i==midpoint ? "Flip" : "Braking"
    }
    let dest:Int, accel,duration,peak:Double
    let frames:[Frame], passes:[Approach], outbound,inbound:Double
    var last:Frame { frames[frames.count-1] }
    var target:String { dest==4 ? "Mars":"Jupiter" }
    var drive:String { accel==0 ? "Coast":String(format:"%.1f g",accel) }
}
struct DataSet: Codable {
    let planets:[Planet], flights:[Flight], insertions:[Flight], departures:[Flight]
    func flight(_ leg:Leg, dest:Int, accel:Double) -> Flight {
        let options = leg == .departure ? departures : leg == .cruise ? flights : insertions
        return options.first { $0.dest == dest && $0.accel == accel }!
    }
    static func load() throws -> Self {
        let file=Bundle.main.url(forResource:"Missions",withExtension:"json") ?? URL(fileURLWithPath:"Missions.json")
        return try JSONDecoder().decode(Self.self,from:Data(contentsOf:file))
    }
}

extension Flight {
    static let playbackHz = 24.0
    static let cruiseTicks = 480.0
    var endIndex: Int { frames.count-1 }
    var midpoint: Int { endIndex/2 }

    func fraction(_ i: Int) -> Double {
        if i == endIndex { return 1 }
        if i == midpoint && leg == .cruise { return 0.5 }
        return (frames[i].t-startDay) / legDays
    }

    // Charts and route changes use physical mission time. Only playback and its
    // scrubber expand the encounters, where the solver supplies denser samples.
    func nearestFrame(to fraction: Double) -> Int {
        let day = startDay+min(1,max(0,fraction))*legDays
        var low = 0, high = endIndex
        while high-low > 1 {
            let mid = (low+high)/2
            if frames[mid].t < day { low = mid } else { high = mid }
        }
        return day-frames[low].t < frames[high].t-day ? low : high
    }

    func advance(_ progress: Double, adaptive: Bool) -> Double {
        if adaptive { return fraction(min(endIndex,nearestFrame(to:progress)+1)) }
        let next=progress+1/Self.cruiseTicks
        return next >= 1-1e-12 ? 1:next
    }

    func daysPerSecond(at index: Int, adaptive: Bool) -> Double {
        if !adaptive { return legDays*Self.playbackHz/Self.cruiseTicks }
        let i = min(index,endIndex-1)
        return (frames[i+1].t-frames[i].t)*Self.playbackHz
    }
}
