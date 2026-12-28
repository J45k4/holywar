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
    vec2 wobble=vec2(sin(seconds*127.),sin(seconds*153.+.3));
    uv=clamp(uv+wobble*shockStrength*.004,vec2(.002),vec2(.998));
    vec3 col=antialias(uv);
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
    vec3 ray=worldRay(screen);
    vec2 p=ray.xy+ray.z*vec2(.79,.12);
    vec2 layer=p*vec2(.53,1.12)+eye.xz*.002;
    vec2 wind=vec2(seconds*.015,-seconds*.0039);
    float vapor=texture(storm,layer+wind).r;
    float soft=texture(storm,layer*.73+wind*.65+vapor*.023).r;
    float low=exp(-abs(ray.y)*6.8);
    float veil=(.071+.305*low)*smoothstep(.28,.83,.62*vapor+.38*soft);
    col=mix(col,vec3(.664,.669,.687),veil);
    col=(col-.36)*1.068+.36;
    col*=1.-smoothstep(.19,2.24,vignette)*.234;
    col=mix(col,vec3(luma(col))*.83+vec3(.058,.067,.077),pressure*.58);
    col*=1.-pressure*rim*.42;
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
    if(u[5].y==1. && planting==0. && u[6].w>=0.){
        vec2 dotPos=screen*viewport*.5/max(.93,viewport.y/940.);
        vec2 a=abs(dotPos);
        float dist=length(a);
        float wide=max(a.x,a.y);
        float thin=min(a.x,a.y);
        float gap=5.+u[4].y*2.+u[4].w*5.;
        float bar=max(thin,max(gap-wide,wide-gap-10.));
        col=mix(col,vec3(.044,.045,.047),.6*(1.-ads)*(1.-smoothstep(.85,2.1,bar)));
        col=mix(col,vec3(.95,.97,.99),.86*(1.-ads)*(1.-smoothstep(.25,1.08,bar)));
        col=mix(col,vec3(1.,.165,.08),ads*(1.-smoothstep(.97,2.15,dist)));
        col+=hot*exp(-dist*.41)*.53*ads;
        if(u[30].w<.155 && (u[9].w==2. || u[9].w==3.)){
            float hit=(1.-smoothstep(.61,2.2,abs(a.x-a.y)))*smoothstep(4.,6.,thin)*(1.-smoothstep(10.,12.,wide));
            col=mix(col,u[9].w==3.?vec3(1.,.50,.24):vec3(1.),hit);
        }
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
