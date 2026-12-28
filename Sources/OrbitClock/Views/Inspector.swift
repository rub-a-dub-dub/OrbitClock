import SwiftUI
private let tones:[Color]=[.teal,.orange,.blue]
private let titles=["Gravity","Velocity","Combined"]
extension Frame { var values:[Double]{[g,k,n]} }
struct Inspector:View {
    let data:DataSet,flight:Flight,thrust:Double,index:Int
    @Binding var selected:Int
    let seek:(Int)->Void
    let switchTo:(Flight)->Void
    @State private var lines:Set<Int>=[0,1,2]
    var body:some View {
        let frame=flight.frames[index]
        ScrollView{
            VStack(alignment:.leading,spacing:14){
                Text("Spacecraft clock vs. Earth").font(.title2.weight(.semibold))
                HStack(alignment:.firstTextBaseline){
                    Text(flight.leg == .departure ? signed(frame.n*1000,2)+" µs" : signed(frame.n,4)+" ms").font(.system(size:31,weight:.medium,design:.rounded))
                    Text(frame.n==0 ? "in sync" : frame.n<0 ? "behind" : "ahead").foregroundStyle(.secondary)
                }
                HStack(spacing:5){
                    ForEach(0..<3,id:\.self){ i in
                        Button{
                            if lines.contains(i){if lines.count>1{lines.remove(i)}}else{lines.insert(i)}
                        }label:{
                            VStack(alignment:.leading,spacing:5){
                                HStack(spacing:5){
                                    Circle().fill(lines.contains(i) ? tones[i]:Color.secondary.opacity(0.25)).frame(width:8,height:8)
                                    Text(titles[i]).font(.callout)
                                }
                                Text(flight.leg == .departure ? signed(frame.values[i]*1000,2)+" µs" : signed(frame.values[i],3)+" ms").fontWeight(.medium)
                            }.frame(maxWidth:.infinity,alignment:.leading)
                        }.buttonStyle(.plain).help("Show or hide "+titles[i].lowercased())
                    }
                }
                Text("Cumulative since Earth parking orbit").font(.caption).foregroundStyle(.secondary)
                ClockPlot(f:flight,index:index,lines:lines,seek:seek).frame(height:173)
                Divider()
                PhaseClocks(legs:Leg.allCases.map { data.flight($0,dest:flight.dest,accel:flight.accel) },current:flight.leg)
                Divider()
                Text("Through cruise end").font(.headline)
                HStack{
                    Text("Route").frame(width:77,alignment:.leading)
                    Spacer();Text("Days").frame(width:57,alignment:.trailing)
                    Text("Peak km/s").frame(width:76,alignment:.trailing)
                    Text("Net ms").frame(width:80,alignment:.trailing)
                }.font(.caption).foregroundStyle(.secondary).padding(.horizontal,7)
                VStack(spacing:1){
                    ForEach(data.flights.indices,id:\.self){ j in
                        let other=data.flights[j]
                        if other.accel==0 || other.accel==thrust{
                            Button{switchTo(other)}label:{
                                HStack(spacing:6){
                                    Text(other.target).frame(width:47,alignment:.leading)
                                    Text(other.drive).foregroundStyle(.secondary)
                                    Spacer()
                                    Text(number(other.duration,other.accel==0 ? 0:2)).frame(width:57,alignment:.trailing)
                                    Text(number(other.peak,0)).frame(width:76,alignment:.trailing)
                                    Text(signed(other.last.n,1)).frame(width:80,alignment:.trailing)
                                }.padding(7).background(other.dest==flight.dest && other.accel==flight.accel ? Color.accentColor.opacity(0.13):.clear,in:RoundedRectangle(cornerRadius:7)).contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }
                }
                Divider()
                Text("Planets and Pluto vs. Earth").font(.headline)
                Text("Current rates in µs per Earth day").font(.callout).foregroundStyle(.secondary)
                VStack(spacing:2){
                    HStack(spacing:0){
                        Text("Body");Spacer()
                        ForEach(["Gravity","Motion","Total"],id:\.self){label in Text(label).frame(width:78,alignment:.trailing)}
                    }.font(.caption).foregroundStyle(.secondary).padding(.horizontal,7)
                    ForEach(BodyID.solarOrbiters,id:\.self){ i in
                        if i==BodyID.pluto {Divider()}
                        Button{selected=i}label:{
                            HStack(spacing:0){
                                Text(data.planets[i].name);Spacer()
                                ForEach(1...3,id:\.self){ j in Text(signed(frame.rates[i][j],0)).frame(width:78,alignment:.trailing)}
                            }.padding(.horizontal,7).padding(.vertical,4).background(i==selected ? Color.accentColor.opacity(0.12):.clear,in:RoundedRectangle(cornerRadius:6)).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
            }.padding(19).monospacedDigit()
        }
    }
}
struct PhaseClocks:View {
    let legs:[Flight], current:Leg
    func row(_ label:String,_ values:[Double]) -> some View {
        HStack(spacing:2) {
            Text(label)
            Spacer()
            ForEach(0..<3,id:\.self){ i in
                Text(signed(values[i],4)).frame(width:88,alignment:.trailing)
            }
        }.padding(.horizontal,5).padding(.vertical,4)
    }
    var body:some View {
        VStack(alignment:.leading,spacing:3) {
            Text("Clock change by phase · ms").font(.headline)
            HStack(spacing:2) {
                Text("Full phase")
                Spacer()
                ForEach(0..<3,id:\.self) { i in
                    Text(titles[i]).foregroundStyle(tones[i]).frame(width:88,alignment:.trailing)
                }
            }.padding(.horizontal,5).foregroundStyle(.secondary)
            ForEach(legs.indices,id:\.self) { j in
                let leg=legs[j]
                row(leg.leg.rawValue,(0..<3).map{leg.last.values[$0]-leg.frames[0].values[$0]})
                    .background(leg.leg == current ? Color.accentColor.opacity(0.12):.clear,in:RoundedRectangle(cornerRadius:5))
            }
            Divider()
            row("Mission",legs[2].last.values).fontWeight(.semibold)
            Text("Includes one orbit at the destination. Each row shows the predicted change over the entire phase.").foregroundStyle(.secondary)
        }.font(.caption).monospacedDigit()
    }
}
struct ClockPlot:View {
    let f:Flight,index:Int,lines:Set<Int>,seek:(Int)->Void
    var body:some View {
        GeometryReader{geo in
            Canvas{c,size in
                let left=62.0,w=size.width-left-8,h=size.height-34
                var low=Double.infinity,high = -Double.infinity
                for r in f.frames{for j in lines {let y=r.values[j];low=min(low,y);high=max(high,y)}}
                if lines.isEmpty {return}
                if f.insertion==nil {low=min(0,low);high=max(0,high)}
                let span=max(0.0001,high-low)
                let scale=f.leg == .departure ? 1000.0:1.0
                func x(_ i:Int)->Double {left+w*f.fraction(i)}
                func y(_ v:Double)->Double {10+h*(high-v)/span}
                func rule(_ a:CGPoint,_ b:CGPoint,_ color:Color,_ d:[CGFloat]=[]){
                    var p=Path();p.move(to:a);p.addLine(to:b);c.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:1,dash:d))
                }
                for i in 0...4 {
                    let v=low+Double(i)*span/4,yy=y(v)
                    rule(CGPoint(x:left,y:yy),CGPoint(x:left+w,y:yy),.secondary.opacity(0.18))
                    c.draw(Text(number(v*scale,span*scale<10 ? 2:span*scale<100 ? 1:0)).font(.caption2).foregroundColor(.secondary),at:CGPoint(x:left-7,y:yy),anchor:.trailing)
                }
                if low<=0 && high>=0 {rule(CGPoint(x:left,y:y(0)),CGPoint(x:left+w,y:y(0)),.secondary.opacity(0.6))}
                for j in [2,1,0] where lines.contains(j){
                    var p=Path()
                    for i in f.frames.indices{
                        let a=CGPoint(x:x(i),y:y(f.frames[i].values[j]))
                        if i==0{p.move(to:a)}else{p.addLine(to:a)}
                    }
                    c.stroke(p,with:.color(tones[j]),style:StrokeStyle(lineWidth:j==2 ? 3.4:1.8,lineCap:.round,dash:j==1 ? [5,5]:[]))
                }
                if f.accel>0 || f.leg != .cruise {rule(CGPoint(x:x(f.eventIndex),y:10),CGPoint(x:x(f.eventIndex),y:h+10),.secondary,[3,4])}
                rule(CGPoint(x:x(index),y:6),CGPoint(x:x(index),y:h+14),.primary.opacity(0.65))
                for j in lines{
                    let dot=Path(ellipseIn:CGRect(x:x(index)-3.5,y:y(f.frames[index].values[j])-3.5,width:7,height:7))
                    c.fill(dot,with:.color(tones[j]))
                }
                c.draw(Text(f.leg == .departure ? "µs" : f.leg == .cruise ? "Cruise":"Approach").font(.caption).foregroundColor(.secondary),at:CGPoint(x:left,y:h+26),anchor:.leading)
                c.draw(Text(f.leg != .cruise ? "Burn":f.accel>0 ? "Flip":"Halfway").font(.caption).foregroundColor(.secondary),at:CGPoint(x:x(f.eventIndex),y:h+26))
                c.draw(Text(f.leg == .departure ? "Cruise" : f.leg == .cruise ? number(f.duration,f.accel>0 ? 2:0)+" d":"Orbit end").font(.caption).foregroundColor(.secondary),at:CGPoint(x:x(f.endIndex),y:h+26),anchor:.trailing)
            }.contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).onChanged{event in
                seek(f.nearestFrame(to:(event.location.x-62)/(geo.size.width-70)))
            }).accessibilityLabel(f.leg == .departure ? "Accumulated time difference in microseconds." : "Accumulated time difference in milliseconds. Drag to scrub flight.")
        }
    }
}
