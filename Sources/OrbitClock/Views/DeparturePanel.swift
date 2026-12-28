import SwiftUI

struct DeparturePanel: View {
    let flight:Flight, burn:Departure, index:Int, earth:Planet
    let seek:(Int)->Void

    func reading(_ label:String,_ value:String) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).fontWeight(.medium)
        }
    }

    var body:some View {
        let frame=flight.frames[index]
        let ignition=flight.frames[burn.burnIndex]
        let powered=flight.accel>0
        let radius=(frame.ship-frame.positions[3]).length*auKM
        let elapsed=(frame.t-flight.startDay)*24
        let engine=powered && index>=burn.burnIndex ? flight.drive:"Off"
        ScrollView {
            VStack(alignment:.leading,spacing:12) {
                HStack {
                    Text("Earth departure").font(.title2.weight(.semibold))
                    Spacer()
                    Text(powered ? "Fusion · "+flight.drive:"Coast").foregroundStyle(flight.color)
                }
                HStack {
                    Text(flight.phase(index)).font(.headline)
                    Spacer()
                    Text("+"+number(elapsed,2)+" h").foregroundStyle(.secondary)
                }
                reading("Altitude above Earth",number(radius-earth.radius,0)+" km")
                reading("Speed relative to Earth",number(frame.relativeSpeed,3)+" km/s")
                reading("Local escape speed",number(sqrt(2*earth.mu/radius),3)+" km/s")
                reading("Engine acceleration",engine)
                ProfilePlot(current:flight,index:index,kind:3,seek:seek).frame(height:140)
                Text("Earth-relative speed in km/s. The dashed line marks ignition.").font(.caption).foregroundStyle(.secondary)
                Divider()
                Text("Parking orbit").font(.headline)
                Text("Fly a quarter orbit at about "+number(burn.radius-earth.radius,0)+" km altitude before ignition.")
                Button { seek(burn.burnIndex) } label:{
                    HStack {
                        VStack(alignment:.leading,spacing:4) {
                            Text(flight.ignitionTitle).font(.headline)
                            Text("At +"+number((ignition.t-flight.startDay)*1440,1)+" min").font(.caption)
                        }
                        Spacer()
                        Text("Δv "+number(burn.deltaV,3)+" km/s").fontWeight(.medium)
                    }.padding(10).background(Color.accentColor.opacity(0.15),in:RoundedRectangle(cornerRadius:8))
                }.buttonStyle(.plain)
                if powered {
                    Text("Thrust follows Earth-relative velocity for "+number(-ignition.t*60*24,1)+" min. Δv sums thrust over time. Gravity also changes the ship’s speed.")
                } else {
                    Text("An instantaneous prograde burn raises speed from "+number(burn.circular,3)+" to "+number(ignition.relativeSpeed,3)+" km/s. The ship then coasts uphill.")
                }
                Divider()
                Text("Cruise entry at 100,000 km from Earth’s center").font(.headline)
                reading("Outbound speed",number(flight.last.relativeSpeed,3)+" km/s")
                reading("Departure duration",number(flight.legDays*24,2)+" h")
                reading("Ship clock vs. Earth now",signed(frame.n*1000,2)+" µs")
            }.padding(18).monospacedDigit()
        }
    }
}
