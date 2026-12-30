flat in vec3 eventData;
flat in int firstPart;
out vec4 color;

float roundEnd(vec3 offset,vec3 ray,float r){
    float a=dot(ray,ray),b=dot(ray,offset);
    float det=b*b-a*(dot(offset,offset)-r*r);
    return det>0.?(-b-sqrt(det))/a:1000.;
}
// The same perpendicular cylinder and two spherical caps as volumeRay.
// Work relative to the camera to preserve precision at glancing angles.
float bodyDepth(vec3 ray,vec4 start,vec4 finish){
    vec3 offset=eye-start.xyz;
    vec3 limb=finish.xyz-start.xyz;
    if(finish.w<0.){
        float span=length(limb);
        vec3 axis=limb/span,tip=finish.xyz-eye;
        float slope=1.+sq(start.w/span);
        float h=dot(tip,axis),dh=dot(ray,axis);
        float a=1.-dh*dh*slope;
        float mid=dot(ray,tip)-h*dh*slope;
        float c=dot(tip,tip)-h*h*slope;
        float disc=mid*mid-a*c;
        float nearHit=1000.;
        if(dh>0. && h>=span){
            float t=(h-span)/dh;
            if(length(offset+ray*t)<=start.w)nearHit=t;
        }
        if(disc>=0. && abs(a)>.00001){
            vec2 roots=(mid+vec2(-1.,1.)*sqrt(disc))/a;
            for(int j=0;j<2;j++){
                float at=h-dh*roots[j];
                if(roots[j]>0. && at>=0. && at<=span)nearHit=min(nearHit,roots[j]);
            }
        }
        return nearHit;
    }
    float l2=dot(limb,limb);
    float off=dot(offset,limb),speed=dot(ray,limb);
    vec3 perp=ray-limb*(speed/l2);
    float t=1000.;
    if(dot(perp,perp)>.00001)t=roundEnd(offset-limb*(off/l2),perp,start.w);
    float k=off+speed*t;
    if(t<1000. && k>=0. && k<=l2)return t;
    return min(roundEnd(offset,ray,start.w),roundEnd(offset-limb,ray,start.w));
}
vec3 jointNormal(vec3 p){
    vec3 n=vec3(0.);
    for(int j=0;j<15;j++){
        int i=firstPart+j*2;
        vec4 a=line[i],b=line[i+1];
        vec3 limb=b.xyz-a.xyz,rel=p-a.xyz;
        float t=sat(dot(rel,limb)/dot(limb,limb));
        vec3 offset=rel-limb*t;
        if(b.w<0.){
            float end=dot(rel,normalize(limb));
            float skirt=length(offset)-a.w*(1.-t);
            float gap=max(skirt,-end);
            float weight=1.-smoothstep(.003,.051,abs(gap));
            vec3 normal=offset+limb*(1.-t)*a.w*a.w/dot(limb,limb);
            n+=weight*normalize(mix(-limb,normal,smoothstep(.0,.016,end)));
        }else{
            float weight=1.-smoothstep(.0,.049,abs(length(offset)-a.w));
            n+=weight*offset/a.w;
        }
    }
    return normalize(n);
}
// Distance across the film. Crossing a gap between an arm and the
// breastplate costs more than following the two halves of one limb.
int region(int i){
    if(i<2)return 0;
    if(i<5)return 1;
    if(i<9)return 2+(i-5)/2;
    return 4+(i-9)/3;
}
float coupling(int limb,float source){
    if(region(limb)==region(int(source)))return 1.;
    if(limb<5 || source<5.)return .60;
    return .17;
}
void main(){
    vec3 ray=worldRay(gl_FragCoord.xy*2./viewport-1.);
    float d=1000.;
    int panel=0;
    for(int j=0;j<15;j++){
        int b=firstPart+2*j;
        float z=bodyDepth(ray,line[b],line[b+1]);
        if(z<d){d=z;panel=j;}
    }
    if(d>=999. || d<.03)discard;
    vec3 p=eye+ray*d;
    vec4 projected=clipPoint(p);
    gl_FragDepth=.5+.5*projected.z/projected.w;
    int id=int(eventData.x);
    vec4 root=line[8+2*id];
    vec3 n=jointNormal(p);
    float rim=pow(1.-sat(-dot(ray,n)),2.73);
    vec3 local=(p-root.xyz)/root.w;
    vec2 uv=vec2(dot(local.xz,line[1].xy)+local.z*.16,local.y);
    // Cold, uneven highlights travel across wet armour. The strength
    // of a hit elsewhere on this fighter never lights the whole outline.
    vec3 haze=texture(storm,uv*.89+vec2(.047*seconds,0.)).rgb-.5;
    float grain=texture(mud,uv*2.7+.05*haze.xy).g-.5;
    float wrinkle=.075*haze.r+.027*haze.g+.018*grain;
    float glint=sat(.64+1.23*haze.z+.36*grain);
    // Give the travelling crest a wider footprint when a whole
    // shoulder only covers a few pixels. Keep the same limb coupling.
    float farHit=smoothstep(8.,24.,d);
    float ripple=0.,light=0.,spark=0.;
    for(int j=0;j<12;j++){
        int b=420+j*3;
        float age=line[b].w;
        if(line[b+1].w!=eventData.x || age>.59)continue;
        vec4 mark=line[456+j];
        float r=distance(p,mark.xyz);
        bool cut=line[b+2].w>=2.;
        float spread=age*(cut?2.36:3.74);
        float front=r-spread+wrinkle;
        float link=mix(1.,coupling(panel,mark.w),smoothstep(.06,.26,r));
        float amp=exp(-age*(cut?4.7:5.8-farHit)-r*(1.52-.65*farHit))*link;
        amp*=1.-smoothstep(.36,.59,age);
        float crest=exp(-abs(front)*mix(91.,34.,farHit))+.43*exp(-abs(front+.057+wrinkle)*147.);
        float energy=amp*(1.-smoothstep(.014,.22,front));
        ripple+=crest*amp;
        light=max(light,energy);
        spark+=exp(-r*22.-age*15.);
    }
    vec3 cold=vec3(.119,.61,1.),ice=vec3(.72,.93,1.);
    vec3 rgb=cold*light*(.097+rim*1.84)*(.45+glint);
    rgb+=mix(cold,ice,.17+.39*glint)*min(1.47,ripple)*(.33+1.37*glint);
    rgb+=ice*(spark*1.2+rim*rim*light*.57);
    rgb+=cold*farHit*(.54*light+.38*ripple);
    if(eventData.y>0.){
        float t=eventData.z;
        vec3 delta=p-knifeContact.xyz;
        float r=length(delta);
        float link=mix(1.,coupling(panel,knifeContact.w),smoothstep(.04,.21,r));
        if(eventData.y==1.){
            // A slow point makes a small dimple. Folds draw in towards
            // the blade as pressure builds, leaving the face in shadow.
            float bend=dot(n,ray)+1.;
            float phase=(r+wrinkle*.79+.036*bend)*72.+t*9.;
            float folds=pow(.5+.5*sin(phase),6.);
            float reach=.16+.18*t;
            float skin=exp(-r/reach)*link;
            float heat=(.43+.75*t)*skin;
            float stress=exp(-abs(r-.056-.046*t+wrinkle)*72.);
            rgb+=pressureLight()*heat*(.38+.52*stress+glint*(.27*folds+1.32*rim));
            rgb+=vec3(1.,.86,.64)*(.46+.62*t)*exp(-r*32.);
        }else{
            float wave=r-2.56*t+2.55*wrinkle;
            float arc=exp(-abs(wave)*42.)+rim*.84*(1.-smoothstep(.0,.13,wave));
            rgb+=vec3(1.,.33,.069)*(arc*(.43+.89*glint)+.59*exp(-r*5.))*exp(-t*3.1);
            rgb+=ice*exp(-t*8.)*(rim+.14);
        }
    }
    color=vec4(rgb,0.);
}
