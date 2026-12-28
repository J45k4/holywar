// Ballistic spray of wet earth. Position is a function of simulated time, so
// the effect freezes during pause and matches the native & WebAssembly replays.
out vec3 p;
flat out float tone;
void main(){
    gl_Position=vec4(0.,0.,2.,1.);p=vec3(0.);tone=0.;
    int id=(gl_VertexID/24);
    bool wreck=id>=28*80;
    int eventId= wreck?(id-28*80)/48:id/28;
    vec4 strike;
    if(wreck)strike=landings[2*eventId];else strike=u[280+eventId];
    float age=strike.w;
    if(age<0. || age>(wreck?1.9:.78))return;
    float seed=wreck?float((id-28*80)%48)+hash2(strike.xz)*517.:float(id)+251.+hash2(strike.xz);
    float k=hash(seed),q=hash(135.+seed*2.15);
    float t=age-hash(71.+seed*3.)*.045;
    if(t<0.)return;
    float angle=hash(seed*83.1)*2.*PI;
    float v=.66*mix(1.9,8.5,k);
    float radius=.76*(.01+.067*q*q*q);
    vec3 speed=vec3(cos(angle)*v,mix(1.1,8.8,hash(seed*3.23)),sin(angle)*v);
    speed.y*=.55;
    vec3 center=strike.xyz+speed*t+vec3(0.,.04-4.905*t*t,0.);
    radius*=1.-smoothstep(.72,1.,age/.78);
    if(wreck){
        vec4 cut=landings[2*eventId+1];
        vec2 dir=vec2(cos(angle),sin(angle));
        vec2 bank=mudBank(cut,dir,q-.5);
        float force=sqrt(.24*cut.z+.69*cut.w);
        radius=(.038+.165*q*q)*force;
        v=(2.7+6.2*k)*force;
        vec2 slip=dir*v+cut.xy*2.;
        float lift=(2.8+7.7*hash(seed*2.7))*force*(1.-q*.28);
        float drag=mix(1.3,.46,q);
        float travel=(1.-exp(-drag*t))/drag;
        vec2 start=strike.xz+bank;
        center=vec3(start.x,strike.y+.02+.08*cut.w,start.y)
               +vec3(slip.x,lift,slip.y)*travel-vec3(0.,9.81*(t-travel)/drag,0.);
        radius*=1.-smoothstep(1.54,1.90,t);
        // The large charge can carry clods all the way to the camera.
        // Break up oversized silhouettes before they obscure the eruption.
        if(blasting && eventId==0 && blastTime<=1.90){
            float depth=dot(center-eye,forwardDir);
            if(depth<=.35)return;
            radius=min(radius,.033*(depth-.35)/focal);
        }
    }
    if(center.y<groundAt(center.xz) || length(center-eye)<.35)return;
    const vec3 pts[6]=vec3[6](vec3(1.,-.31,-.24),vec3(.13,-.11,-.94),vec3(-1.,.04,-.16),
                              vec3(-.25,.25,1.1),vec3(.18,1.,-.1),vec3(.12,-.91,.16));
    const int order[24]=int[24](0,1,4,1,2,4,2,3,4,3,0,4,1,0,5,2,1,5,3,2,5,0,3,5);
    vec3 corner=pts[order[gl_VertexID%24]]*vec3(.72+k,.58+.6*hash(seed*7.),.83);
    corner.xy=rot(angle+t*v*2.)*corner.xy;
    corner.yz=rot(t*(k*31.-15.))*corner.yz;
    p=center+corner*radius;tone=wreck?-1.-k:k;
    gl_Position=clipPoint(p);
}
