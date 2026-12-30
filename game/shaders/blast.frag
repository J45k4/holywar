// The flash outruns a slower column of incandescent gas, mud and steam.
// March a short segment inside its world-space bounds. Depth test the
// front of the volume so nearer armour can still silhouette against it.
in vec2 screen;
out vec4 color;

float billow(vec3 p){
    vec3 n=floor(p);
    vec3 f=fract(p);
    f=f*f*(3.-2.*f);
    vec2 shift=vec2(71.,37.);
    vec2 uv=n.xy+f.xy+shift*n.z+.5;
    float a=textureLod(storm,uv/512.,0.).a;
    float b=textureLod(storm,(uv+shift)/512.,0.).a;
    return mix(a,b,f.z)-.5;
}
void main(){
    float t=blastTime;
    vec3 ray=worldRay(screen);
    vec3 offset=eye-chargePos;
    float gap=u[8].x-chargePos.y;
    float roof=gap+u[8].y;
    float top=plumeTop-chargePos.y;
    float bottom=min(-.15,pitFloor-chargePos.y-.2);
    float reach=5.+(5.+3.4*u[8].z)*(1.-exp(-t*2.7));
    // After clearing the crown the head spills past the rising plates.
    float vent=smoothstep(roof,roof+24.,top);
    float radius=reach+u[8].z*1.25*vent+distance(chargePos.xz,spire.xz);
    // Intersect a capped cylinder, including views straight up from the base.
    float a=max(.00001,dot(ray.xz,ray.xz));
    float b=dot(offset.xz,ray.xz);
    float h=b*b-a*(dot(offset.xz,offset.xz)-radius*radius);
    if(h<=0.)discard;
    float nearD=max(.08,(-b-sqrt(h))/a);
    float farD=(-b+sqrt(h))/a;
    vec2 cap=(vec2(bottom,top)-offset.y)/(abs(ray.y)<.00001?.00001:ray.y);
    nearD=max(nearD,min(cap.x,cap.y));
    farD=min(farD,max(cap.x,cap.y));
    if(farD<=nearD)discard;

    float stepSize=(farD-nearD)/28.;
    float d=nearD+stepSize*(.13+.74*hash2(gl_FragCoord.xy));
    float remain=1.;
    float first=farD;
    vec3 light=vec3(0.);
    float baseRadius=1.5+(1.5+1.32*u[8].z)*(1.-exp(-t*4.8));
    float topFade=1.-smoothstep(1.30,2.50,t);
    for(int i=0;i<28;i++,d+=stepSize){
        vec3 p=offset+ray*d;
        // Connect the actual case to the axis of the hovering hull.
        float y=max(0.,p.y);
        p.xz+=(chargePos.xz-spire.xz)*smoothstep(0.,gap,y);
        float swept=y/max(.1,top);
        // Contained in the hull, the jet expands into a rolling head
        // above the crown. The foot reaches down to the moving floor.
        float outside=smoothstep(roof-4.,roof+20.,y);
        p.xz+=vec2(.88,-.43)*t*t*swept;
        float capShape=sqrt(max(0.,1.-sq(max(0.,swept-.80)/.20)));
        float head=exp(-sq((swept-.84)*6.));
        float width=baseRadius*(.46+.55*exp(-y*.21)+.54*outside+(.30+1.52*outside)*head)*capShape;
        float r=length(p.xz);
        if(r>width*1.52+.8)continue;
        // Advect faster through the centre. Fold smaller scales back into
        // the rolls of the large plume to give a broken, boiling outline.
        vec3 q=p;
        q.y-=t*(17.+14.*exp(-r*.21));
        q*=vec3(.39,.30,.39)/(1.+t*.55+outside*.72);
        float macro=billow(q);
        q+=macro*1.45;
        float detail=billow(q.yzx*2.35);
        float grain=billow(q.zxy*5.31+detail);
        float noise=macro+.51*detail+.24*grain;
        float density=1.-r/max(.1,width)+noise*.88;
        float age=max(0.,t-y/132.);
        float fog=smoothstep(-.06,.53,density)*topFade;
        fog*=smoothstep(bottom,bottom+.4,p.y)*(1.-smoothstep(.92,1.,swept));
        fog*=1.-smoothstep(.65,1.75,age)*.88;
        if(fog<.003)continue;
        first=min(first,d);
        float core=1.-smoothstep(.04,1.18,r/max(.1,width));
        float fuel=.64*core+.18+noise*.86-.14*swept;
        float heat=sat(fuel*1.7+.24-age*1.38-smoothstep(1.03,1.84,t)*.60
                       +outside*(.44*vent-.08*head));
        vec3 smoke=mix(vec3(.085,.075,.078),vec3(.394,.382,.364),sat(.5+detail+noise*.46));
        smoke+=.12*vec3(.83,.91,1.)*swept;
        vec3 flame=vec3(1.,.165,.034)*smoothstep(.03,.61,heat);
        flame+=vec3(.67,.61,.19)*smoothstep(.35,.91,heat);
        flame+=vec3(.52,.61,.89)*smoothstep(.68,1.,heat);
        vec3 source=smoke*(1.-.84*heat)+flame;
        source=mix(source,fogTint,(1.-exp(-d*.014))*(1.-heat*.89));
        float trans=exp(-stepSize*fog*(.28+heat*.49)*(1.-swept*.49));
        light+=remain*(1.-trans)*source;
        remain*=trans;
        if(remain<.015)break;
    }
    float alpha=1.-remain;
    if(alpha<.005)discard;
    vec4 clip=clipPoint(eye+ray*first);
    gl_FragDepth=.5+.5*clip.z/clip.w;
    color=vec4(light/alpha,alpha);
}
