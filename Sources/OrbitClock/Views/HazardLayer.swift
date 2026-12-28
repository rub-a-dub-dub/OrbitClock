import SwiftUI
extension Projection {
    func belt(_ c:inout GraphicsContext){
        guard si>0.005 else{return}
        var ring=Path()
        for au in [2.1,3.3] {
            let r=au*scale/extent
            let edge=CGRect(x:cx-r,y:cy-r*si,width:2*r,height:2*r*si)
            ring.addEllipse(in:edge)
            c.stroke(Path(ellipseIn:edge),with:.color(.purple.opacity(0.48)),style:StrokeStyle(lineWidth:1,dash:[3,4]))
        }
        c.fill(ring,with:.color(.purple.opacity(0.105)),style:FillStyle(eoFill:true))
    }
    func objects(_ c:inout GraphicsContext,_ data:DataSet,_ frame:Frame,_ focus:Int?,_ used:inout [CGRect]) {
        let targets=data.planets
        let lavender=Color(red:0.84,green:0.71,blue:1)
        if let focus, focus<16 {
            var arc=Path()
            arc.addLines(frame.ellipse(focus,targets).map{p($0).point})
            c.stroke(arc,with:.color(lavender.opacity(0.75)),style:StrokeStyle(lineWidth:1.35,dash:[7,4,2,4]))
            let current=p(frame.positions[focus])
            rule(&c,current.point,current.foot,lavender,[2,3])
            rule(&c,current.point,p(frame.ship).point,lavender.opacity(0.64),[2,5])
        }
        let marks=frame.positions.map{ p($0).point }
        for j in 9...15 {
            let q=marks[j]
            if q.x<0 || q.x>size.width || q.y<0 || q.y>size.height {continue}
            let r:Double=focus==j ? 6:4
            var diamond=Path()
            diamond.addLines([CGPoint(x:q.x-r,y:q.y),CGPoint(x:q.x,y:q.y-r),CGPoint(x:q.x+r,y:q.y),CGPoint(x:q.x,y:q.y+r)])
            diamond.closeSubpath()
            c.stroke(diamond,with:.color(.black),lineWidth:2)
            c.fill(diamond,with:.color(focus==j ? .white:lavender))
            if focus==j { c.stroke(circle(q,10),with:.color(lavender),lineWidth:1.4) }
            used.append(circle(q,r+4).boundingRect)
        }
        for j in 9...15 where scale/extent>33 || j==focus {
            label(&c,targets[j].name,marks[j],6,lavender,&used)
        }
    }
}
struct NavigationPanel:View {
    let data:DataSet,flight:Flight,index:Int
    @Binding var focus:Int?
    @Binding var overlay:Bool
    let seek:(Int)->Void
    var list:[Approach] { flight.passes }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:14) {
                HStack{
                    Text("Navigation watch").font(.title2.weight(.semibold))
                    Spacer()
                    Toggle("Overlay",isOn:$overlay).toggleStyle(.switch)
                }
                Text("3D separation from the ship · select an object").foregroundStyle(.secondary)
                HStack{
                    Text("Object");Spacer()
                    Text("Now").frame(width:103,alignment:.trailing)
                    Text("Leg minimum").frame(width:103,alignment:.trailing)
                }.font(.caption).foregroundStyle(.secondary).padding(.horizontal,6)
                ForEach(list,id:\.id){ pass in
                    let frame=flight.frames[index]
                    let range=(frame.positions[pass.id]-frame.ship).length
                    Button{
                        overlay=true;focus=pass.id
                    }label:{
                        HStack{
                            VStack(alignment:.leading,spacing:2){
                                Text(data.planets[pass.id].name).fontWeight(.medium)
                                Text(pass.group).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(rangeText(range)).frame(width:103,alignment:.trailing)
                            Text(rangeText(pass.distance)).frame(width:103,alignment:.trailing)
                        }.padding(6).background(focus==pass.id ? Color.purple.opacity(0.16):.clear,in:RoundedRectangle(cornerRadius:7)).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
                if let pass=list.first(where:{$0.id==focus}) ?? list.first {
                    Divider()
                    Text(data.planets[pass.id].name+" · closest approach").font(.headline)
                    Text(rangeText(pass.distance)+" at +"+number((pass.day-flight.startDay)*24,2)+" h into this leg").monospacedDigit()
                    HStack{
                        Button("Jump to nearest frame"){overlay=true;focus=pass.id;seek(pass.frame)}
                        Button("Clear orbit"){focus=nil}.disabled(focus==nil)
                    }
                }
                Divider()
                Label("Main belt · 2.1–3.3 AU guide",systemImage:"circle.dotted").foregroundStyle(.purple)
                Text("The violet band marks a range of distances from the Sun. Diamonds mark individual objects. A crossing on screen can occur at different heights or times.")
                Text("The watch covers seven minor bodies and seven moons. It omits dust and smaller debris. They cannot establish collision risk or clearance for a real mission.").foregroundStyle(.secondary)
            }.padding(18).monospacedDigit()
        }
    }

}
