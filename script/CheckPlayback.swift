import Foundation

@main struct CheckPlayback {
    static func main() throws {
        let data = try DataSet.load()
        precondition(data.planets.count == 25 && data.departures.count == 8 && data.flights.count == 8 && data.insertions.count == 8)
        precondition(data.planets[21].name == "Phobos" && data.planets[22].name == "Deimos")
        let p=BodyID.pluto, c=BodyID.charon
        precondition(data.planets[p].name=="Pluto" && data.planets[c].name=="Charon")
        precondition(Set(data.flights.map { $0.dest }) == [4,5])
        for leg in data.departures + data.flights + data.insertions {
            precondition(leg.passes.count == 14)
            for pass in leg.passes {
                let nearest=leg.nearestFrame(to:(pass.day-leg.startDay)/leg.legDays)
                // JSON rounds dates to 13 significant digits. A midpoint can tie.
                let best=abs(leg.frames[nearest].t-pass.day)
                precondition(abs(leg.frames[pass.frame].t-pass.day) <= best+2e-10)
            }
            let path=leg.frames[0].ellipse(p,data.planets)
            let distances=path.map{$0.length}
            precondition((29...30).contains(distances.min()!) && (49...50).contains(distances.max()!))
            let pole=path[0].cross(path[90]).unit
            precondition((17...17.3).contains(acos(pole.z)*180 / .pi))
            for (i,frame) in leg.frames.enumerated() {
                let separation=(frame.positions[c]-frame.positions[p]).length*auKM
                precondition((19570...19630).contains(separation))
                precondition(frame.rates[p][3]>0 && frame.rates[p][3].isFinite)
                if i==leg.endIndex {precondition(frame.contributions[p] != 0 && frame.contributions[c] != 0)}
                precondition(frame.contributions.count == 25 && frame.contributions.allSatisfy { $0.isFinite })
                precondition(leg.nearestFrame(to:leg.fraction(i)) == i)
                if i > 0 { precondition(leg.fraction(i-1) < leg.fraction(i)) }
                for id in [21,22] {
                    let r=(frame.positions[id]-frame.positions[4]).length*auKM
                    precondition(data.planets[id].parent == 4)
                    precondition((id == 21 ? 9100...9650 : 23200...23700).contains(r))
                }
            }
        }
        for f in data.flights {
            precondition(f.frames.count == 865)
            precondition(f.frames.first!.t == 0 && f.last.t == f.duration)
            let mid = f.midpoint
            precondition(abs(f.frames[mid].t-f.duration/2) < 1e-9)
            if f.accel > 0 {
                precondition(f.frames[mid-1].alongG > 0 && f.frames[mid].alongG < 0)
            }
            let departure=data.flight(.departure,dest:f.dest,accel:f.accel)
            let leg=data.flight(.insertion,dest:f.dest,accel:f.accel)
            let start=departure.frames[0],exit=departure.last,cruise=f.frames[0]
            precondition(departure.leg.next == f.leg && f.leg.next == leg.leg && leg.leg.next == nil)
            precondition(start.t < 0 && start.n == 0 && start.k == 0 && start.contributions.allSatisfy{$0==0})
            precondition(exit.t == cruise.t && (exit.ship-cruise.ship).length == 0 && exit.v == cruise.v)
            precondition(exit.n != 0 && exit.n == cruise.n && exit.k == cruise.k && exit.contributions == cruise.contributions)
            let earth=data.planets[3], ignition=departure.departure!
            let boundary=(exit.ship-exit.positions[3]).length*auKM
            precondition(abs(boundary-100000)<0.001 && exit.relativeSpeed>sqrt(2*earth.mu/boundary))
            precondition(abs(ignition.radius-earth.radius-400)<2 && abs(ignition.circular-sqrt(earth.mu/ignition.radius))<1e-8)
            let burnFrame=departure.frames[ignition.burnIndex]
            if f.accel==0 {
                precondition(abs(burnFrame.relativeSpeed-ignition.circular-ignition.deltaV)<1e-8)
                precondition(exit.relativeSpeed < burnFrame.relativeSpeed)
            } else {
                precondition(abs(burnFrame.relativeSpeed-ignition.circular)<1e-8)
                precondition(abs(ignition.deltaV+f.accel*0.00980665*burnFrame.t*86400)<1e-8)
            }
            for (i,frame) in departure.frames.enumerated() {
                let r=(frame.ship-frame.positions[3]).length*auKM
                precondition(r>earth.radius+398 && r<100001)
                if i <= ignition.burnIndex {precondition(abs(r-ignition.radius)<0.1)}
                if i<departure.endIndex {
                    let next=departure.advance(departure.fraction(i),adaptive:true)
                    precondition(departure.nearestFrame(to:next) == i+1)
                }
            }
            let burn=leg.insertion!, entry=leg.frames[0], peri=leg.frames[burn.burnIndex]
            precondition(entry.t == f.last.t && (entry.ship-f.last.ship).length == 0)
            precondition(entry.contributions == f.last.contributions)
            for component in [\Frame.g, \Frame.k, \Frame.n] {
                let total=[departure,f,leg].reduce(0.0) { $0+($1.last[keyPath:component]-$1.frames[0][keyPath:component]) }
                precondition(abs(total-leg.last[keyPath:component])<1e-8)
            }
            precondition(entry.g == f.last.g && entry.k == f.last.k && entry.n == f.last.n)
            precondition(abs(burn.entrySpeed-f.last.relativeSpeed)<1e-8)
            precondition(burn.approachDV > 0 && burn.captureDV > 0)
            precondition(abs(burn.periSpeed-burn.circular-burn.captureDV)<1e-7)
            precondition(abs(peri.relativeSpeed-burn.circular)<1e-7)
            precondition(abs(leg.last.t-peri.t-burn.period)<1e-8 && leg.last.n != entry.n)
            let planet=data.planets[f.dest]
            precondition(abs(burn.radius/(f.dest == 4 ? 4500:200000)-1)<0.02)
            for frame in leg.frames[burn.burnIndex...] {
                let r=(frame.ship-frame.positions[f.dest]).length*auKM
                precondition(r > planet.radius && abs(r/burn.radius-1)<0.002)
                precondition(frame.relativeSpeed*frame.relativeSpeed/2 < planet.mu/r)
            }
            let cruiseRate = f.daysPerSecond(at:mid,adaptive:false)
            precondition(abs(f.daysPerSecond(at:mid,adaptive:true)-cruiseRate) < 1e-7)
            precondition(f.daysPerSecond(at:0,adaptive:true) < cruiseRate/5)
            precondition(f.daysPerSecond(at:f.endIndex,adaptive:true) < cruiseRate/5)
            for adaptive in [true,false] {
                var fraction=0.0, index=0, count=0
                while fraction < 1 {
                    fraction=f.advance(fraction,adaptive:adaptive)
                    let next=f.nearestFrame(to:fraction)
                    precondition(next > index)
                    if adaptive {precondition(next == index+1)}
                    index=next
                    count+=1
                }
                precondition(index == f.endIndex && count == (adaptive ? 864:480))
            }
            print("Verified three phases, clock continuity, playback, chart seeks, encounters and flip for \(f.target) \(f.drive)")
        }
    }
}
