// Y up, metres. All shaders operate on the same simulated instant.
//  0..3 camera + time, aspect, focal, aim
//  4..6 gait / reload, state, age & damage flash / resolution, hp & HUD
//  7..9 sensor, hull profile, sweeping gun, dodges, focus and hit state
// 10..29 swivel + health, initial aim + jam age, target + burst, tip + time since firing
// 30..32 rifle hit, view kick + pressure, HUD size + plant progress + shake
// 33..39 latest impacts per cannon, pressure origin + age, charge + fuse seconds
// 40..279 simulated tracer head + status, previous head + launch tick
// 280..359 last sixteen soil impacts for each cannon
// 360 fracture counts and peak, 361..366 strengths of 24 hull impacts
// 367 peak displacement in mm, head pitch and roll in millidegrees, dents
// 368 active mud plumes, total hard hits, displacement at feet, head offset
// 369 air transit (s), blast front Y (m), speed inside the hull (m/s), lifted bodies
// 370 plume tip Y, charge crater radius, live crater floor Y (m), overhead view
// 372..383 squad XZ, ground Y, phase, or hit XYZ and -(1 + seconds since hit)
// 384..719 fourteen rigid poses per unit, each centre + radius and quaternion
// 720..731 last hard contact with the mud per suit and time since landing
// 732..971 up to 80 rigid hull and gun poses: centre + radius, quaternion,
//           local mass centre + clearance. 972..995 impact sites and ages.
layout(std140) uniform Frame { vec4 u[996]; };
// Each active landing has a position and age, then skid XZ, radius, depth.
layout(std140) uniform Mud { vec4 landings[192]; };
uniform sampler2D storm;
uniform sampler2D mud;
#define eye u[0].xyz
#define seconds u[0].w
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
#define ruptureTime (blastTime-u[369].x)
#define hullCount int(u[360].x)
#define wreckCount int(u[360].y)
float impactPower(int i){return u[361+i/4][i%4];}
#define PI 3.14159265
const vec3 fogTint=vec3(.542,.560,.595);
const vec3 hot=vec3(1.,.317,.127);
const vec3 arc=vec3(.145,.409,1.0);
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
