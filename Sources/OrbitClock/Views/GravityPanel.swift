import SwiftUI

struct GravityPanel: View {
    let data:DataSet, frame:Frame
    func value(_ x:Double)->String {
        if x == 0 {return "0"}
        if abs(x)<0.001 {return String(format:"%.2e",x)}
        return number(x,abs(x)<1 ? 5:3)
    }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:12) {
                Text("Gravity on the spacecraft").font(.title2.weight(.semibold))
                let pulls=data.planets.indices.map { i in
                    let r=(frame.positions[i]-frame.ship)*auKM
                    return r*(data.planets[i].mu*1000/pow(r.length,3))
                }
                let total=pulls.reduce(Point3.zero,+)
                HStack {
                    Text("Net pull now")
                    Spacer()
                    Text(value(total.length)+" m/s²").fontWeight(.semibold)
                }
                HStack {
                    Text("Gravity vs. Earth since departure")
                    Spacer()
                    Text(signed(frame.g,4)+" ms").foregroundStyle(.mint).fontWeight(.semibold)
                }
                Divider()
                HStack {
                    Text("Body")
                    Spacer()
                    Text("Pull · m/s²").frame(width:105,alignment:.trailing)
                    Text("Clock Δ · ms").frame(width:110,alignment:.trailing)
                }.font(.caption).foregroundStyle(.secondary)
                ForEach(data.planets.indices,id:\.self){ i in
                    if [9,16,21,BodyID.pluto].contains(i){Divider()}
                    HStack {
                        Text(data.planets[i].name)
                        Spacer()
                        Text(value(pulls[i].length)).frame(width:105,alignment:.trailing)
                        Text(value(frame.contributions[i])).frame(width:110,alignment:.trailing)
                    }
                }
                Divider()
                Text("Pull is the current acceleration toward each body. The net pull sums the vectors and excludes engine thrust.")
                Text("Clock Δ accumulates each body’s gravitational effect on the ship relative to Earth’s surface. Positive values add time to the ship’s clock. Motion is shown separately in Clocks.").foregroundStyle(.secondary)
            }.padding(18).monospacedDigit()
        }
    }
}
