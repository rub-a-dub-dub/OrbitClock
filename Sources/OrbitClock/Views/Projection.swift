import SwiftUI
struct Projection {
 let size:CGSize,scene:Int,dest:Int,tilt:Double,yaw:Double,zoom:Double,wellsOn:Bool
 let centerBody:Point3
 let gain:Double,residual:Bool
 var local:Bool {scene>=4}
 var host:Int {GravityField.primary(scene)}
 var displayed:[Int] {
    switch scene {
    case 4: return [3,16]
    case 5: return [5,17,18,19,20]
    case 6: return [4,21,22]
    case 7: return [BodyID.pluto,BodyID.charon]
    default: return [0]+BodyID.solarOrbiters
    }
 }
 var extent:Double {scene==7 ? 24500/auKM:scene==6 ? 60000/auKM:scene==4 ? 460000/auKM:scene==5 ? 2250000/auKM:scene==0 ? 51.0 : scene==3 ? 3.65 : scene==2 || dest==4 ? 1.76 : 5.74}
 var cx:Double {size.width/2}
 var cy:Double {size.height/2+8}
 var si:Double {sin(tilt * .pi/180)}
 var co:Double {cos(tilt * .pi/180)}
 var scale:Double {
    // Charon's orbit is steeply tilted and can project to full height even
    // when the ecliptic is edge-on. Keep it clear of the top controls.
    let vertical=scene==7 ? (size.height-220)/2 : (size.height-155)/(2*max(0.47,si+0.16))
    return max(1,min(size.width*0.445,vertical))*zoom
 }
 struct P {
    let point:CGPoint,foot:CGPoint,z:Double,depth:Double
 }
 func p(_ position:Point3)->P {
    let a=position-centerBody

    let k=1/extent
    let t=yaw * .pi/180
    let x=(a.x*cos(t)-a.y*sin(t))*k,y = -(a.x*sin(t)+a.y*cos(t))*k
    let z=a.z*k
    let foot=CGPoint(x:cx+x*scale,y:cy+y*si*scale)
    return P(point:CGPoint(x:foot.x,y:foot.y-z*co*scale),foot:foot,z:z,depth:y*co+z*si)
 }
 func render(_ c:inout GraphicsContext,_ data:DataSet,_ flight:Flight,_ index:Int,_ selected:Int,_ hazards:Bool,_ focus:Int?) {
    let frame=flight.frames[index]
    let planets=frame.positions.map(p)
    let center=CGPoint(x:cx,y:cy)
    c.fill(Path(CGRect(origin:.zero,size:size)),with:.radialGradient(Gradient(colors:[Color(red:0.064,green:0.116,blue:0.19),Color(red:0.018,green:0.034,blue:0.063)]),center:center,startRadius:1,endRadius:max(cx,cy)*1.25))
    for j in 1...550 {
        let x=abs(sin(Double(j)*132.2)*457.12).truncatingRemainder(dividingBy:1)*size.width
        let y=abs(cos(Double(j)*727.67)*724.61).truncatingRemainder(dividingBy:1)*size.height
        let r=j%9==0 ? 0.92:0.49
        c.fill(circle(CGPoint(x:x,y:y),r),with:.color(.white.opacity(0.14+Double(j%7)*0.054)))
    }
    let unit=scale/extent
    let tick=([100.0,500,1000,5000,10000,50000,100000,250000,500000].map{$0/auKM} + [0.01,0.025,0.05,0.1,0.25,0.5,1.0,2.0,5.0,10.0]).last(where:{$0*unit<112}) ?? 0.01
    let width=tick*unit
    let x0=size.width-24-width
    let y0=size.height-82
    rule(&c,CGPoint(x:x0,y:y0),CGPoint(x:x0+width,y:y0),.white)
    for x1 in [x0,x0+width]{rule(&c,CGPoint(x:x1,y:y0-3),CGPoint(x:x1,y:y0+3),.white)}
    c.draw(Text(local ? String(format:"%.0f km",tick*auKM):String(format:"%g AU",tick)).font(.caption).foregroundColor(.white),at:CGPoint(x:x0+width/2,y:y0-12))
    if wellsOn { field(&c,frame,data,planets,hazards) }
    else {
        let grid=Path(ellipseIn:CGRect(x:cx-scale*1.06,y:cy-scale*si*1.06,width:scale*2.12,height:scale*si*2.12))
        c.fill(grid,with:.color(.cyan.opacity(0.022)))
        c.stroke(grid,with:.color(.cyan.opacity(0.14)),lineWidth:0.7)
        for j in -10...10 {
            let u=Double(j)*0.1,v=sqrt(1.06*1.06-u*u)
            let a=CGPoint(x:cx+scale*u,y:cy-scale*v*si),b=CGPoint(x:cx+scale*u,y:cy+scale*v*si)
            let d=CGPoint(x:cx-scale*v,y:cy+scale*u*si),e=CGPoint(x:cx+scale*v,y:cy+scale*u*si)
            rule(&c,a,b,.cyan.opacity(0.09));rule(&c,d,e,.cyan.opacity(0.09))
        }
    }
    if hazards && !local {belt(&c)}
    for i in displayed where i != host {
        let path=frame.ellipse(i,data.planets).map(p)
        let highlighted=local ? focus==i : selected==i
        if highlighted {
            var band=Path()
            band.addLines(path.map{$0.point}+path.reversed().map{$0.foot})
            band.closeSubpath()
            c.fill(band,with:.color(.cyan.opacity(0.12)),style:FillStyle(eoFill:true))
            for j in stride(from:0,to:360,by:12){rule(&c,path[j].point,path[j].foot,.cyan.opacity(0.4))}
        }
        for front in [false,true] {
            for lower in [false,true] {
                var line=Path(),on=false
                for j in 1..<path.count {
                    let q=path[j-1]
                    if (q.depth>0) != front || (q.z < 0) != lower {on=false;continue}
                    if !on{line.move(to:q.point)}
                    line.addLine(to:path[j].point);on=true
                }
                let tone=highlighted ? Color.cyan:Color(red:0.66,green:0.81,blue:0.99)
                let alpha=highlighted ? 0.95:front ? 0.64:0.38
                c.stroke(line,with:.color(tone.opacity(alpha)),style:StrokeStyle(lineWidth:highlighted ? 2.0:front ? 1.4:1,dash:lower ? [5,3]:[]))
            }
        }
        let a=planets[i]
        if abs(a.point.y-a.foot.y)>4{
            rule(&c,a.point,a.foot,.white.opacity(0.45),[2,3])
            c.fill(circle(a.foot,2),with:.color(.white.opacity(0.44)))
        }
    }
    if !local && flight.leg == .cruise && flight.accel>0 && index>0 {
        for i in [3,dest] {
            let trail=flight.frames[0...index].map{p($0.positions[i]).point}
            let tint:Color=i==3 ? .mint:.cyan
            var arc=Path()
            arc.addLines(trail)
            c.stroke(arc,with:.color(tint),lineWidth:3.2)
            c.stroke(circle(trail[0],4),with:.color(tint),lineWidth:1.8)
        }
    }
    // The local trail follows the parent at each sample, including during long coasts.
    let route=flight.frames.map{p(($0.ship-$0.positions[host])+centerBody)},craft=route[index].point
    for j in stride(from:0,through:flight.endIndex,by:flight.endIndex/30){rule(&c,route[j].point,route[j].foot,.orange.opacity(0.4))}
    var past=Path(),future=Path()
    past.addLines(route[0...index].map{$0.point})
    future.addLines(route[index...].map{$0.point})
    c.stroke(future,with:.color(.orange.opacity(0.87)),style:StrokeStyle(lineWidth:2.6,dash:[6,4]))
    c.stroke(past,with:.color(.orange),style:StrokeStyle(lineWidth:3.3,lineCap:.round))
    let small=min(1.0,scale/extent/115)
    var radii:[Double]=[max(3,18*small),max(1.4,4.2*small),max(1.7,6*small),max(2,7*small),max(1.7,5.4*small),min(14,scale/extent*0.54),11,9,8.4]
    if !local {
        radii += Array(repeating:0,count:data.planets.count-radii.count)
        radii[BodyID.pluto]=max(3.2,5.5*small)
    }
    if local {
        radii=data.planets.map{max(4.6,$0.radius*unit/auKM)}
        radii[host]=max(10,radii[host])
    }
    let factor=local ? 1:min(1.16,max(0.64,scale/365))
    var used=displayed.map {circle(planets[$0].point,radii[$0]*factor+6).boundingRect}
    used.append(circle(craft,11).boundingRect)
    for i in displayed.sorted(by:{planets[$0].depth<planets[$1].depth}){
        let xy=planets[i].point
        globe(&c,i,xy,radii[i]*factor,local ? i==focus:i==selected)
    }
    if let departure=flight.departure, host==3 {
        let q=route[departure.burnIndex].point
        c.stroke(circle(q,6),with:.color(.orange),lineWidth:1.8)
        label(&c,flight.ignitionTitle,q,7,.orange,&used)
    }
    if let insertion=flight.insertion, host==dest {
        for j in [0,insertion.burnIndex] {
            let q=route[j].point
            c.stroke(circle(q,6),with:.color(.orange),lineWidth:1.8)
            label(&c,j==0 ? "Approach burn":"Circularization",q,7,.orange,&used)
        }
    }
    for j in [0,flight.endIndex] where !local && flight.leg == .cruise {
        let q=route[j].point,host=planets[j==0 ? 3:dest].point
        if hypot(host.x-q.x,host.y-q.y)>22 && flight.accel==0 {
            c.stroke(circle(q,4.5),with:.color(.orange),lineWidth:2)
            label(&c,j==0 ? "Cruise start":"Cruise end",q,6,.orange,&used)
        }
    }
    let a=route[max(0,index-1)].point,b=route[min(flight.endIndex,index+1)].point
    let theta=atan2(b.y-a.y,b.x-a.x)
    var marker=c
    marker.translateBy(x:craft.x,y:craft.y);marker.rotate(by:.radians(theta));if small<0.26 {marker.scaleBy(x:0.46,y:0.46)}
    var ship=Path()
    ship.addLines([CGPoint(x:11,y:0),CGPoint(x:-7,y:-6),CGPoint(x:-4,y:0),CGPoint(x:-7,y:6)])
    ship.closeSubpath()
    marker.stroke(ship,with:.color(.black.opacity(0.85)),lineWidth:3)
    marker.fill(ship,with:.color(.orange));marker.stroke(ship,with:.color(.white),lineWidth:1)
    if hazards && !local {objects(&c,data,frame,focus,&used)}
    if scene==7 {
        let primary=BodyID.pluto, moon=BodyID.charon
        let fraction=data.planets[moon].mu/(data.planets[primary].mu+data.planets[moon].mu)
        let point=p(frame.positions[primary]+(frame.positions[moon]-frame.positions[primary])*fraction).point
        c.stroke(circle(point,3),with:.color(.white),lineWidth:1.2)
        label(&c,"Barycenter",point,3,.white,&used)
    }
    for i in displayed.sorted(by: { $0==selected && $1 != selected }) {
        if small<0.24 && i<5 && i != selected && i != 0 { continue }
        label(&c,data.planets[i].name,planets[i].point,radii[i]*factor,i==selected ? .cyan:.white,&used)
    }
 }
 func circle(_ a:CGPoint,_ r:Double)->Path {Path(ellipseIn:CGRect(x:a.x-r,y:a.y-r,width:r*2,height:r*2))}
 func rule(_ c:inout GraphicsContext,_ a:CGPoint,_ b:CGPoint,_ color:Color,_ dash:[CGFloat]=[]){
    var path=Path();path.move(to:a);path.addLine(to:b)
    c.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:0.85,dash:dash))
 }
 func label(_ c:inout GraphicsContext,_ title:String,_ a:CGPoint,_ r:Double,_ color:Color,_ used:inout [CGRect]){
    if a.x<0 || a.y<0 || a.x>size.width || a.y>size.height {return}
    let text=Text(title).font(.system(size:13,weight:.medium)).foregroundColor(color)
    let w=c.resolve(text).measure(in:size).width+10
    for offset in stride(from:0,through:96,by:12) {
        for dir in [0,4,2,6,1,7,3,5] {
            let theta=Double(dir)*Double.pi/4
            let x=a.x+sin(theta)*(r+w/2+9+Double(offset))
            let y=a.y-cos(theta)*(r+20+Double(offset))
            let box=CGRect(x:x-w/2,y:y-10,width:w,height:20)
            if box.minX<2 || box.minY<78 || box.maxY>size.height-66 || box.maxX>size.width-2 || used.contains(where:{$0.intersects(box)}){continue}
            if offset>0{rule(&c,a,CGPoint(x:x,y:y),color.opacity(0.44))}
            c.fill(Path(roundedRect:box,cornerRadius:5),with:.color(Color(red:0.026,green:0.053,blue:0.1).opacity(0.82)))
            c.draw(text,at:CGPoint(x:x,y:y));used.append(box);return
        }
    }
 }
 func globe(_ c:inout GraphicsContext,_ i:Int,_ a:CGPoint,_ r:Double,_ selected:Bool){
    let base:[Color]=[.yellow,.gray,.orange,.blue,Color(red:0.95,green:0.33,blue:0.16),Color(red:0.86,green:0.61,blue:0.42),Color(red:0.99,green:0.8,blue:0.52),.mint,.indigo]
    let shade=i<base.count ? base[i]:[Color.gray,.yellow,.mint,.brown,.gray,.orange,.mint,Color(red:0.87,green:0.69,blue:0.50),.gray][i-16]
    if selected{c.stroke(circle(a,r+5),with:.color(.cyan),lineWidth:1.35)}
    if i==0{
        c.fill(circle(a,r*3.6),with:.radialGradient(Gradient(colors:[.orange,.orange.opacity(0.23),.clear]),center:a,startRadius:r*0.4,endRadius:r*3.6))
    }
    var obj=c
    obj.translateBy(x:a.x,y:a.y);obj.rotate(by:.degrees(i==6 ? -21:10))
    let shape=circle(.zero,r)
    let colors:[Color]=i==0 ? [.white,.yellow,.orange]:[.white,shade,shade,.black]
    obj.fill(shape,with:.radialGradient(Gradient(colors:colors),center:CGPoint(x:-r*0.4,y:-r*0.42),startRadius:0,endRadius:r*1.48))
    var surface=obj
    surface.clip(to:shape)
    if i==BodyID.pluto {
        surface.fill(circle(CGPoint(x:-r*0.08,y:r*0.15),r*0.36),with:.color(.white.opacity(0.55)))
        surface.fill(circle(CGPoint(x:r*0.3,y:r*0.03),r*0.31),with:.color(.white.opacity(0.46)))
        surface.fill(circle(CGPoint(x:-r*0.83,y:r*0.27),r*0.37),with:.color(.brown.opacity(0.62)))
    }
    if i==4 {
        for j in 0..<14 {
            let angle=Double(j)*2.4
            let orbit=Double(j%6+1)*r/7
            surface.fill(circle(CGPoint(x:cos(angle)*orbit,y:sin(angle)*orbit),r*0.14),with:.color(.brown.opacity(0.32)))
        }
        surface.fill(circle(CGPoint(x:0,y:-r),r*0.25),with:.color(.white.opacity(0.65)))
    }
    if i==5 || i==6 || i==3{
        for j in -5...5 {
            let y=Double(j)*r*0.19
            var b=Path();b.move(to:CGPoint(x:-r,y:y));b.addQuadCurve(to:CGPoint(x:r,y:y+1),control:CGPoint(x:0,y:y+r*0.24))
            surface.stroke(b,with:.color(j%2==0 ? .white.opacity(0.4):.brown.opacity(0.36)),lineWidth:r*0.11)
        }
    }
    if i==6 {
        var ring=Path();ring.move(to:CGPoint(x:-r,y:0))
        ring.addCurve(to:CGPoint(x:r,y:0),control1:CGPoint(x:-r*4.2,y:r*0.75),control2:CGPoint(x:r*4.2,y:r*0.75))
        obj.stroke(ring,with:.color(shade.opacity(0.84)),lineWidth:2.6)
    }
 }
}
