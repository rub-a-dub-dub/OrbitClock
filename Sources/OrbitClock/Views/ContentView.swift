import Combine
import SwiftUI
func number(_ n:Double,_ precision:Int=1)->String { String(format:"%.*f",precision,n) }
func signed(_ n:Double,_ precision:Int=1)->String {
    (abs(n) < 0.5*pow(10.0,Double(-precision)) ? "" : n<0 ? "−" : "+") + number(abs(n),precision)
}
func dateText(_ day:Double)->String {
    let f=DateFormatter()
    f.dateFormat="d MMM yyyy · HH:mm"
    f.timeZone=TimeZone(secondsFromGMT:0)
    let d=Date(timeIntervalSince1970:1794657600+round(day*1440)*60)
    return f.string(from:d)
}
struct ContentView:View {
    let data:DataSet
    @State private var dest=4
    @State private var fusion=true
    @State private var thrust=0.3
    @State private var progress=0.0
    @State private var adaptive=true
    @State private var leg:Leg = .departure
    @State private var follow=true
    @State private var scene=4
    @State private var wells=true
    @State private var residual=false
    @State private var solarGain=1.0
    @State private var earthGain=10.0
    @State private var jupiterGain=500.0
    @State private var marsGain=1000.0
    @State private var plutoGain=1.0
    var gain:Binding<Double> { scene==7 ? $plutoGain:scene==6 ? $marsGain:scene==4 ? $earthGain:scene==5 ? $jupiterGain:$solarGain }
    var primary:String { data.planets[GravityField.primary(scene)].name }
    @State private var playing=false
    @State private var showInfo=false
    @State private var showInspector=true
    @State private var tilt=78.0
    @State private var yaw=62.0
    @State private var zoom=1.0
    @State private var panel=1
    @State private var hazards=true
    @State private var focus:Int?
    @State private var selected=4
    let timer=Timer.publish(every:1.0/Flight.playbackHz,on:.main,in:.common).autoconnect()
    func route(_ phase:Leg) -> Flight { data.flight(phase,dest:dest,accel:fusion ? thrust:0) }
    var flight:Flight { route(leg) }
    func turn(_ i:Int)->String {
        let f=flight
        let a=f.frames[0].positions[i],b=f.frames[f.nearestFrame(to:progress)].positions[i]
        let deg=(atan2(b.y,b.x)-atan2(a.y,a.x))*180/Double.pi
        return number((deg+360).truncatingRemainder(dividingBy:360),2)+"°"
    }
    func setLeg(_ phase:Leg,play:Bool=false){
        leg=phase
        playing=play
        progress=0
        focus=nil
        scene=phase == .cruise ? 1:route(phase).localScene
        zoom=1
        follow=phase != .cruise
        tilt=phase == .departure ? 78 : phase == .cruise ? 31:38
    }
    func changeFlight(_ item:Flight){
        if leg != .cruise {setLeg(.cruise)}
        dest=item.dest
        fusion=item.accel>0
        if fusion {thrust=item.accel}
        selected=item.dest
    }
    // A click in Clocks should reveal the solar orbit even if that body is
    // already the destination. Changing destination alone keeps the leg camera.
    var clockSelection:Binding<Int> {
        Binding(get:{selected},set:{ body in
            selected=body
            if body==BodyID.pluto {scene=0;zoom=1;focus=nil;tilt=31}
        })
    }
    func moveTo(_ i:Int){progress=flight.fraction(i);playing=false}
    func percent(_ fraction:Double)->String {
        if fraction==0 || fraction==1 {return fraction==0 ? "0%":"100%"}
        if fraction<0.0001 {return "<0.01%"}
        if fraction>0.9999 {return ">99.99%"}
        return number(fraction*100,fraction<0.01 || fraction>0.99 ? 2:1)+"%"
    }
    func paceText(_ days:Double)->String {
        if days >= 1 {return number(days,1)+" d/s"}
        if days*24 >= 1 {return number(days*24,1)+" h/s"}
        return number(days*1440,1)+" min/s"
    }
    @ViewBuilder private func distanceReadout(_ frame:Frame, _ f:Flight) -> some View {
        if scene==7 {
            let separation=frame.positions[BodyID.charon]-frame.positions[BodyID.pluto]
            Text("Pluto to Charon  ·  "+rangeText(separation.length)).foregroundStyle(.mint).monospacedDigit()
        } else if scene>=4 {
            let host=GravityField.primary(scene)
            Text(data.planets[host].name+" to ship  ·  "+rangeText((frame.ship-frame.positions[host]).length)).foregroundStyle(.mint).monospacedDigit()
        } else if scene==0 && selected==BodyID.pluto {
            let pluto=frame.positions[BodyID.pluto]
            Text("Pluto  ·  "+number(pluto.length,2)+" AU from Sun  ·  "+number(abs(pluto.z),2)+" AU "+(pluto.z<0 ? "below":"above")+" ecliptic")
                .foregroundStyle(.mint).monospacedDigit().font(.callout)
        } else if leg == .cruise && fusion && scene==1 {
            HStack(spacing:10){
                Text("Since cruise start").foregroundStyle(.secondary)
                Text("Earth "+turn(3)).foregroundStyle(.mint)
                Text(f.target+" "+turn(dest)).foregroundStyle(.cyan)
            }.font(.callout).monospacedDigit()
        }
    }
    private var scenePicker:some View {
        Picker("Scene",selection:$scene){
            Text("Solar system").tag(0);Text("Transfer").tag(1);Text("Inner planets").tag(2);Text("Belt").tag(3)
            Text("Earth–Moon").tag(4);Text("Mars moons").tag(6);Text("Jupiter moons").tag(5)
            Text("Pluto–Charon").tag(7)
        }.labelsHidden()
    }

    var body:some View {
        let f=flight
        let index=f.nearestFrame(to:progress)
        let frame=f.frames[index]
        let expanded=leg != .cruise || adaptive
        let start=route(.departure).startDay
        let end=route(.insertion).duration
        VStack(spacing:0){
            HStack(spacing:10){
                Picker("Earth to",selection:$dest){Text("Mars").tag(4);Text("Jupiter").tag(5)}
                    .pickerStyle(.segmented).frame(width:209)
                Picker("Drive",selection:$fusion){Text("Coast").tag(false);Text("Fusion").tag(true)}
                    .pickerStyle(.segmented).frame(width:194)
                Picker("Fusion limit",selection:$thrust){
                    ForEach([0.1,0.3,1.0],id:\.self){ a in Text(number(a)+" g").tag(a) }
                }.frame(width:155).disabled(!fusion).help("Peak engine acceleration before gravity")
                Picker("Leg",selection:Binding(get:{leg},set:{setLeg($0)})){
                    ForEach(Leg.allCases,id: \.self) { phase in Text(phase.rawValue).tag(phase) }
                }.labelsHidden().pickerStyle(.segmented).frame(width:268)
                Spacer()
                Button {showInfo=true} label:{Label("Model",systemImage:"info.circle")}
                Button {showInspector.toggle()} label:{Image(systemName:"sidebar.right")}.help("Show or hide clock comparisons")
            }.padding(.horizontal,18).padding(.vertical,12)
            Divider()
            HStack(spacing:0){
                VStack(spacing:0){
                    ZStack{
                        OrbitView(data:data,flight:f,index:index,scene:scene,wellsOn:wells,hazards:hazards,focus:focus,gain:gain.wrappedValue,residual:residual,follow:follow,selected:$selected,tilt:$tilt,yaw:$yaw,zoom:$zoom)
                        VStack(alignment:.leading,spacing:7){
                            HStack{
                                ViewThatFits(in:.horizontal) {
                                    scenePicker.pickerStyle(.segmented).controlSize(.small).fixedSize()
                                    scenePicker.pickerStyle(.menu).frame(width:180)
                                }
                                Spacer()
                                Button { zoom=1;tilt=31;yaw=scene==7 ? 155:62 }label:{Image(systemName:"arrow.counterclockwise")}.help("Reset camera")
                            }
                            HStack(spacing:8){
                                Circle().fill(.orange).frame(width:7)
                                Text("Earth → "+f.target).fontWeight(.medium)
                                Text(f.phase(index)).foregroundStyle(.secondary)
                                Spacer()
                                Text(leg == .cruise ? number(frame.v,1)+" km/s" : number(frame.relativeSpeed,2)+" km/s vs "+(leg == .departure ? "Earth":f.target)).monospacedDigit()
                            }
                            if wells {
                                HStack(spacing:10) {
                                    Picker("Potential",selection:$residual) {
                                        Text("Full").tag(false)
                                        Text("Residual").tag(true)
                                    }.labelsHidden().pickerStyle(.segmented).frame(width:154)
                                    if residual {
                                        Text(primary+" removed  ·  rescaled").foregroundStyle(.mint)
                                    } else {
                                        BoostSlider(title:scene>=4 ? "Moon boost":"Secondary boost",gain:gain)
                                    }
                                }.controlSize(.small).font(.callout)
                            }
                            distanceReadout(frame,f)
                            Spacer()
                            Text(wells ? (residual || gain.wrappedValue==1 ? "Adaptive mesh  ·  Log depth  ·  Enlarged markers":"Boost affects display only  ·  Log depth  ·  Enlarged markers") : "True 3D orbits  ·  Dashed below the ecliptic  ·  Enlarged markers").foregroundStyle(.secondary).font(.caption)
                            HStack(spacing:10){
                                Button("Side"){tilt=0}
                                Slider(value:$tilt,in:0...90).frame(maxWidth:150).accessibilityLabel("Camera elevation")
                                Button("Top"){tilt=90}
                                Text(number(tilt,0)+"°").monospacedDigit().frame(width:35)
                                Spacer()
                                if scene<4 {Toggle("Hazards",isOn:$hazards).toggleStyle(.switch)}
                                Toggle("Gravity wells",isOn:$wells).toggleStyle(.switch)
                                Button{zoom=max(0.55,zoom/1.35)}label:{Image(systemName:"minus.magnifyingglass")}
                                Button{zoom=min(48,zoom*1.35)}label:{Image(systemName:"plus.magnifyingglass")}
                            }.controlSize(.small)
                        }.padding(17)
                    }.environment(\.colorScheme,.dark).clipped()
                    VStack(spacing:9){
                        HStack{
                            Button{playing=false;progress=0}label:{Image(systemName:"backward.end.fill")}
                            Button{
                                if index==f.endIndex, let next=leg.next {setLeg(next,play:true)}
                                else {if index==f.endIndex {progress=0};playing.toggle()}
                            }label:{Image(systemName:playing ? "pause.fill":"play.fill").frame(width:20)}.keyboardShortcut(.space,modifiers:[])
                            Button{playing=false;progress=1}label:{Image(systemName:"forward.end.fill")}
                            Slider(value:Binding(get:{expanded ? Double(index)/Double(f.endIndex):f.fraction(index)},set:{ x in
                                moveTo(expanded ? Int((x*Double(f.endIndex)).rounded()):f.nearestFrame(to:x))
                            }),in:0...1,onEditingChanged:{_ in playing=false})
                                .accessibilityLabel("Flight progress")
                                .accessibilityValue(number(f.fraction(index)*100,3)+"% of leg time")
                            Text(percent(f.fraction(index))).frame(width:62,alignment:.trailing).monospacedDigit()
                        }
                        HStack {
                            if leg != .cruise {
                                Toggle(leg == .departure ? "Follow departure":"Follow approach",isOn:$follow).toggleStyle(.switch).controlSize(.small)
                                    .onChange(of:follow){_,on in
                                        if on {scene=f.localScene}
                                        zoom=1
                                    }
                            } else {
                                Toggle("Slow near planets",isOn:$adaptive).toggleStyle(.switch).controlSize(.small)
                                    .help("Expand departure and arrival on the playback bar. Charts and percentages use elapsed leg time.")
                            }
                            Text(paceText(f.daysPerSecond(at:index,adaptive:expanded)))
                                .foregroundStyle(.secondary).monospacedDigit()
                                .help("Simulated time per second of playback")
                            Spacer()
                            Text("Mission day "+number(frame.t-start,3)+" of "+number(end-start,3)).monospacedDigit()
                        }
                        HStack {
                            Text(dateText(frame.t)+" UTC")
                            Spacer()
                            if let burn=f.departure?.burnIndex {
                                Button(f.ignitionTitle){moveTo(burn)}.buttonStyle(.link)
                                Button("Jump to cruise"){setLeg(.cruise)}.buttonStyle(.link)
                            } else if let burn=f.insertion?.burnIndex {
                                Button("Jump to circularization"){moveTo(burn)}.buttonStyle(.link)
                            } else {
                                Button("Jump to insertion"){setLeg(.insertion)}.buttonStyle(.link)
                            }
                        }.font(.caption).foregroundStyle(.secondary).monospacedDigit()
                    }.padding(16)
                }
                if showInspector {
                    Divider()
                    VStack(spacing:0){
                        Picker("Inspector",selection:$panel){
                            Text("Clocks").tag(0)
                            Text("Flight profile").tag(1)
                            Text("Navigation").tag(2)
                            Text("Gravity").tag(3)
                        }.pickerStyle(.segmented).labelsHidden().padding(.horizontal,16).padding(.vertical,12)
                        Divider()
                        switch panel {
                        case 0: Inspector(data:data,flight:f,thrust:thrust,index:index,selected:clockSelection,seek:moveTo,switchTo:changeFlight)
                        case 1:
                            if let burn=f.departure {
                                DeparturePanel(flight:f,burn:burn,index:index,earth:data.planets[3],seek:moveTo)
                            } else if let burn=f.insertion {
                                InsertionPanel(flight:f,burn:burn,index:index,bodyRadius:data.planets[dest].radius,seek:moveTo)
                            } else {FlightProfile(data:data,flight:f,index:index,seek:moveTo,switchTo:changeFlight)}
                        case 3: GravityPanel(data:data,frame:frame)
                        default: NavigationPanel(data:data,flight:f,index:index,focus:$focus,overlay:$hazards,seek:moveTo)
                        }
                    }.frame(width:428)
                }
            }
        }
        .onChange(of:panel){_,v in if v==2{hazards=true}}
        .onChange(of:focus){_,id in
            guard let id else{return}
            zoom=1
            if id>=16 {scene=id==16 ? 4:id>=21 ? 6:5;follow=false}
            else if scene>=4 || scene==2 || (scene==1 && dest==4) {scene=3}
        }
        .onChange(of:dest){_,v in selected=v;zoom=1;if leg != .cruise {setLeg(leg)}}
        .onChange(of:scene){previous,v in
            if v==7 {yaw=155;tilt=38}
            else if previous==7 {yaw=62}
            if let id=focus, data.planets[id].parent != GravityField.primary(v) {focus=nil}
            if leg != .cruise && v != f.localScene {follow=false}
            zoom=1;if v==1 && selected>dest {selected=dest};if v==2 && selected>4 {selected=3}}
        .onChange(of:selected){_,v in if (scene==1 && v>dest) || (scene==2 && v>4){scene=0}}
        .onReceive(timer){_ in
            guard playing else {return}
            progress=f.advance(progress,adaptive:expanded)
            if progress>=1 {
                if let next=leg.next {setLeg(next,play:true)}
                else {playing=false}
            }
        }
        .sheet(isPresented:$showInfo){ModelInfo()}
    }
}
struct ModelInfo:View {
    @Environment(\.dismiss) var dismiss
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            Text("How the clocks are compared").font(.title2.bold())
            Text("Clocks start together in Earth parking orbit. Each route starts early enough to begin cruise at 12:00 UTC on 14 November 2026. A positive value means the spacecraft has aged more than a clock at Earth’s mean radius. The planets table instead shows instantaneous differences per Earth day.")
            Text("Gravity and motion").font(.headline)
            Text("The calculation integrates the difference in gravitational potential divided by c², plus the difference in relativistic clock rates from speeds in a common Solar System barycentric frame. All 25 bodies contribute to both clocks and pull on the spacecraft. The Gravity tab shows each contribution. The model omits spin, higher-order gravity and signal delays.")
            Text("Departure, cruise and insertion").font(.headline)
            Text("The Sun, eight planets, Pluto, seven minor bodies and eight moons move under mutual gravity. Coast uses an instantaneous escape burn. Fusion thrusts along Earth-relative velocity during departure. During cruise, Fusion uses two constant thrust vectors with a midpoint flip to match the target’s velocity. The selected g limits engine acceleration. Propellant, heat rejection and power limits are omitted.")
            Text("The ship starts about 400 km up and travels a quarter orbit before ignition. Cruise begins 100,000 km from Earth’s center at the actual outbound speed. At 50,000 km from Mars or 2 million km from Jupiter a steering impulse targets a close pass. A second impulse circularizes at closest approach. Both are idealized, independent of the cruise drive. Surface launch and landing are omitted. Fast moons may skip revolutions during long coasts.")
            Text("Drag to orbit the camera, pinch to zoom and click a planet to highlight its orbit. Body sizes are enlarged. All views preserve orbital scale and inclination. Gravity wells use log depth on a plane parallel to the ecliptic. Local views remove the uniform pull of distant bodies and keep their tides. Interiors use uniform density. Pluto’s solar ellipse follows the Pluto–Charon barycenter. The local view centers on Pluto. Initial conditions and some masses are approximate.")
            Text("Full boosts secondary wells before converting to log depth. Choose 1× for physical strengths. Residual removes the central body and rescales the remaining field at 1×. Both controls affect only the drawing.")
            HStack {
                Link("JPL orbital elements",destination:URL(string:"https://ssd.jpl.nasa.gov/planets/approx_pos.html")!)
                Link("JPL masses",destination:URL(string:"https://ssd.jpl.nasa.gov/astro_par.html")!)
                Spacer()
                Button("Done"){dismiss()}.keyboardShortcut(.defaultAction)
            }
        }.padding(26).frame(width:580).fixedSize(horizontal:false,vertical:true)
    }
}
