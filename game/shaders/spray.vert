out vec2 uv;
flat out vec4 tint;
flat out vec2 seed;
void main(){
    int k=gl_VertexID%6;
    uv=vec2((k==1||k==2||k==4)?1.:-1.,(k==2||k==4||k==5)?1.:-1.);
    gl_Position=vec4(0.,0.,2.,1.);tint=vec4(0.);seed=vec2(0.);
    int id=(gl_VertexID/6);
    if(id>=128+5*80+12*14){
        if(!collapsed)return;
        int index=id-(128+5*80+12*14);
        int piece=index/4;
        if(piece>=wreckCount)return;
        vec4 body=u[732+3*piece];
        vec4 home=u[734+3*piece];
        float life=timeSinceRupture(home.y);
        if(life<0.)return;
        if(index%4==0){
            float h=max(0.,home.w);
            if(h>12.)return;
            float reach=overheadView?1.06:1.41;
            vec2 xz=body.xz+uv*(body.w*reach+.34+h*.32);
            vec4 c=clipPoint(vec3(xz.x,groundAt(xz)+.016,xz.y));
            c.z-=.000016*c.w;
            gl_Position=c;
            // The shadow is blended after the ground. Attenuate it on
            // the same side of the fog bank as the casting fragment.
            float mask=1.-calm*smoothstep(1.8,5.7,length(body.xz-eye.xz));
            tint=vec4(.023,.026,.031,mask*exp(-h*.33)*(overheadView?.46:.84));
            seed=vec2(-1.);
            return;
        }
        float key=float(index)+1.4;
        seed=vec2(hash(key),hash(key*53.));
        float phase=float(index%4)*.085+seed.x*.07;
        vec3 origin=home.xyz+spire;
        vec3 trail=(body.xyz-origin)/max(.2,life);
        trail.y-=4.905*life;
        float hotTime=exp(-life*.68);
        vec3 pos=body.xyz-trail*min(phase,life)*smoothstep(.2,3.,home.w);
        pos+=body.w*vec3(seed.x-.5,.24+seed.y,hash(key*5.7)-.5);
        vec4 c=clipPoint(pos);
        if(c.w<1.6 || life>5.)return;
        float radius=min(body.w,3.8)*(.44+phase*2.7)*smoothstep(.03,.52,life);
        c.xy+=uv*radius*focal*vec2(1./aspect,1.);
        gl_Position=c;
        vec3 steam=mix(vec3(.052,.055,.064),vec3(.39,.397,.41),seed.y);
        steam+=hot*exp(-life*2.6)*1.5;
        tint=vec4(steam,(.16+.63*hotTime)*(1.-smoothstep(3.,5.,life)));
        return;
    }
    if(id>=128+5*80){
        // Ground each scattered piece with a contact shadow. Conform the
        // corners to the same triangles that supported the rigid body.
        int piece=id-(128+5*80);
        if(soldier(piece/14).w>=0.)return;
        vec4 body=u[384+2*piece];
        float height=max(0.,body.y-groundAt(body.xz)-body.w*.5);
        float fade=exp(-height*4.)*(1.-smoothstep(12.,35.,distance(body.xyz,eye)));
        if(fade<.015)return;
        vec2 xz=body.xz+uv*(body.w*1.6+.11+height*.4);
        vec4 c=clipPoint(vec3(xz.x,groundAt(xz)+.008,xz.y));
        c.z-=.000016*c.w;
        gl_Position=c;
        tint=vec4(.023,.026,.031,fade*.82*(1.-calm*smoothstep(1.8,5.7,distance(body.xyz,eye))));
        seed=vec2(-1.);
        return;
    }
    if(id>=128){
        // Short wet plumes stay at each tracer's point of contact even as
        // new rounds fall nearby. Render only those close enough to resolve.
        vec4 impact=u[280+(id-128)/5];
        float life=impact.w;
        if(life<.001 || life>.55 || distance(eye,impact.xyz)>42.)return;
        float key=float(id)+32.;
        float angle=hash(key*1.6)*6.283;
        seed=vec2(hash(key),hash(key*4.29));
        float lift=life*(2.5+seed.x*4.8)-life*life*8.6;
        vec3 p=impact.xyz+vec3(cos(angle),0.,sin(angle))*life*(1.9+seed.y*3.1);
        p.y+=lift+.05;
        vec4 c=clipPoint(p);
        if(c.w<.35 || p.y<groundAt(p.xz))return;
        c.xy+=uv*(.15+1.95*life)*focal*vec2(.73/aspect,1.);
        gl_Position=c;
        vec3 dirt=mix(vec3(.103,.082,.07),fogTint,seed.y*.72);
        float a=smoothstep(.0,.046,life)*(1.-smoothstep(.085,.51,life));
        tint=vec4(dirt+hot*.92*exp(-life*12.),.62*a);
        return;
    }
    if(!blasting)return;
    float age=blastTime;
    vec3 start=chargePos;
    float power=1.;
    // Reuse the initial blast mist as staggered wisps of steam rising
    // from the wet, hot rim. This costs no extra draw or particle slots.
    if(id<32 && age>1.72){
        float n=float(id)+173.2;
        float life=age-1.72-hash(n*1.4)*3.8;
        if(life<=0. || life>=2.36)return;
        seed=vec2(hash(n),hash(n*3.1));
        float a=float(id)*2.39996;
        vec2 rim=vec2(cos(a),sin(a));
        vec3 p=start;
        p.xz+=rim*pitRadius*(.70+.23*seed.y);
        p.y=groundAt(p.xz)+.32+life*(1.9+seed.x*1.43);
        p.xz+=(rim*.39+vec2(-1.37,.53))*life;
        vec4 c=clipPoint(p);
        if(c.w<.35)return;
        c.xy+=uv*(.52+life*1.21)*focal*vec2(1./aspect,1.4);
        gl_Position=c;
        float opacity=smoothstep(0.,.57,life)*(1.-smoothstep(.77,2.36,life));
        vec3 vapor=mix(vec3(.23,.211,.207),fogTint,seed.y)+hot*.81*exp(-life*1.18);
        tint=vec4(vapor,.42*opacity);
        return;
    }
    if(id>=32){
        if(!collapsed)return;
        int hit=(id-32)/4;
        age=u[972+hit].w;
        start=u[972+hit].xyz;
        power=impactPower(hit);
        if(power<.01)return;
    }
    if(age<0. || age>2.65)return;
    float n=float(id)+58.;
    float a=hash(n*7.7)*6.283;
    seed=vec2(hash(n),hash(n*4.29));
    float size=id>=32?1.38*power:3.85;
    float radius=(.27+1.93*age)*size;
    vec3 speed=vec3(cos(a),0.,sin(a))*(1.9+seed.x*4.);
    vec3 center=start+speed*age*size;
    center.y+=(1.+seed.y*5.8)*power*age/(1.+age*age*1.6)+.29;
    vec4 c=clipPoint(center);
    if(c.w<.35)return;
    c.xy+=uv*radius*focal*vec2(1./aspect,1.);
    gl_Position=c;
    vec3 steam=mix(vec3(.129,.106,.101),fogTint,seed.y);
    float fade=smoothstep(.01,.08,age)*(1.-smoothstep(.18,1.72,age));
    tint=vec4(steam+hot*exp(-age*5.)*1.25,fade*.56);
    if(id>=32){
        vec3 mudMist=mix(vec3(.132,.096,.07),fogTint,.22+.68*seed.y);
        tint=vec4(mudMist+hot*exp(-age*9.)*.72,fade*.75);
    }
}
