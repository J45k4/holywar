// Y up, metres. All shaders operate on the same simulated instant.
//  0..3 camera + time, aspect, focal, aim
//  4..6 gait / reload, state, age & damage flash / resolution, hp & HUD
//  7..9 sensor, hull profile, sweeping gun, dodges, shield blocks and hit state
// 10..29 swivel + feed status, initial aim, target + burst, tip + time since firing
// 30..32 rifle hit, view kick + pressure, HUD size + plant progress + shake
// 33..39 latest impacts per cannon, pressure origin + age, charge + fuse seconds
// 40..279 simulated tracer head + status, previous head + launch tick
// 280..359 last sixteen soil impacts for each cannon
// 360 fracture counts and peak, 361..366 strengths of 24 hull impacts
// 367 peak displacement in mm, head pitch and roll in millidegrees, dents
// 368 active mud plumes, total hard hits, displacement at feet, head offset
// 369 air transit (s), blast front Y (m), speed inside the hull (m/s), lifted bodies
// 370 plume tip Y, charge crater radius, live crater floor Y (m), overhead view
// 371 aboard, hatch fraction, run to the field, altitude in metres
// 372..383 squad XZ, ground Y, phase, or hit XYZ and -(1 + seconds since hit)
// 384..719 fourteen rigid poses per unit, each centre + radius and quaternion
// 720..731 last hard contact with the mud per suit and time since landing
// 732..971 up to 80 rigid hull and gun poses: centre + radius, quaternion,
//           local mass centre + clearance. 972..995 impact sites and ages.
// In transit 732..955 are eight standing suits, 956..963 are their roots,
// 964 cabin time, flight time, thrust, launch light. 965 impact, side, age, hit Z.
// 966 current and preceding deck height in the descent view.
// Before collapse 967 counts additional closing ports in 972..995.
// 996 moving hull origin + distance from player to the curtain centre,
// 997..1000 rifle strikes, 1001 player feet + half-width of the resisting layer.
// 1002 battle time, immersion, inner side and pulse. 1003 receiver loss,
// breath hold, battle sub-tick and count of outgoing crossings.
// 1004..1008 firing ports and ages, 1009..1022 seven rifle ricochet sweeps.
layout(std140) uniform Frame { vec4 u[1023]; };
#define fieldContact u[1001]
#define spire u[996].xyz
// Each active landing has a position and age, then skid XZ, radius, depth.
layout(std140) uniform Mud { vec4 landings[192]; };
// 0 counts, 1..14 deck origins + thrust and rotations, 15 total launches + infantry launches.
// 16 onward: 24 flights with tip + state, velocity + age, field contact +
// age, normal + soil age, up to 32 samples, original tip + source id
// launch velocity + roll, damaged nozzle axis + throttle. Slots 0..5 are ships, 8..11 are shoulder launchers.
layout(std140) uniform Air { vec4 traffic[952]; };
// Damage totals, 11 mass centres, then per transport a contact and
// damage state, 11 rigid poses with velocity, two 24-sample plumes and shadow bounds.
// 600..606 hatch, occupant count, time on ground and camera inside. 607 player deck + totals.
// 608..663 suit roots + phase. 664..719 and 720..726 sorted instance
// indices for the soldiers and the ships. 727 nearest solid cabin.
// 728..734 bounds of each squad on the ground, for local shadows.
// 735..790 active boot, impact and landing sites, at most one per suit.
// 791..909 per ship, count and up to eight paths (entry/age, axis/part).
// 910..965 active smoke sources (ship and shot) in render order.
// 966..1021 floor crossing and age, or a negative age until contact.
layout(std140) uniform Damage { vec4 hulls[1022]; };
int boreBase(int i){return 791+17*i;}
int boreCount(int i){return int(hulls[boreBase(i)].x);}
int hullSlot(int i){return 12+84*i;}
int jointSlot(int i,int joint){return hullSlot(i)+2+3*joint;}
bool lostShip(int i){return hulls[hullSlot(i)+1].x>=1.;}
vec3 jointTurn(vec4 q,vec3 p){return p+2.*cross(q.xyz,cross(q.xyz,p)+q.w*p);}
int shipTotal(){return int(traffic[0].x);}
int flightTotal(){return int(traffic[0].y);}
int flightSlot(int i){return 16+i*39;}
vec3 shipTurn(int i,vec3 p){
    vec4 q=traffic[i*2+2];
    return jointTurn(q,p);
}
vec3 shipPoint(int i,vec3 p){return traffic[i*2+1].xyz+shipTurn(i,p);}
vec3 shipVector(int i,vec3 v){
    vec4 q=traffic[i*2+2];q.xyz=-q.xyz;
    return jointTurn(q,v);
}
vec3 deckPoint(int i,vec3 p){return shipVector(i,p-traffic[i*2+1].xyz);}
uniform sampler2D storm;
uniform sampler2D mud;
#define eye u[0].xyz
#define helmetTime u[0].w
#define seconds u[1002].x
#define fieldLoad u[1002].y
#define innerSide u[1002].z
#define pulseWave u[1002].w
#define interference u[1003].x
#define holdingBreath u[1003].y
#define battleFraction u[1003].z
#define rightDir u[1].xyz
#define aspect u[1].w
#define upDir u[2].xyz
#define focal u[2].w
#define forwardDir u[3].xyz
#define ads u[3].w
#define viewport u[6].xy
#define planting u[32].z
#define shockStrength u[32].w
#define chargePos u[39].xyz
#define fuseSeconds u[39].w
#define collapsed (u[7].w<.5)
#define blasting (u[369].x>0.)
#define blastTime u[5].z
#define blastFront u[369].y
#define plumeTop u[370].x
#define pitRadius u[370].y
#define pitFloor u[370].z
#define overheadView (u[370].w>.5)
#define aboard (u[371].x>.5)
#define hatch u[371].y
#define runOut u[371].z
#define cabinTime u[964].x
#define hullHit u[965].x
#define ruptureTime (blastTime-u[369].x)
#define hullCount int(u[360].x)
#define wreckCount int(u[360].y)
float impactPower(int i){return u[361+i/4][i%4];}
#define PI 3.14159265
const vec3 fogTint=vec3(.542,.560,.595);
const vec3 hot=vec3(1.,.317,.127);
const vec3 arc=vec3(.145,.409,1.0);
const vec3 fieldRed=vec3(1.,.026,.018);
float fieldProximity(){
    return (collapsed || aboard)?0.:1.-smoothstep(0.,4.,u[996].w-fieldContact.w);
}
float immersion(){
    if(collapsed || aboard || distance(eye.xz,fieldContact.xz)>.4)return 0.;
    return 1.-smoothstep(-.08,.12,u[996].w-fieldContact.w);
}
const vec3 sun=vec3(-.562,.508,-.653);
const int teamSize=12;
float sat(float v){return clamp(v,0.,1.);}
float sq(float v){return v*v;}
float timeSinceRupture(float localHeight){return ruptureTime-localHeight/u[369].z;}
float hash(float n) {
    vec3 a=fract(vec3(n)*vec3(.1031,.1030,.0973));
    a+=dot(a,a.yzx+33.33);
    return fract((a.x+a.y)*a.z);
}
float hash2(vec2 v) {vec3 p=fract(v.xyx*.1031);p+=dot(p,p.yzx+33.33);return fract((p.x+p.y)*p.z);}
mat2 rot(float a){float c=cos(a),s=sin(a);return mat2(c,s,-s,c);}
vec3 camera(vec3 v){return vec3(dot(v,rightDir),dot(v,upDir),dot(v,forwardDir));}
vec4 project(vec3 v) {
    return vec4(v.x*focal/aspect,v.y*focal,v.z*1.00024-.06001,v.z);
}
vec4 clipPoint(vec3 p) {return project(camera(p-eye));}
vec3 worldRay(vec2 screen) {
    return normalize(forwardDir*focal+rightDir*screen.x*aspect+upDir*screen.y);
}
float mistAmount(vec3 v,float d) {
    float groundFog=exp(-max(v.y,0.)*.095);
    return 1.-exp(-d*(.0048+.039*groundFog));
}
vec3 mist(vec3 v, float d, vec3 base) {
    float haze=mistAmount(v,d);
    float column=textureLod(storm,v.xy*vec2(.012,.036)+v.zy*vec2(.011,.013)+vec2(seconds*.009,0.),1.8).r;
    float veil=1.-exp(-d*.005*smoothstep(.33,.9,column));
    vec3 tint=fogTint-vec3(.15,.128,.10)*smoothstep(5.,68.,v.y);
    return mix(base,tint+(column-.5)*.11,haze+(1.-haze)*veil);
}
// Position, heading and phase of infantry advancing around the exclusion zone.
vec4 soldier(int id) {return u[372+id];}
float gunFlash(int i){
    // Both the hot core and the afterglow start on a real launch.
    float age=u[25+i].w;
    float fired=floor((seconds-age)*60.+.5);
    float intensity=mix(.8,1.14,hash(fired+float(i)*17.));
    return intensity*(.73*exp(-age*31.)+.64*exp(-age*11.));
}
float fieldRadius(float h) {
    float z=max(h-u[8].x-u[8].y*.78,0.)/(u[8].y*.22+4.0);
    return u[8].w*sqrt(max(.0,1.-z*z));
}
uniform sampler2D heights;
uniform sampler2D tremors;
float elevation(vec4 data) {
    vec2 rg=floor(data.rg*255.+.5);
    return (rg.x+256.*rg.y-65536.*step(128.,rg.y))*.001;
}
float heightNode(ivec2 id){return elevation(texelFetch(heights,id,0));}
// Red/green hold signed tenths of a mm, blue/alpha hold signed mm/s.
// Interpolate the same two triangles as the collision field.
vec2 motionNode(ivec2 id){
    vec4 data=texelFetch(tremors,id,0);
    return vec2(elevation(data)*.1,elevation(data.barg));
}
// Height, velocity and the two height differences across this triangle.
vec4 motionAt(vec2 node){
    if(u[367].x<.5)return vec4(0.);
    vec2 grid=clamp(node*.125,vec2(0.),vec2(128.));
    ivec2 ij=min(ivec2(grid),ivec2(127));
    vec2 f=grid-vec2(ij);
    float b=1.-f.x-f.y;
    vec2 r=motionNode(ij+ivec2(1,0)),d=motionNode(ij+ivec2(0,1));
    if(b>=0.){
        vec2 a=motionNode(ij);
        return vec4(a*b+r*f.x+d*f.y,r.x-a.x,d.x-a.x);
    }
    vec2 c=motionNode(ij+ivec2(1,1));
    return vec4(-c*b+d*(1.-f.x)+r*(1.-f.y),c.x-d.x,c.x-r.x);
}
// A capsule's two end caps and sides share the displaced mud. Favour the
// forward bank in an oblique impact. All lengths in the packet are metres.
vec2 mudBank(vec4 furrow,vec2 outward,float scatter){
    float along=dot(outward,furrow.xy)/max(.01,length(furrow.xy));
    return furrow.xy*smoothstep(-.42,.42,along+scatter*.35)
         + outward*furrow.z*(.68+scatter*.27);
}
float groundAt(vec2 xz) {
    vec2 node=xz*5.+vec2(512.,462.);
    if(any(lessThan(node,vec2(0.)))||any(greaterThanEqual(node,vec2(1024.))))return 0.;
    ivec2 a=ivec2(node);
    vec2 f=fract(node);
    float r=heightNode(a+ivec2(1,0)),d=heightNode(a+ivec2(0,1));
    float b=1.-f.x-f.y;
    float offset=motionAt(node).x;
    if(b>=0.)return offset+heightNode(a)*b+r*f.x+d*f.y;
    return offset-heightNode(a+ivec2(1,1))*b+d*(1.-f.x)+r*(1.-f.y);
}

// Intersect the actual liner, weather face and internal fittings with
// the same jagged tunnel. A negative multiplier means open air. Other
// values give the remaining diffuse light plus a cooling, torn steel lip.
vec4 boreFinish(int ship,vec3 p){
    vec4 result=vec4(0.,0.,0.,1.);
    int n=boreCount(ship);
    for(int j=0;j<n;j++){
        int k=boreBase(ship)+1+j*2;
        vec4 shot=hulls[k];
        vec3 axis=hulls[k+1].xyz;
        if(p.y<.24 && abs(p.x)<1.72 && p.z> -3.60 && p.z<4.2 && shot.y>.24 && axis.y<0.){
            vec4 exitSite=hulls[966+ship*8+j];
            if(exitSite.w<0.)continue;
            shot=exitSite;
        }
        vec3 rel=p-shot.xyz;
        float along=dot(rel,axis);
        if(along<-.56 || along>2.65+shot.w*128.)continue;
        vec3 off=rel-axis*along;
        float r2=dot(off,off);
        if(r2>.1225)continue;
        vec3 side=normalize(cross(axis,abs(axis.y)<.9?vec3(0.,1.,0.):vec3(1.,0.,0.)));
        vec2 face=vec2(dot(off,side),dot(off,cross(axis,side)));
        float r=sqrt(r2);
        vec2 ray=face/max(r,.0001);
        float seed=float(k)*.716;
        // Irregular radial tears line up across consecutive armour plies.
        float torn=textureLod(storm,ray*.31+seed,1.).r;
        vec3 fleck=textureLod(storm,face*.86+seed,1.).rgb;
        float scale=mix(.62,1.,smoothstep(.2,.8,p.y));
        float rim=scale*(.088+.021*hash(float(k))+.083*(torn-.5)+.041*(fleck.r-.5));
        float gap=r-rim;
        if(gap<0.)return vec4(0.,0.,0.,-1.);
        float metal=1.-smoothstep(.004,.022,gap);
        float charred=smoothstep(.02,.15+.09*fleck.g,gap);
        float heat=exp(-1.72*shot.w)*(1.-smoothstep(.004,.04,gap));
        result.w=min(result.w,.12+.88*charred);
        result.rgb+=vec3(.36,.405,.46)*metal*(.38+.78*fleck.b)
                  +vec3(1.86,.43,.045)*heat*(.24+fleck.g);
    }
    return result;
}
// The warning lamps follow the two 200 ms calls of the overhead horn.
float warningPulse(){
    if(!aboard || boreCount(6)==0 || u[964].w>.5)return 0.;
    float age=hulls[boreBase(6)+1].w-.10;
    if(age<0.)return 0.;
    float t=mod(age,.8);
    return 1.-smoothstep(.058,.136,min(abs(t-.10),abs(t-.36667)));
}
// The emergency circuit stays on as a strike knocks down the ceiling lamps.
float cabinPower(){
    float age=u[965].z;
    float dip=(.58+.22*sin(age*45.))*hullHit;
    return max(.084,.94+.052*sin(cabinTime*2.7)-dip-.34*warningPulse());
}
vec3 baySignal(){
    vec3 ready=vec3(.17,1.,.53);
    vec3 red=vec3(1.,.135,.038)*(.92+.08*cos(cabinTime*4.2));
    red+=vec3(1.38,.054,.009)*warningPulse();
    return mix(red,ready,u[964].w);
}

float shipFlash(int id){
    float t=fract(seconds*.83+float(id)*.346);
    return exp(-t*40.)+exp(-abs(t-.15)*61.);
}
