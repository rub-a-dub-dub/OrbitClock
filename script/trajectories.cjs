// JPL approximate positions, 1800–2050. Distances in km or AU, times in seconds or days.
// https://ssd.jpl.nasa.gov/planets/approx_pos.html
// https://ssd.jpl.nasa.gov/sats/phys_par/  https://ssd.jpl.nasa.gov/planets/phys_par.html
const fs=require("fs"), assert=require("assert");
const start=Date.UTC(2026,10,14,12);
const ep=day=>(start+day*86400000-Date.UTC(2000,0,1,12))/86400000/36525;
const {cos,sin,log1p,exp,PI,sqrt,hypot,min,max,abs}=Math, rad=PI/180, TAU=PI*2, AU=149597870.7, factor=86400000/299792.458**2;
// JPL approximate elements and rates, mean radii, GM in km^3/s^2.
const data=[
 ['Sun',695700,132712440041.279,23],
 ['Mercury',2439.4,22031.87,4.4,[.38709927,.20563593,7.00497902,252.2503235,77.45779628,48.33076593],[.00000037,.00001906,-.00594749,149472.67411175,.16047689,-.12534081]],
 ['Venus',6051.8,324858.59,6.5,[.72333566,.00677672,3.39467605,181.9790995,131.60246718,76.67984255],[.0000039,-.00004107,-.0007889,58517.81538729,.00268329,-.27769418]],
 ['Earth',6371.0084,398600.436,7.5,[1.00000261,.01671123,-.00001531,100.46457166,102.93768193,0],[.00000562,-.00004392,-.01294668,35999.37244981,.32327364,0]],
 ['Mars',3389.5,42828.38,5.6,[1.52371034,.0933941,1.84969142,-4.55343205,-23.94362959,49.55953891],[.00001847,.00007882,-.00813131,19140.30268499,.44441088,-.29257343]],
 ['Jupiter',69911,126686532,15,[5.202887,.04838624,1.30439695,34.39644051,14.72847983,100.47390909],[-.00011607,-.00013253,-.00183714,3034.74612775,.21252668,.20469106]],
 ['Saturn',58232,37931207,12,[9.53667594,.05386179,2.48599187,49.95424423,92.59887831,113.66242448],[-.0012506,-.00050991,.00193609,1222.49362201,-.41897216,-.28867794]],
 ['Uranus',25362,5793951,9,[19.18916464,.04725744,.77263783,313.23810451,170.9542763,74.01692503],[-.00196176,-.00004397,-.00242939,428.48202785,.40805281,.04240589]],
 ['Neptune',24622,6835099,8.8,[30.06992276,.00859048,1.77004347,-55.12002969,44.96476227,131.78422574],[.00026291,.00005105,.00035372,218.45945325,-.32241464,-.00508664]]
];
const mu=132712440041.279;
function loc(b){return [b.x*AU,b.y*AU,b.z*AU]}
function norm(x){return hypot(...x)}
function combine(x,y,a,b){return x.map((v,j)=>v*a+y[j]*b)}
function stump(z){
 if(abs(z)<1e-6)return [.5-z/24,1/6-z/120];
 let h=sqrt(abs(z));
 return z>0?[(1-cos(h))/z,(h-sin(h))/h**3]:[(1-Math.cosh(h))/z,(Math.sinh(h)-h)/h**3]
}
function lambert(p,q,days){
 let r=norm(p),s=norm(q),dot=p.reduce((v,k,i)=>v+k*q[i],0);
 let A=Math.sign(p[0]*q[1]-p[1]*q[0])*sqrt(r*s+dot);
 let lo=-4,hi=39,y;
 for(let i=0;i<80;i++){
  let z=(lo+hi)/2,[C,S]=stump(z);
  y=r+s+A*(z*S-1)/sqrt(C);
  let t=((y/C)**1.5*S+A*sqrt(y))/sqrt(mu);
  if(t>days*86400)hi=z;else lo=z;
 }
 let g=A*sqrt(y/mu);
 return [combine(p,q,(y/r-1)/g,1/g),combine(p,q,-1/g,(1-y/s)/g)]
}
const add=(a,b)=>combine(a,b,1,1),sub=(a,b)=>combine(a,b,1,-1),mul=(a,k)=>a.map(v=>v*k),unit=a=>mul(a,1/norm(a));
const dot=(a,b)=>a.reduce((n,x,j)=>n+x*b[j],0);

// Minor bodies at JD 2461200.5. Radii and some masses are estimates (see README).
const minor=[
 ["Eros",8.42,0.0004463,1.4582437,0.222878,10.82855,304.26797,178.91814,62.51145],
 ["Ryugu",0.448,3e-08,1.1909189,0.191073,5.86644,251.28971,211.609,62.34067],
 ["Phaethon",2.9,7e-06,1.271464621,0.889672283,22.310527,265.098806,322.300168,301.485824],
 ["Vesta",262.7,17.288,2.361365965,0.090203744,7.143926,103.701293,151.468648,81.190156],
 ["Ceres",469.7,62.63,2.765552595,0.079692295,10.588028,80.248627,73.294215,274.419346],
 ["Pallas",256,13.6,2.769559011,0.230700100,34.932793,172.886619,310.969916,254.249652],
 ["Hygiea",217,5.8,3.150974034,0.106709274,3.82953,283.119893,312.424239,252.034424],
];
const sec=86400, g0=.00980665, count=480, epoch=ep(0)*36525;
const cross=([x,y,z],[a,b,c])=>[y*c-z*b,z*a-x*c,x*b-y*a];
const zero=[0,0,0];
const planets=data.map(([name,radius,mu])=>({name,radius,mu,parent:0}));
const states=[{r:zero,v:zero}];
// Convert osculating elements (km, degrees) into a relative position and velocity.
function orbit(gm,a,e,inc,node,peri,mean){
 const i=inc*rad,n=node*rad,w=peri*rad,M=mean*rad;
 let E=M;
 for(let k=0;k<15;k++)E-=(E-e*sin(E)-M)/(1-e*cos(E));
 function rotate(x,y){
  const u=x*cos(w)-y*sin(w),v=x*sin(w)+y*cos(w);
  return [u*cos(n)-v*cos(i)*sin(n),u*sin(n)+v*cos(i)*cos(n),v*sin(i)]
 }
 const b=sqrt(1-e*e),s=sqrt(gm/a)/(1-e*cos(E));
 return {r:rotate(a*(cos(E)-e),a*b*sin(E)),v:rotate(-s*sin(E),s*b*cos(E))}
}
for(const [, ,gm,,base,rate] of data.slice(1)){
 const [a,e,i,L,p,n]=base.map((x,k)=>x+ep(0)*rate[k]);
 states.push(orbit(mu+gm,a*AU,e,i,n,p-n,L-p))
}
for(const [name,radius,gm,a,e,i,n,w,m] of minor){
 planets.push({name,radius,mu:gm,parent:0});
 states.push(orbit(mu+gm,a*AU,e,i,n,w,m+158.5*.01720209895/a**1.5/rad))
}
function satellite(name,radius,gm,parent,a,e,i,n,w,m){
 planets.push({name,radius,mu:gm,parent});
 states.push(orbit(planets[parent].mu+gm,a,e,i,n,w,m))
}
const node=125.04452-.0529538*epoch,peri=83.353+.1114035*epoch;
satellite("Moon",1737.4,4902.8,3,384400,.0549,5.145,node,peri-node,218.316+13.176396*epoch-peri);
// Meeus ch. 44 mean angles relative to Jupiter's equator, JPL satellite sizes and GMs.
const t0=2451545+epoch-2443000.5,psi=316.5182-.00000208*t0;
for(const [name,radius,gm,a,e,i,L,rate,p,dp,n,dn] of [
 ["Io",1821.49,5959.91547,421800,.004,.04,106.07719,203.488955790,97.0881,.16138586,312.3346,-.13279386],
 ["Europa",1560.8,3202.7121,671100,.009,.47,175.73161,101.374724735,154.8663,.04726307,100.4411,-.03263064],
 ["Ganymede",2631.2,9887.83275,1070400,.001,.2,120.55883,50.317609207,188.184,.00712734,119.1942,-.00717703],
 ["Callisto",2410.3,7179.2834,1882700,.007,.3,84.44459,21.571071177,335.2868,.00184,322.6186,-.00175934]
]){
 const N=n+dn*t0,P=p+dp*t0;
 satellite(name,radius,gm,5,a,e,i,N-psi,P-N,L+rate*t0-P);
 const state=states.at(-1);
 // Rotate the Jovian equator into the ecliptic with the B1950 to J2000 offset.
 const angle=(psi+.6984)*rad,tilt=3.12*rad;
 for(const key of ["r","v"]){
  const [x,y,z]=state[key],u=y*cos(tilt)-z*sin(tilt);
  state[key]=[x*cos(angle)-u*sin(angle),x*sin(angle)+u*cos(angle),y*sin(tilt)+z*cos(tilt)]
 }
}
// Mars satellites. JPL J2000 mean elements relative to the local Laplace
// planes, MAR097 GMs. Mean longitude rates from NASA NTRS 20000057402.
// Match the sidereal periods in our spherical Mars model.
const firstMartian=planets.length;
for(const [name,radius,gm,e,i,n,w,m,ra,dec,nodeYears,apsisYears,rate] of [
 ["Phobos",11.08,.0007087,.015,1.1,169.2,216.3,189.7,317.7,52.9,2.3,1.1,1128.844585],
 ["Deimos",6.2,.0000962,0,1.8,54.3,0,205,316.6,53.5,56.2,0,285.161897]
]){
 const a=Math.cbrt((planets[4].mu+gm)/(rate*rad/sec)**2);
 const node=n-360*epoch/(365.25*nodeYears),arg=w+(apsisYears?360*epoch/(365.25*apsisYears):0);
 const longitude=n+w+m+epoch*rate;
 satellite(name,radius,gm,4,a,e,i,node,arg,(longitude-node-arg)%360);
 toEcliptic(states.at(-1),ra,dec)
}
function toEcliptic(state,ra,dec){
 const alpha=ra*rad,delta=dec*rad,eps=23.4392911*rad;
 const ex=[-sin(alpha),cos(alpha),0],ey=[-cos(alpha)*sin(delta),-sin(alpha)*sin(delta),cos(delta)];
 const ez=cross(ex,ey);
 for(const key of ["r","v"]){
  const [x,y,z]=state[key];
  const [X,Y,Z]=add(combine(ex,ey,x,y),mul(ez,z));
  state[key]=[X,Y*cos(eps)+Z*sin(eps),Z*cos(eps)-Y*sin(eps)]
 }
}
// Standish & Williams, Keplerian elements for 1800–2050. Use the
// Pluto–Charon barycenter for the solar orbit, then split the two masses.
const pluto=planets.length,charon=pluto+1;
{
 const base=[39.48211675,.24882730,17.14001206,238.92903833,224.06891629,110.30393684];
 const rate=[-.00031596,.00005170,.00004818,145.20780515,-.04062942,-.01183482];
 const [a,e,i,L,p,n]=base.map((x,k)=>x+ep(0)*rate[k]);
 const gm=869.3,moonGM=106.1;
 planets.push({name:"Pluto",radius:1188.3,mu:gm,parent:0});
 states.push(orbit(mu+gm+moonGM,a*AU,e,i,n,p-n,L-p));
 // JPL PLU060 mean J2000 longitude and period, in Pluto's equator.
 const period=6.387222;
 const separation=Math.cbrt((gm+moonGM)*(period*sec/TAU)**2);
 satellite("Charon",606,moonGM,pluto,separation,0,0,0,0,(304.1+360*epoch/period)%360);
 toEcliptic(states[charon],132.99,-6.16)
}
const N=planets.length,B=N*3,ids=planets.map((_,i)=>i);
const mass=ids=>ids.reduce((s,i)=>s+planets[i].mu,0);
// Resolve parent system barycenters before transforming all states to the system barycenter.
for(const key of ["r","v"]){
 const weighted=group=>group.reduce((s,i)=>add(s,mul(states[i][key],planets[i].mu)),zero);
 for(const i of [3,4,5,pluto]){
  const group=ids.filter(j=>planets[j].parent===i);
  const center=sub(states[i][key],mul(weighted(group),1/(planets[i].mu+mass(group))));
  states[i][key]=center;
  for(const j of group)states[j][key]=add(center,states[j][key])
 }
 const offset=mul(weighted(ids),1/mass(ids));
 for(const s of states)s[key]=sub(s[key],offset)
}
// Fourth-order Runge-Kutta, with scratch buffers reused across steps.
function integrator(size,derivative){
 const [tmp,a,b,c,d]=Array.from({length:5},()=>new Float64Array(size));
 function stage(y,k,h){for(let j=0;j<size;j++)tmp[j]=y[j]+h*k[j]}
 return (y,t,h,thrust)=>{
  derivative(y,t,a,thrust);
  stage(y,a,h/2);derivative(tmp,t+h/2,b,thrust);
  stage(y,b,h/2);derivative(tmp,t+h/2,c,thrust);
  stage(y,c,h);derivative(tmp,t+h,d,thrust);
  for(let j=0;j<size;j++)y[j]+=h/6*(a[j]+2*b[j]+2*c[j]+d[j])
 }
}
// Propagate the fast Martian moons in Mars-relative coordinates to retain
// precision. Pair forces and the cached ephemeris still use barycentric positions.
const marsOffset=4*3;
function convertSatellites(y,direction){
 for(let k=3*firstMartian;k<3*pluto;k++){
  const j=marsOffset+k%3;
  y[k]+=direction*y[j];y[B+k]+=direction*y[B+j]
 }
 // Integrate the binary separation directly to avoid cancellation at ~35 AU.
 for(let k=3*charon;k<3*charon+3;k++){
  const j=3*pluto+k%3;
  y[k]+=direction*y[j];y[B+k]+=direction*y[B+j]
 }
 return y
}
const absolute=new Float64Array(2*B);
function gravity(relative,t,d){
 absolute.set(relative);
 const y=convertSatellites(absolute,1);
 d.fill(0,B);
 for(let k=0;k<B;k++)d[k]=y[B+k];
 for(let i=0;i<N;i++)for(let j=0;j<i;j++){
  const a=3*i,b=3*j,x=y[a]-y[b],u=y[a+1]-y[b+1],z=y[a+2]-y[b+2],r2=x*x+u*u+z*z;
  const f=1/(r2*sqrt(r2)),p=planets[i].mu*f,q=planets[j].mu*f;
  d[B+a]-=q*x;d[B+a+1]-=q*u;d[B+a+2]-=q*z;
  d[B+b]+=p*x;d[B+b+1]+=p*u;d[B+b+2]+=p*z
 }
 convertSatellites(d,-1)
}
const refinement=process.argv.includes("--refine")?2:1;
const H=900/refinement,substeps=36;
const y0=new Float64Array(states.flatMap(s=>s.r).concat(states.flatMap(s=>s.v)));
const advance=integrator(2*B,gravity),history=[y0],relativeState=convertSatellites(y0.slice(),-1);
// Extend the same ephemeris backwards for parking and departure.
const past=[y0],backward=relativeState.slice();
function atEpoch(j){
 if(j>=0)return history[j];
 while(past.length<=-j){
  for(let k=0;k<substeps;k++)advance(backward,0,-H/substeps);
  past.push(convertSatellites(backward.slice(),1))
 }
 return past[-j]
}
// Lazy common ephemeris. Cubic Hermite interpolation gives consistent velocities.
function system(t,out=new Float64Array(2*B)){
 const j=Math.floor(t/H),u=t/H-j;
 while(history.length<=j+1){
  // A 900 s RK4 step would decay the 7.65-hour orbit of Phobos.
  for(let k=0;k<substeps;k++)advance(relativeState,0,H/substeps);
  history.push(convertSatellites(relativeState.slice(),1))
 }
 const a=atEpoch(j),b=atEpoch(j+1),s=u*u*(3-2*u),v=6*u*(1-u)/H;
 for(let k=0;k<B;k++){
  const diff=b[k]-a[k];
  out[k]=a[k]+s*diff+H*u*(1-u)*((1-u)*a[k+B]-u*b[k+B]);
  out[B+k]=v*diff+(1-u)*(1-3*u)*a[k+B]+u*(3*u-2)*b[k+B]
 }
 return out
}
const xyz=(y,k=0)=>[y[k],y[k+1],y[k+2]],pos=(y,i)=>xyz(y,i*3),vel=(y,i)=>xyz(y,B+i*3);
function potential(y,i,j){
 const a=i*3,b=j*3;
 return planets[j].mu/(i===j?planets[j].radius:hypot(y[a]-y[b],y[a+1]-y[b+1],y[a+2]-y[b+2]))
}
function deficit(sq){return factor*sq/(1+sqrt(1-sq/299792.458**2))}
const temp=new Float64Array(2*B);
// Ship is a test particle. Components 6..6+N-1 integrate each source's differential
// potential against a clock at Earth's mean radius. The last integrates motion.
function shipRates(y,t,d,engine){
 const s=system(t,temp);
 // A scalar engine command steers prograde at every RK stage.
 if(typeof engine==="number")engine=engine===0?zero:mul(unit(sub(xyz(y,3),vel(s,3))),engine);
 for(let a=0;a<3;a++){d[a]=y[3+a];d[3+a]=engine[a]}
 for(let i=0;i<N;i++){
  const k=i*3,x=s[k]-y[0],u=s[k+1]-y[1],z=s[k+2]-y[2],r2=x*x+u*u+z*z;
  const phi=planets[i].mu/sqrt(r2),f=phi/r2;
  d[3]+=f*x;d[4]+=f*u;d[5]+=f*z;
  if(d.length>6){
   assert(r2>planets[i].radius**2);
   d[6+i]=factor/sec*(potential(s,3,i)-phi)
  }
 }
 if(d.length>6)d[6+N]=(deficit(s[B+9]**2+s[B+10]**2+s[B+11]**2)-deficit(y[3]**2+y[4]**2+y[5]**2))/sec
}
const step=integrator(6,shipRates),clockStep=integrator(7+N,shipRates);
const earth=pos(y0,3),earthV=vel(y0,3),stop=dest=>dest===4?50000:2000000;
function propagate({T,p,v,a,b,clocks},record){
 const y=new Float64Array(record?7+N:6);
 y.set(p);y.set(v,3);
 if(record && clocks)y.set(clocks,6);
 const dt=T/count;
 for(let j=0;j<=count;j++){
  const engine=j<count/2?a:b;
  if(record)record(j,j*dt,y,engine);
  if(j===count)break;
  const gap=min(j,count-1-j)*dt;
  const cap=gap<sec?180:gap<5*sec?900:3600;
  const n=refinement*max(2,Math.ceil(dt/cap)),h=dt/n;
  for(let k=0;k<n;k++){
   const t=j*dt+k*h;
   if(record){if(k)record(null,t,y,engine);clockStep(y,t,h,engine)}
   else step(y,t,h,engine)
  }
 }
 return y
}
function linearSolve(cols,rhs){
 const n=rhs.length,A=rhs.map((x,i)=>cols.map(c=>c[i]).concat(x));
 for(let k=0;k<n;k++){
  for(let i=k+1;i<n;i++)if(abs(A[i][k])>abs(A[k][k]))[A[i],A[k]]=[A[k],A[i]];
  const pivot=A[k][k];assert(abs(pivot)>1e-14);
  A[k]=A[k].map(x=>x/pivot);
  for(let i=0;i<n;i++)if(i!==k)A[i]=sub(A[i],mul(A[k],A[i][k]))
 }
 return A.map(r=>r[n])
}
const gmEarth=planets[3].mu, parking=planets[3].radius+400, handoff=100000;
const polarAxis=[0,0,1];
function localState(t,y){
 const s=system(t,temp),r=sub(xyz(y),pos(s,3)),v=sub(xyz(y,3),vel(s,3));
 return {r,v,d:norm(r),speed:norm(v),radial:dot(unit(r),v)}
}
// Select a point on the handoff sphere for each trial outward velocity.
// Angular momentum r_p v_p fixes the transverse speed for a 400 km perigee.
// Numerical integration back to perigee includes lunar and solar tides.
function coastPosition(v){
 const u=sub(v,earthV),speed=norm(u);
 const periSpeed=sqrt(speed**2+2*gmEarth*(1/parking-1/handoff));
 const sine=parking*periSpeed/(handoff*speed);
 return add(earth,combine(unit(u),unit(cross(polarAxis,u)),handoff*sqrt(1-sine*sine),-handoff*sine))
}
const departureStep=4/refinement;
function coastDeparture(f){
 const y=new Float64Array(7+N);
 y.set(f.p);y.set(f.v,3);
 const track=[];
 for(let t=0;t>-sec;t-=departureStep){
  track.push({t,y:y.slice()});
  const trial=y.slice();
  clockStep(trial,t,-departureStep,zero);
  if(localState(t-departureStep,trial).radial<=0){
   let lo=0,hi=departureStep;
   for(let j=0;j<35;j++){
    const mid=(lo+hi)/2,copy=y.slice();
    clockStep(copy,t,-mid,zero);
    if(localState(t-mid,copy).radial>0)lo=mid;else hi=mid
   }
   clockStep(y,t,-hi,zero);
   track.push({t:t-hi,y});
   return track.reverse()
  }
  y.set(trial)
 }
 throw Error("No outbound perigee")
}
// Prograde thrust in Earth's frame. Integrate to a fixed epoch, solving
// ignition time and orbital phase so the ship crosses 100,000 km outbound
// with its velocity aimed along the approximate transfer direction.
function fusionDeparture(dest,accel){
 const a=g0*accel,guess=2*sqrt(norm(sub(pos(y0,dest),earth))/a);
 const forward=unit(sub(pos(system(guess),dest),earth)),side=unit(cross(polarAxis,forward));
 let time=sqrt(2*(handoff-parking)/a),phase=0;
 for(let attempt=0;attempt<12;attempt++){
  const s=system(-time),y=new Float64Array(7+N);
  y.set(add(pos(s,3),mul(combine(forward,side,cos(phase),sin(phase)),parking)));
  y.set(add(vel(s,3),mul(combine(forward,side,-sin(phase),cos(phase)),sqrt(gmEarth/parking))),3);
  const steps=Math.ceil(time/departureStep),h=time/steps,track=[];
  for(let j=0;j<steps;j++){
   const t=(j-steps)*h;
   track.push({t,y:y.slice()});
   clockStep(y,t,h,a)
  }
  const {v,d,radial}=localState(0,y),error=Math.atan2(dot(v,side),dot(v,forward));
  assert(radial>0);
  if(abs(d-handoff)<1e-4 && abs(error)<1e-9){
   track.push({t:0,y});
   return track
  }
  time+=(handoff-d)/radial;
  phase-=error
 }
 throw Error("Could not target powered departure")
}
function departure(dest,accel,track,f){
 const ignition=track[0],state=localState(ignition.t,ignition.y);
 const circular=sqrt(gmEarth/state.d),period=TAU*state.d/circular;
 assert(abs(state.d-parking)<10 && abs(state.radial)<1e-6);
 const initial=ignition.y.slice();
 const parkingV=add(vel(system(ignition.t),3),mul(unit(state.v),circular));
 const impulse=norm(sub(xyz(initial,3),parkingV));
 initial.set(parkingV,3);
 // Orient the preceding quarter orbit to meet the required injection state.
 const burnIndex=96,escapeCount=288;
 const pre=[],n=Math.ceil(period/(4*burnIndex*departureStep)),h=-period/(4*burnIndex*n);
 for(let j=0;j<burnIndex*n;j++){
  clockStep(initial,ignition.t+j*h,h,zero);
  pre.push({t:ignition.t+(j+1)*h,y:initial.slice()})
 }
 pre.reverse();
 const offset=pre[0].y.slice(6),watch=encounters(),frames=[];
 for(const row of [...pre,...track]){
  for(let j=0;j<offset.length;j++)row.y[j+6]-=offset[j];
  watch.observe(row.t,row.y)
 }
 for(let j=0;j<burnIndex;j++){
  const row=pre[j*n];
  frames.push(snapshot(row.t,row.y,zero,3))
 }
 const thrust=accel*g0;
 let k=0;
 for(let j=0;j<=escapeCount;j++){
  // Give the fast turn near perigee extra viewing time.
  const t=j===escapeCount?0:ignition.t*(1-(j/escapeCount)**1.55);
  while(k+1<track.length && track[k+1].t<=t)k++;
  const row=track[k],copy=row.y.slice();
  if(t>row.t)clockStep(copy,row.t,t-row.t,thrust);
  const engine=accel?mul(unit(localState(t,copy).v),thrust):zero;
  frames.push(snapshot(t,copy,engine,3))
 }
 const exit=track.at(-1).y,exitState=localState(0,exit);
 assert(abs(exitState.d-handoff)<.001 && exitState.radial>0 && exitState.speed>sqrt(2*gmEarth/handoff));
 assert(norm(sub(f.p,xyz(exit)))<1e-7 && norm(sub(f.v,xyz(exit,3)))<1e-10);
 f.clocks=exit.slice(6);
 const departure={burnIndex,radius:state.d,circular,deltaV:accel?-thrust*ignition.t:impulse};
 console.log("Departure",dest,accel,"altitude",state.d-planets[3].radius,"duration h",-frames[0].t*24,"dv",departure.deltaV,"exit",exitState.speed,"ms",frames.at(-1).n);
 return {dest,accel,duration:0,frames,passes:watch.finish(frames),departure,
   outbound:accel,inbound:0,peak:max(...frames.map(x=>x.v))}
}
function coast(dest){
 const days=dest===4?260:985,T=days*sec,end=system(T);
 const source=sub(earth,pos(y0,0)),target=sub(pos(end,dest),pos(end,0));
 const u=sub(earthV,vel(y0,0)),w=sub(vel(end,dest),vel(end,0));
 let p=source,q=target,v,f;
 for(let j=0;j<8;j++){
  [v,f]=lambert(p,q,days);
  p=add(source,mul(unit(sub(v,u)),1e5));
  q=sub(target,mul(unit(sub(f,w)),stop(dest)))
 }
 const excess=sub(v,u);
 const flight={T,p:add(p,pos(y0,0)),q:add(q,pos(end,0)),a:zero,b:zero,
  v:add(earthV,mul(unit(excess),sqrt(dot(excess,excess)+2*planets[3].mu/1e5)))};
 // Differential correction of the launch velocity using the full field.
 const miss=v=>sub(xyz(propagate({...flight,v,p:coastPosition(v)})),flight.q);
 for(let j=0;j<24;j++){
  const err=miss(flight.v);
  if(norm(err)<.01)return {...flight,p:coastPosition(flight.v)};
  const eps=1e-6;
  const jac=zero.map((_,k)=>{
   const dv=zero.slice();dv[k]=eps;
   return mul(sub(miss(add(flight.v,dv)),miss(sub(flight.v,dv))),.5/eps)
  });
  const delta=linearSolve(jac,err);
  let scale=1;
  while(scale>1/128 && norm(miss(sub(flight.v,mul(delta,scale))))>norm(err))scale/=2;
  flight.v=sub(flight.v,mul(delta,scale));
  console.log("Coast residual km",dest,norm(err))
 }
 throw Error("Failed to target coast")
}
function powered(dest,accel,exit){
 const p=xyz(exit),v=xyz(exit,3);
 const limit=accel*g0;
 function guess(T){
  const s=system(T),r=pos(s,dest),w=vel(s,dest),aim=unit(sub(r,earth));
  const q=sub(r,mul(aim,stop(dest)));
  const D=mul(sub(q,p),4/T**2);
  return {T,p,q,v,w,a:sub(D,combine(v,w,3/T,1/T)),b:sub(combine(v,w,1/T,3/T),D)}
 }
 const peak=f=>max(norm(f.a),norm(f.b));
 let lo=1000,hi=80*sec;
 for(let i=0;i<44;i++){
  const t=(lo+hi)/2;
  if(peak(guess(t))>limit)lo=t;else hi=t
 }
 let T=hi;
 for(let iter=0;iter<15;iter++){
  const f=guess(T);
  // Use the two-burn kinematic inverse to correct the integrated arrival state.
  for(let j=0;j<15;j++){
   const end=propagate(f),dp=sub(f.q,xyz(end)),dv=sub(f.w,xyz(end,3));
   if(norm(dp)<.001 && norm(dv)<1e-8)break;
   f.a=add(f.a,combine(dp,dv,4/T**2,-1/T));
   f.b=add(f.b,combine(dp,dv,-4/T**2,3/T))
  }
  if(abs(peak(f)/limit-1)<1e-9)return f;
  T*=sqrt(peak(f)/limit)
 }
 throw Error("Failed to set thrust")
}
function point([x,y,z]){return {x,y,z}}
// At 24 Hz, add eight seconds of viewing time at each end. Measure each
// encounter's timescale on the actual trajectory, including the moving planet.
// The extra viewing time tapers to a constant, so midcourse retains its cadence.
const extra=192;
function sampleTimes(f,dest,track){
 function timescale(id,arrival,span){
  const baseline=arrival?stop(dest):100000;
  let prior=0,last=0;
  for(let k=0;k<track.length;k++){
   const {t,y}=track[arrival?track.length-1-k:k];
   const elapsed=arrival?f.T-t:t;
   const delta=norm(sub(xyz(y),pos(system(t,temp),id)))-baseline;
   if(delta>=span){
    const crossing=last+(elapsed-last)*(span-prior)/(delta-prior);
    return min(f.T/12,crossing)
   }
   prior=delta;last=elapsed
  }
  throw Error("Missing encounter boundary")
 }
 const departure=timescale(3,false,360000);
 const approach=timescale(dest,true,dest===4?15000:250000);
 const taper=(t,scale)=>1-max(0,1-t/(6*scale))**6;
 function playback(t){
  return count*t/f.T+extra*(taper(t,departure)+1-taper(f.T-t,approach))
 }
 const total=count+2*extra;
 return Array.from({length:total+1},(_,i)=>{
  // Preserve original grid points exactly wherever possible, including the flip.
  const middle=(i-extra)*f.T/count;
  if(i===0 || i===total)return i===0?0:f.T;
  if(i===total/2)return f.T/2;
  if(middle>=6*departure && f.T-middle>=6*approach)return middle;
  let lo=0,hi=f.T;
  for(let j=0;j<56;j++){
   const t=(lo+hi)/2;
   if(playback(t)<i)lo=t;else hi=t
  }
  return (lo+hi)/2
 })
}
function snapshot(t,y,engine,dest){

  const s=system(t,temp),ship=xyz(y),v=xyz(y,3);
  const origin=pos(s,0),boost=vel(s,0);
  const positions=ids.map(i=>point(mul(sub(pos(s,i),origin),1/AU)));
  const velocities=ids.map(i=>point(sub(vel(s,i),boost)));
  const lag=ids.map(i=>factor*ids.reduce((sum,k)=>sum+potential(s,i,k),0));
  const speed=ids.map(i=>norm(vel(s,i)));
  const rates=ids.map(i=>{
   const g=(lag[3]-lag[i])*1000,k=(deficit(speed[3]**2)-deficit(speed[i]**2))*1000;
   return [speed[i],g,k,g+k,lag[i]]
  });
  const contributions=Array.from(y.slice(6,6+N)),g=contributions.reduce((a,b)=>a+b),k=y[6+N];
  const d=new Float64Array(6);shipRates(y,t,d,engine);
  const netG=norm(xyz(d,3))/g0,alongG=dot(xyz(d,3),unit(v))/g0;
  assert(abs(alongG)<=netG+1e-10 && rates[3][3]===0);
  // Independent sum validates the vector acceleration including the selected engine.
  const total=ids.reduce((vec,i)=>{
   const r=sub(pos(s,i),ship);
   return add(vec,mul(r,planets[i].mu/norm(r)**3))
  },engine);
  assert(norm(sub(total,xyz(d,3)))<1e-15);
  return {positions,velocities,rates,contributions,g,k,n:g+k,t:t/sec,v:norm(v),netG,alongG,
   ship:point(mul(sub(ship,origin),1/AU)),relativeSpeed:norm(sub(v,vel(s,dest)))}
}
function encounters(){
 const passes=ids.slice(9,pluto).map(id=>({id,distance:Infinity,day:0,frame:0}));
 let prior,priorTime=0;
 function observe(t,y){
  const s=system(t,temp),ship=xyz(y);
  const relative=passes.map(({id})=>sub(pos(s,id),ship));
  if(prior)passes.forEach((p,i)=>{
   const a=prior[i],d=sub(relative[i],a);
   const u=max(0,min(1,-dot(a,d)/max(1e-18,dot(d,d))));
   const dist=norm(add(a,mul(d,u)))/AU;
   if(dist<p.distance){
    p.distance=dist;p.day=(priorTime+u*(t-priorTime))/sec;
   }
  });
  prior=relative;priorTime=t;
 }
 function finish(frames){
  for(const p of passes){
   p.frame=frames.reduce((best,r,i)=>abs(r.t-p.day)<abs(frames[best].t-p.day)?i:best,0)
  }
  return passes.sort((a,b)=>a.distance-b.distance)
 }
 return {observe,finish}
}
function simulate(dest,accel){
 const exitArc=accel?fusionDeparture(dest,accel):null;
 const f=accel?powered(dest,accel,exitArc.at(-1).y):coast(dest),frames=[],duration=f.T/sec;
 const outbound=departure(dest,accel,exitArc??coastDeparture(f),f);
 departures.push(outbound);
 const track=[],watch=encounters();
 const y=propagate(f,(j,t,y,engine)=>{
  watch.observe(t,y);
  track.push({t,y:y.slice()})
 });
 const times=refinement===1?sampleTimes(f,dest,track):
  baseline.flights.find(b=>b.dest===dest && b.accel===accel).frames.map((r,i,rows)=>
   i===(rows.length-1)/2?f.T/2:i===rows.length-1?f.T:r.t*sec);
 let left=0;
 for(const t of times){
  while(left+1<track.length && track[left+1].t<=t)left++;
  // Advance a copy only for the fractional remainder of an RK4 integration step.
  // Sampling must never change the calibrated solution or accumulated clocks.
  const anchor=track[left],y=anchor.y.slice();
  if(t>anchor.t)clockStep(y,anchor.t,t-anchor.t,anchor.t<f.T/2?f.a:f.b);
  const engine=frames.length<(times.length-1)/2?f.a:f.b;
  frames.push(snapshot(t,y,engine,dest))
 }
 const passes=watch.finish(frames);
 const endDeparture=outbound.frames.at(-1);
 for(const key of ["n","k","g","v","t","ship","contributions"])assert.deepStrictEqual(endDeparture[key],frames[0][key]);
 const miss=norm(sub(xyz(y),f.q));
 assert(miss<.01 && frames.length===count+2*extra+1);
 const half=(frames.length-1)/2;
 assert(abs(frames[half].t-duration/2)<1e-10);
 if(accel)assert(frames[half-1].alongG>0 && frames[half].alongG<0);
 assert(frames.every((r,i)=>!i || r.t>frames[i-1].t));
 if(refinement===1)assert(abs(frames[half+1].t-frames[half].t-duration/count)<1e-9);
 assert(abs(max(norm(f.a),norm(f.b))/g0-accel)<1e-8);
 if(accel)assert(norm(sub(xyz(y,3),f.w))<1e-8);
 const last=frames.at(-1);
 const arrival=system(f.T),relV=sub(xyz(y,3),vel(arrival,dest)),relP=sub(xyz(y),pos(arrival,dest));
 const h2=norm(cross(relP,relV))**2,gm=planets[dest].mu;
 const energy=dot(relV,relV)/2-gm/norm(relP);
 console.log("Endpoint",dest,accel,"relative km/s",norm(relV),"radial",dot(relV,unit(relP)),
   "circular",sqrt(gm/norm(relP)),"escape",sqrt(2*gm/norm(relP)),"two-body periapsis km",h2/gm/(1+sqrt(1+2*energy*h2/gm**2)));
 assert(last.contributions.every(x=>Number.isFinite(x)&&x!==0));
 console.log(planets[dest].name,accel,duration,"days, ms",last.g,last.k,last.n,"miss km",miss);
 insertions.push(insert(dest,accel,f.T,y));
 return {dest,accel,duration,frames,passes,
  outbound:norm(f.a)/g0,inbound:norm(f.b)/g0,peak:max(...frames.map(x=>x.v))}
}
// Two idealized impulses connect the radial cruise endpoint to a bound orbit.
// Preserve inward speed and choose a prograde component to target a periapsis.
// The two-body estimate seeds the aim. Both arcs use the complete gravity field.
function insert(dest,accel,start,state){
 const gm=planets[dest].mu,target=dest===4?4500:200000;
 const dt=(dest===4?12:60)/refinement;
 function relative(t,y){
  const s=system(t,temp),r=sub(xyz(y),pos(s,dest)),v=sub(xyz(y,3),vel(s,dest));
  return {r,v,d:norm(r),vr:dot(unit(r),v)}
 }
 const initial=relative(start,state),{r,v,d,vr}=initial;
 const tangent=unit(cross([0,0,1],r)),radial=mul(unit(r),min(0,vr));
 const speed=sqrt((dot(radial,radial)+2*gm*(1/target-1/d))*target**2/(d*d-target*target));
 const burn1=sub(add(radial,mul(tangent,speed)),v);
 const y=state.slice();y.set(add(xyz(y,3),burn1),3);
 const watch=encounters(),frames=[],track=[];
 let t=start,peri;
 // Locate the first radial speed zero from inbound to outbound by bisection.
 while(t-start<10*sec){
  watch.observe(t,y);track.push({t,y:y.slice()});
  const next=y.slice();clockStep(next,t,dt,zero);
  if(relative(t+dt,next).vr>=0){
   let lo=0,hi=dt;
   for(let k=0;k<32;k++){
    const h=(lo+hi)/2,trial=y.slice();
    clockStep(trial,t,h,zero);
    if(relative(t+h,trial).vr<0)lo=h;else hi=h
   }
   clockStep(y,t,hi,zero);t+=hi;
   peri=relative(t,y);break
  }
  t+=dt;y.set(next)
 }
 assert(peri && abs(peri.d/target-1)<.02 && abs(peri.vr)<1e-6);
 const burnIndex=216,orbitCount=240;
 // Concentrate playback samples around closest approach.
 let left=0;
 for(let i=0;i<burnIndex;i++){
  const u=i/burnIndex,when=start+(t-start)*(1-(1-u)**1.6);
  while(left+1<track.length && track[left+1].t<=when)left++;
  const a=track[left],copy=a.y.slice();clockStep(copy,a.t,when-a.t,zero);
  frames.push(snapshot(when,copy,zero,dest))
 }
 const circular=sqrt(gm/peri.d);
 const transverse=unit(sub(peri.v,mul(unit(peri.r),peri.vr)));
 const burn2=sub(mul(transverse,circular),peri.v);
 y.set(add(xyz(y,3),burn2),3);
 const period=TAU*peri.d/circular,burnTime=t;
 const h=period/orbitCount,n=Math.ceil(h/dt);
 let drift=0;
 for(let i=0;i<=orbitCount;i++){
  t=burnTime+i*h;
  const now=relative(t,y);
  drift=max(drift,abs(now.d/peri.d-1));
  assert(dot(now.v,now.v)/2-gm/now.d<0);
  frames.push(snapshot(t,y,zero,dest));
  if(i<orbitCount)for(let j=0;j<n;j++){
   watch.observe(t+j*h/n,y);
   clockStep(y,t+j*h/n,h/n,zero)
  }
 }
 watch.observe(t,y);
 const closure=norm(sub(relative(t,y).r,peri.r));
 assert(drift<.002 && closure<.01*peri.d);
 const insertion={burnIndex,approachDV:norm(burn1),captureDV:norm(burn2),
  radius:peri.d,period:period/sec,entrySpeed:norm(v),periSpeed:norm(peri.v),circular};
 console.log("Capture",dest,accel,"radius",peri.d,"burns",norm(burn1),norm(burn2),"period hrs",period/3600,"closure km",closure);
 return {dest,accel,duration:t/sec,frames,passes:watch.finish(frames),insertion,
   outbound:0,inbound:0,peak:max(...frames.map(x=>x.v))}
}
const insertions=[],departures=[];
const baseline=refinement===1?null:JSON.parse(fs.readFileSync("Missions.json"));
const flights=[];
for(const dest of [4,5])for(const accel of [0,.1,.3,1])flights.push(simulate(dest,accel));
if(refinement===1){
 fs.writeFileSync("Missions.json",JSON.stringify({planets,flights,insertions,departures},(k,v)=>{
  if(typeof v!=="number")return v;
  assert(Number.isFinite(v));return +v.toPrecision(13)
 }))
}else{
 const original=baseline;
 for(const [i,f] of flights.entries()){
  const oldExit=original.departures[i],newExit=departures[i];
  const delta=max(...newExit.frames.map((r,k)=>norm(sub(Object.values(r.ship),Object.values(oldExit.frames[k].ship)))*AU));
  console.log("Refined departure delta km",delta);
  assert(delta<1 && abs(oldExit.frames.at(-1).n-newExit.frames.at(-1).n)<.00001);
  const base=original.flights[i],last=f.frames.at(-1),other=base.frames.at(-1);
  const err=max(...f.frames.map((r,j)=>norm(sub(Object.values(r.ship),Object.values(base.frames[j].ship)))*AU));
  const clock=max(abs(last.g-other.g),abs(last.k-other.k),abs(last.n-other.n));
  console.log("Refined",f.dest,f.accel,"max position delta km",err,"arrival clock delta ms",clock);
  for(const j of [firstMartian,firstMartian+1,charon]){
   const relative=r=>mul(sub(Object.values(r.positions[j]),Object.values(r.positions[planets[j].parent])),AU);
   const delta=max(...f.frames.map((r,k)=>norm(sub(relative(r),relative(base.frames[k])))));
   console.log(planets[j].name,"maximum relative position change km",delta);
   assert(delta<10)
  }
  assert(err<10 && clock<.0001)
  const a=original.insertions[i],b=insertions[i];
  const endError=norm(sub(Object.values(a.frames.at(-1).ship),Object.values(b.frames.at(-1).ship)))*AU;
  console.log("Insertion end delta km",endError);
  assert(endError<10 && abs(a.frames.at(-1).n-b.frames.at(-1).n)<.0001)
 }
}
