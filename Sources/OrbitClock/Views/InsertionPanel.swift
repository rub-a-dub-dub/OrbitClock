import SwiftUI

struct InsertionPanel: View {
    let flight:Flight, burn:Insertion, index:Int, bodyRadius:Double
    let seek:(Int)->Void

    func maneuver(_ title:String,_ detail:String,_ amount:Double,_ frame:Int) -> some View {
        Button {seek(frame)} label:{
            HStack {
                VStack(alignment:.leading,spacing:4) {
                    Text(title).font(.headline)
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text("Δv "+number(amount,3)+" km/s").fontWeight(.medium)
            }.padding(10).background((index<burn.burnIndex)==(frame==0) ? Color.accentColor.opacity(0.15):Color.secondary.opacity(0.07),in:RoundedRectangle(cornerRadius:8))
        }.buttonStyle(.plain)
    }

    var body:some View {
        let current=flight.frames[index]
        let altitude=(current.ship-current.positions[flight.dest]).length*auKM-bodyRadius
        let elapsed=(current.t-flight.startDay)*24
        let coast=(flight.frames[burn.burnIndex].t-flight.startDay)*24
        ScrollView {
            VStack(alignment:.leading,spacing:13) {
                Text(flight.target+" orbit insertion").font(.title2.weight(.semibold))
                HStack {
                    Text(flight.phase(index)).font(.headline)
                    Spacer()
                    Text("+"+number(elapsed,2)+" h").foregroundStyle(.secondary)
                }
                HStack {
                    Text("Altitude above mean radius")
                    Spacer()
                    Text(number(altitude,0)+" km").fontWeight(.medium)
                }
                HStack {
                    Text("Speed relative to "+flight.target)
                    Spacer()
                    Text(number(current.relativeSpeed,3)+" km/s").fontWeight(.medium)
                }
                ProfilePlot(current:flight,index:index,kind:3,seek:seek).frame(height:150)
                Text("Relative speed in km/s over elapsed insertion time. The dashed line marks the second burn.").font(.caption).foregroundStyle(.secondary)
                Divider()
                maneuver("1  ·  Aim for a close pass","At cruise end",burn.approachDV,0)
                Text("Add sideways velocity to clear "+flight.target+". Incoming speed is "+number(burn.entrySpeed,3)+" km/s.")
                maneuver("2  ·  Circularize","At +"+number(coast,2)+" h",burn.captureDV,burn.burnIndex)
                Text("At closest approach, slow from "+number(burn.periSpeed,3)+" to "+number(burn.circular,3)+" km/s.")
                HStack {
                    Text("Total Δv").font(.headline)
                    Spacer()
                    Text(number(burn.captureDV+burn.approachDV,3)+" km/s").font(.headline)
                }
                Divider()
                Text("One parking orbit").font(.headline)
                Text(number(burn.radius,0)+" km from center  ·  "+number(burn.period*24,2)+" hours")
                Text("Ship clock since cruise end  "+signed(current.n-flight.frames[0].n,4)+" ms")
                Text("Both burns are instantaneous changes in velocity. The model omits burn duration, fuel and engine limits. Δv measures the vector change, including steering.").font(.callout).foregroundStyle(.secondary)
            }.padding(18).monospacedDigit()
        }
    }
}
