import SwiftUI
struct OrbitView:View {
    let data:DataSet,flight:Flight,index:Int,scene:Int,wellsOn:Bool
    let hazards:Bool,focus:Int?
    let gain:Double,residual:Bool,follow:Bool
    @Binding var selected:Int
    @Binding var tilt:Double; @Binding var yaw:Double; @Binding var zoom:Double
    @State private var origin:CGPoint?
    @State private var savedZoom:Double?
    var trackingScale:Double {
        guard follow,scene==flight.localScene else {return 1}
        let sample=flight.frames[index]
        if let departure=flight.departure {
            let range=(sample.ship-sample.positions[3]).length*auKM
            return 460000/max(1.45*range,2.6*departure.radius)
        }
        guard let burn=flight.insertion else {return 1}
        let range=(sample.ship-sample.positions[flight.dest]).length*auKM
        let extent=flight.dest==4 ? 60000.0:2250000.0
        return max(1,extent/max(1.25*range,2.5*burn.radius))
    }
    var body:some View {
        GeometryReader{geo in
            let sceneMap=Projection(size:geo.size,scene:scene,dest:flight.dest,tilt:tilt,yaw:yaw,zoom:zoom*trackingScale,wellsOn:wellsOn,centerBody:flight.frames[index].positions[GravityField.primary(scene)],gain:gain,residual:residual)
            Canvas{ c,s in
                sceneMap.render(&c,data,flight,index,selected,hazards,focus)
            }.contentShape(Rectangle()).gesture(DragGesture(minimumDistance:2).onChanged{event in
                if origin==nil {origin=CGPoint(x:yaw,y:tilt)}
                yaw=origin!.x+event.translation.width*0.32
                tilt=min(90,max(0,origin!.y-event.translation.height*0.24))
            }.onEnded{_ in origin=nil})
            .simultaneousGesture(MagnificationGesture().onChanged{scale in
                if savedZoom==nil {savedZoom=zoom}
                zoom=min(48,max(0.55,scale*savedZoom!))
            }.onEnded{_ in savedZoom=nil})
            .onTapGesture{point in
                var best=24.0
                for i in sceneMap.displayed where i<9 || i==BodyID.pluto {
                    let p=sceneMap.p(flight.frames[index].positions[i]).point
                    let d=hypot(p.x-point.x,p.y-point.y)
                    if d<best {selected=i;best=d}
                }
            }
            .accessibilityLabel("Orbit view for "+(scene>=4 ? data.planets[GravityField.primary(scene)].name:flight.target))
        }
    }
}
