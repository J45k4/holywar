in vec2 screen;
uniform sampler2D passColor;
out vec4 color;

float luma(vec3 x){return dot(x,vec3(.299,.587,.114));}
vec3 antialias(vec2 uv) {
    vec2 dp=1./viewport;
    vec3 c=texture(passColor,uv).rgb;
    float nw=luma(texture(passColor,uv+vec2(-.76,.76)*dp).rgb);
    float ne=luma(texture(passColor,uv+vec2(.76,.76)*dp).rgb);
    float sw=luma(texture(passColor,uv+vec2(-.76,-.76)*dp).rgb);
    float se=luma(texture(passColor,uv+vec2(.76,-.76)*dp).rgb);
    float mn=min(min(nw,ne),min(sw,se)),mx=max(max(nw,ne),max(sw,se));
    if(mx-mn<.055)return c;
    vec2 axis=vec2(sw+se-ne-nw,nw+sw-ne-se);
    axis=clamp(axis/(min(abs(axis.x),abs(axis.y))+.037),vec2(-4.),vec2(4.))*dp;
    vec3 a=.5*(texture(passColor,uv-axis*.19).rgb+texture(passColor,uv+axis*.19).rgb);
    vec3 b=.5*a+.25*(texture(passColor,uv-axis*.48).rgb+texture(passColor,uv+axis*.48).rgb);
    return mix(c,(luma(b)<mn||luma(b)>mx)?a:b,.76);
}

// Sample opposite sides in pairs to cancel the slope of a flat plate.
// Ignore large depth jumps, emissive fixtures, and the outdoor render.
float contactShade(vec2 uv) {
    float depth=texture(passColor,uv).a;
    if(depth>.97)return 1.;
    float d=exp2(depth/.286)-1.;
    float radius=.087*focal/max(.5,d);
    vec2 scale=.5*radius*vec2(1./aspect,1.);
    float shade=0.;
    for(int i=0;i<6;i++) {
        float a=float(i)*2.39996+hash2(gl_FragCoord.xy)*3.14;
        vec2 shift=vec2(cos(a),sin(a))*float(i+2)/7.*scale;
        float l=texture(passColor,uv-shift).a;
        float r=texture(passColor,uv+shift).a;
        vec2 dz=d+1.-exp2(vec2(l,r)/.286);
        vec2 shadow=clamp(dz/.083,-1.,1.)*(1.-smoothstep(.124,.395,abs(dz)));
        shade+=max(0.,shadow.x+shadow.y-(d+1.)*.115);
    }
    return max(.54,1.-shade*.068);
}
vec3 glowAt(vec2 uv,vec2 offset) {
    vec3 v=texture(passColor,uv+offset/viewport).rgb;
    return v*max(0.,v.r-.66)*1.95;
}
void main(){
    vec2 uv=screen*.5+.5;
    // Impact kick is visual only, so the shot ray stays under player control.
    float pressure=u[31].z;
    float rim=smoothstep(.04,1.36,dot(screen,screen));
    if(pressure>0. || dot(abs(u[31].xy),vec2(1.))>.001){
        uv=.5+(uv-.5)*(1.-pressure*.035-u[31].w*.015);
        uv+=vec2(-.024*u[31].x/aspect,.021*u[31].y);
        uv.y+=screen.x*.015*u[31].x;
        // A brief compression front crosses the lens from the actual
        // impact point. Keep the centre readable for aiming through it.
        vec4 c=clipPoint(u[38].xyz);
        if(c.w>.3 && u[38].w<.26){
            vec2 radial=(screen-c.xy/c.w)*vec2(aspect,1.);
            float r=length(radial);
            float front=u[38].w*36.*focal/c.w;
            float wave=(r-front)/(.11+front*.16);
            uv+=radial/max(r,.001)*vec2(1./aspect,1.)*wave*exp(-wave*wave)*pressure*.062;
        }
    }
    // A view through the quiet side refracts only beyond the visible
    // curtain. Once immersed, the fluid fills the whole visor. Keep the
    // centre still, and keep the pressure fronts on the soldier's clock.
    float through=0.;
    if(innerSide>0.)through=innerSide*(1.-smoothstep(.05,.4,texture(passColor,uv).a));
    float lens=max(fieldLoad,.59*through);
    vec2 split=vec2(0.);
    float caustic=0.;
    if(lens>.001){
        float t=helmetTime;
        vec2 q=screen*vec2(aspect,1.);
        float r=length(q);
        float edge=smoothstep(.058,1.31,r);
        float amount=lens*edge;
        vec2 currents=textureLod(storm,q*vec2(.09,.17)+vec2(.026,-.074)*t,2.).rg-.5;
        vec2 stream=textureLod(storm,q*vec2(.18,.044)+currents*.066-vec2(.009,.051)*t,2.4).gb-.5;
        float crest=sin(5.5*r+currents.r*2.9-t*3.23);
        vec2 flow=vec2(sin(q.y*5.4+t*2.16+stream.y),cos(q.x*4.6-t*1.73+currents.x));
        flow+=currents*2.7+stream*2.;
        float bend=.068+.019*crest+.016*pulseWave;
        vec2 offset=-screen*bend+vec2(.011/aspect,.009)*flow;
        uv+=amount*offset;
        split=(q*.005+.0019*flow)*vec2(1./aspect,1.)*amount;
        caustic=amount*pow(max(0.,crest),16.);
    }
    vec2 wobble=vec2(sin(helmetTime*127.),sin(helmetTime*153.+.3));
    uv=clamp(uv+wobble*shockStrength*.004,vec2(.002),vec2(.998));
    vec3 col=antialias(uv);
    if(lens>.001){
        vec3 a=texture(passColor,uv+split).rgb;
        vec3 b=texture(passColor,uv-split).rgb;
        col=mix(col,vec3(a.r,col.g,b.b),.72*lens);
        vec3 echo=texture(passColor,uv+split*3.8).rgb;
        col+=max(vec3(0.),echo-col)*rim*lens*.33;
        col+=vec3(.11,.18,.23)*caustic;
    }
    if(pressure>.015){
        // Peripheral double vision, with a much shorter blur at the reticle.
        vec2 drag=(screen*.019+u[31].xy*.004)*pressure*(.17+.83*rim);
        vec3 a=texture(passColor,uv-drag).rgb;
        vec3 b=texture(passColor,uv+drag).rgb;
        vec3 c=texture(passColor,uv-drag*.42).rgb;
        vec3 d=texture(passColor,uv+drag*.42).rgb;
        vec3 smear=(vec3(a.r,(a.g+b.g)*.5,b.b)+c+d)/3.;
        col=mix(col,smear,pressure*(.24+rim*.6));
    }
    vec3 bloom=vec3(0.);
    for(int i=0;i<12;i++){
        float a=float(i)*2.39996;
        vec2 shift=vec2(cos(a),sin(a))*float(i+1)*.52;
        bloom+=glowAt(uv,shift);
    }
    col+=bloom*.054;
    float vignette=dot(screen,screen);
    vec3 inside=vec3(0.);
    float outside=1.;
    if(aboard){
        // No sky haze, blood tint or reticle in the pressure cabin.
        outside=smoothstep(.57,1.,runOut);
        inside=col*contactShade(uv)*(1.-.39*smoothstep(.16,1.92,vignette));
        inside+=vec3(1.,.434,.168)*sq(hullHit)*(.046+.098*rim);
        inside+=.022*(hash2(gl_FragCoord.xy+fract(cabinTime)*243.)-.5);
        if(outside==0. && u[5].y==1.){color=vec4(inside,1.);return;}
    }
    vec3 ray=worldRay(screen);
    vec2 p=ray.xy+ray.z*vec2(.79,.12);
    vec2 layer=p*vec2(.53,1.12)+eye.xz*.002;
    vec2 wind=vec2(seconds*.015,-seconds*.0039);
    float vapor=texture(storm,layer+wind).r;
    float soft=texture(storm,layer*.73+wind*.65+vapor*.023).r;
    float low=exp(-abs(ray.y)*6.8);
    float veil=(.071+.305*low)*smoothstep(.28,.83,.62*vapor+.38*soft);
    // The roof keeps the storm out of a boarded transport. Let the veil
    // return gradually on the ramp instead of misting the entire aisle.
    int bayId=int(hulls[727].x);
    if(bayId>=0 && (hulls[600+bayId].w>.5 || hulls[607].x>.5)){
        vec3 local=deckPoint(bayId,eye);
        float ramp=smoothstep(3.55,5.36,local.z);
        col*=mix(contactShade(uv),1.,ramp);
        veil*=ramp;
    }
    col=mix(col,vec3(.664,.669,.687),veil);
    col=(col-.36)*1.068+.36;
    col*=1.-smoothstep(.19,2.24,vignette)*.234;
    col=mix(col,vec3(luma(col))*.83+vec3(.058,.067,.077),pressure*.58);
    col*=1.-pressure*rim*.42;
    // Scattered light inside the charged air, even looking
    // away from its faces. Leave the reticle and damage pulse legible.
    col=mix(col,col*vec3(.78,.93,1.09)+vec3(.01,.017,.041),through*(1.-fieldLoad));
    col+=fieldRed*immersion()*(.038+(.10+.16*soft)*rim);
    col*=1.-fieldLoad*(.052+.214*rim);
    // Keep a red floor between pulses, even with bright sky behind the mesh.
    col*=mix(vec3(1.),vec3(1.015,.82,.795),fieldLoad);
    col+=fieldRed*fieldLoad*(.034+.024*rim);
    col+=fieldRed*pulseWave*(.016+.105*rim);
    col=mix(col,col*vec3(1.,.51,.44)+vec3(.51,.037,.009),sat(vignette*u[5].w*.76));
    col+=.019*(hash2(gl_FragCoord.xy+fract(seconds)*394.)-.5);
    if(blasting && blastTime<1.12){
        // A single burst of exposure from the case. Its centre blooms
        // first, then vision returns from the edges towards the source.
        vec3 delta=chargePos+vec3(0.,.42,0.)-eye;
        float distanceToCase=max(.1,length(delta));
        vec3 direction=delta/distanceToCase;
        float facing=smoothstep(-.36,.74,dot(forwardDir,direction));
        float angle=max(0.,1.-dot(direction,ray));
        float scatter=exp(-angle*4.);
        float reach=1.-.44*smoothstep(45.,118.,distanceToCase);
        float pulse=(.51+.49*smoothstep(0.,.027,blastTime))*(1.-smoothstep(.056,.20,blastTime));
        float glare=reach*(.19+.81*facing)*pulse;
        float tail=exp(-max(0.,blastTime-.053)*5.8)*reach;
        float burn=tail*(.069+.39*scatter+.69*exp(-angle*29.));
        col+=vec3(1.,.63,.32)*burn;
        vec3 white=vec3(1.,.989,.94)+vec3(.0,.011,.06)*scatter;
        col=mix(col,white,sat(glare*(.963+.24*scatter)));
    }
    if(aboard){
        col=mix(inside,col,outside);
        if(u[5].y!=1.){
            float shade=max(1.-smoothstep(.03,.64,uv.x),1.-smoothstep(.0,.21,uv.y));
            col=mix(col,vec3(.013,.023,.032),.86*shade);
        }
        color=vec4(col,1.);return;
    }
    if(u[5].y==1. && planting==0. && u[6].w>=0. && !overheadView && !blasting){
        vec2 dotPos=screen*viewport*.5/max(.93,viewport.y/940.);
        vec2 a=abs(dotPos);
        float dist=length(a);
        float wide=max(a.x,a.y);
        float thin=min(a.x,a.y);
        float signal=1.-.83*interference;
        float gap=5.+u[4].y*2.+u[4].w*5.+interference*3.;
        float bar=max(thin,max(gap-wide,wide-gap-10.));
        col=mix(col,vec3(.044,.045,.047),(.24+.36*signal)*(1.-ads)*(1.-smoothstep(.85,2.1,bar)));
        col=mix(col,mix(vec3(.95,.97,.99),hot,interference),signal*.86*(1.-ads)*(1.-smoothstep(.25,1.08,bar)));
        col=mix(col,vec3(1.,.165,.08),signal*ads*(1.-smoothstep(.97,2.15,dist)));
        col+=hot*exp(-dist*.41)*.53*ads*signal;
        // Brief, soft peripheral muzzle flare. Clear centre for aiming.
        float flash=exp(-u[30].w*41.);
        vec2 src=mix(vec2(.217,-.551),vec2(0.,-.145),ads);
        col+=vec3(1.,.571,.25)*flash*.74*exp(-dot(screen-src,screen-src)*31.);
    }else if(u[5].y!=1. && u[6].w>=0. && !overheadView){
        float shade=1.-smoothstep(.06,.68,uv.x);
        float bottom=1.-smoothstep(.0,.24,uv.y);
        float show=blasting?smoothstep(5.87,6.23,blastTime):1.;
        col=mix(col,vec3(.037,.054,.072),.9*max(shade,bottom)*show);
    }
    color=vec4(col,1.);
}
