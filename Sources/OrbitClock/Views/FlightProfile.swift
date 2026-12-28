import SwiftUI

private let profileColors:[Color]=[.secondary,.teal,.blue,.orange]
extension Flight {
    var color:Color {profileColors[accel==0 ? 0:accel<0.2 ? 1:accel<0.5 ? 2:3]}
}
struct FlightProfile:View {
    let data:DataSet,flight:Flight,index:Int
    let seek:(Int)->Void
    let switchTo:(Flight)->Void
    @State private var magnitude=false
    var body:some View {
        let f=flight,frame=f.frames[index]
        let options=data.flights.filter{$0.dest==f.dest}
        ScrollView{
            VStack(alignment:.leading,spacing:13){
                HStack{
                    Text(f.target+" flight profile").font(.title2.weight(.semibold))
                    Spacer()
                    Text(f.drive).font(.headline).foregroundStyle(f.color)
                }
                HStack{
                    Text("Cruise day "+number(frame.t,2)+" / "+number(f.duration,2))
                    Spacer()
                    Text(f.accel==0 ? "Engine off" : index==f.endIndex ? "Cruise end" : index<f.midpoint ? "Accelerating" : index==f.midpoint ? "Flip" : "Braking").foregroundStyle(.secondary)
                }
                HStack{
                    Text("Speed").font(.headline)
                    Spacer()
                    Text(number(frame.v,1)+" km/s").font(.headline).foregroundStyle(f.color)
                }
                ProfilePlot(current:f,index:index,kind:0,seek:seek).frame(height:147)
                HStack{
                    Text("Acceleration").font(.headline)
                    Spacer()
                    let places=f.accel==0 ? 6:3
                    Text((magnitude ? number(frame.netG,places) : signed(frame.alongG,places))+" g").font(.headline).foregroundStyle(f.color)
                }
                Picker("Acceleration",selection:$magnitude){
                    Text("Along velocity").tag(false)
                    Text("Net magnitude").tag(true)
                }.labelsHidden().pickerStyle(.segmented)
                ProfilePlot(current:f,index:index,kind:magnitude ? 2:1,seek:seek).frame(height:135)
                Text("Horizontal axis · fraction of this trip").foregroundStyle(.secondary).font(.caption)
                Divider()
                HStack{
                    Text("Drive");Spacer()
                    Text("Days").frame(width:53,alignment:.trailing)
                    ForEach(["Start","Peak","End"],id:\.self){s in Text(s).frame(width:59,alignment:.trailing)}
                }.padding(.horizontal,6).foregroundStyle(.secondary).font(.caption)
                VStack(spacing:3){
                    ForEach(options,id:\.accel){item in
                        Button{switchTo(item)}label:{
                            HStack{
                                Circle().fill(item.color).frame(width:8,height:8)
                                Text(item.drive)
                                Spacer()
                                Text(number(item.duration,item.accel>0 ? 2:0)).frame(width:53,alignment:.trailing)
                                ForEach([0,1,2],id:\.self){j in
                                    let speeds=[item.frames[0].v,item.peak,item.last.v]
                                    Text(number(speeds[j],1)).frame(width:59,alignment:.trailing)
                                }
                            }.padding(6).background(item.accel==f.accel ? Color.accentColor.opacity(0.14):.clear,in:RoundedRectangle(cornerRadius:6)).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
                Text("Speeds in km/s relative to the Solar System barycenter. Select a row to load that drive.").font(.callout).foregroundStyle(.secondary)
                Divider()
                if f.accel>0 {
                    Text("Flip after "+number(f.duration/2,2)+" days").font(.headline)
                    Text("Engine acceleration is "+number(f.outbound,4)+" g outbound and "+number(f.inbound,4)+" g while braking. The graph includes gravity from all 25 bodies.")
                } else {
                    Text("Ballistic coast").font(.headline)
                    Text("No thrust during cruise. Gravity from all 25 bodies changes the speed and direction. Select Insertion to see the two arrival burns.")
                }
                Text("Along velocity shows the part of acceleration that changes speed. A negative value means slowing down. Net magnitude includes turning and stays nonnegative.").foregroundStyle(.secondary)
            }.padding(18).monospacedDigit()
        }
    }
}
struct ProfilePlot:View {
    let current:Flight,index:Int,kind:Int,seek:(Int)->Void
    func val(_ f:Frame)->Double {kind==3 ? f.relativeSpeed : kind==0 ? f.v : kind==1 ? f.alongG : f.netG}
    var body:some View {
        GeometryReader{box in
            Canvas{ c,s in
                let left=65.0,w=s.width-left-15,h=s.height-34
                var low=0.0,high=0.0
                for r in current.frames { low=min(low,val(r)); high=max(high,val(r)) }
                if let insertion=current.insertion {high=max(high,insertion.periSpeed)}
                let range=max(1e-9,high-low)
                func x(_ i:Int)->Double{left+current.fraction(i)*w}
                func y(_ v:Double)->Double{10+(high-v)/range*h}
                func rule(_ a:CGPoint,_ b:CGPoint,_ alpha:Double,_ dash:[CGFloat]=[]){
                    var p=Path();p.move(to:a);p.addLine(to:b)
                    c.stroke(p,with:.color(Color.secondary.opacity(alpha)),style:StrokeStyle(lineWidth:1,dash:dash))
                }
                for j in 0...4{
                    let v=low+Double(j)*range/4
                    let places=(kind==0 || kind==3) ? (high>100 ? 0:1):range<0.01 ? 6:3
                    let label=number(abs(v)<1e-10 ? 0:v,places)
                    rule(CGPoint(x:left,y:y(v)),CGPoint(x:x(current.endIndex),y:y(v)),0.22)
                    c.draw(Text(label).font(.caption2).foregroundColor(.secondary),at:CGPoint(x:left-6,y:y(v)),anchor:.trailing)
                }
                rule(CGPoint(x:left,y:y(0)),CGPoint(x:x(current.endIndex),y:y(0)),0.73)
                if current.accel>0 || current.leg != .cruise {
                    rule(CGPoint(x:x(current.eventIndex),y:10),CGPoint(x:x(current.eventIndex),y:h+10),0.7,[3,3])
                }
                let f=current
                var path=Path()
                for i in f.frames.indices{
                    let pt=CGPoint(x:x(i),y:y(val(f.frames[i])))
                    if i==0 {
                        path.move(to:CGPoint(x:x(0),y:y(f.insertion?.entrySpeed ?? val(f.frames[0]))))
                        path.addLine(to:pt)
                    } else {
                        if let burn=f.insertion, i==burn.burnIndex {
                            path.addLine(to:CGPoint(x:x(i),y:y(burn.periSpeed)))
                        } else if let burn=f.departure, i==burn.burnIndex && f.accel==0 {
                            path.addLine(to:CGPoint(x:x(i),y:y(burn.circular)))
                        } else if f.leg == .cruise && i==f.midpoint && f.accel>0 && kind != 0 {
                            path.addLine(to:CGPoint(x:x(i),y:y(val(f.frames[i-1]))))
                        }
                        path.addLine(to:pt)
                    }
                }
                c.stroke(path,with:.color(f.color),style:StrokeStyle(lineWidth:2.8,lineJoin:.round))
                rule(CGPoint(x:x(index),y:5),CGPoint(x:x(index),y:h+13),0.85)
                let pt=CGPoint(x:x(index),y:y(val(current.frames[index])))
                c.fill(Path(ellipseIn:CGRect(x:pt.x-4,y:pt.y-4,width:8,height:8)),with:.color(current.color))
                for j in 0...4 {
                    c.draw(Text(String(j*25)+"%").font(.caption2).foregroundColor(.secondary),at:CGPoint(x:left+w*Double(j)/4,y:h+26))
                }
            }.contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).onChanged{event in
                seek(current.nearestFrame(to:(event.location.x-65)/(box.size.width-80)))
            }).accessibilityLabel((kind==0 || kind==3) ? "Speed in kilometers per second":"Acceleration in g")
        }
    }
}
