// A torn sheet of muddy water and the drops it sheds. Each crown is a fan
// of streams with different launch angles. Drag slows the fine spray first.
out vec2 uv;
flat out vec4 surface; // seed, age, opacity, haze
flat out float jet;
void impactSpray(int index){
    int eventId=index/144;
    vec4 hit=landings[eventId*2];
    vec4 cut=landings[eventId*2+1];
    int k=index%144;
    bool sheet=k<24;
    float t=hit.w;
    if(t<.001 || t>1.90 || (sheet && t>.72))return;
    float d=distance(eye,hit.xyz);
    if(d>92. || (d>55. && k>=72))return;
    int corner=gl_VertexID%6;
    uv=vec2((corner==1||corner==2||corner==4)?1.:-1.,(corner==2||corner==4||corner==5)?1.:0.);
    float base=hash2(hit.xz);
    float j=float(k%24)+base*91.;
    float seed=float(k)+base*273.;
    float q=hash(seed*4.29);
    float angle=(float(k%24)+hash(j)*.83+base)*PI/12.;
    float height=hash(j*7.51);
    float force=sqrt(.24*cut.z+.69*cut.w);
    float v=(3.8+6.6*hash(j*2.7))*force;
    float lift=(5.4+8.6*height)*force;
    if(!sheet){
        t-=.07*hash(seed*1.3);
        if(t<=0.)return;
        angle+=(hash(seed*3.2)-.5)*.32;
        v*=.85+q*.63;
        lift*=.89+hash(seed*.83)*.57;
    }
    vec2 dir=vec2(cos(angle),sin(angle));
    vec2 bank=mudBank(cut,dir,hash(j*34.7)-.5);
    vec2 pos=hit.xz+bank;
    // Keep launch height fixed while later shocks move the ground below.
    vec3 origin=vec3(pos.x,hit.y+.045+.08*cut.w,pos.y);
    vec2 tangent=dir*v+cut.xy*2.3;
    vec3 velocity=vec3(tangent.x,lift,tangent.y);
    float drag=sheet?2.45:mix(1.75,4.2,q);
    float travel=(1.-exp(-drag*t))/drag;
    float fall=9.81*(t-travel)/drag;
    vec3 tip=origin+velocity*travel-vec3(0.,fall,0.);
    if(tip.y<groundAt(tip.xz) || length(tip-eye)<.55)return;
    vec3 p;
    float opacity=smoothstep(.35,2.1,d)*(1.-smoothstep(68.,92.,d));
    if(sheet){
        jet=2.;
        float tear=smoothstep(.12,.58,t);
        vec3 root=mix(origin,tip,.05+tear*.62);
        root.y=mix(groundAt(pos)-.09,root.y,tear);
        vec3 across=cross(velocity,eye-tip);
        across/=max(.001,length(across));
        float width=(.13*cut.z+.17+travel*2.4*force)*mix(.76,1.52,q);
        p=mix(root,tip,uv.y)+across*width*mix(1.42,.61,uv.y)*uv.x;
        opacity*=1.-smoothstep(.20,.71,t);
    }else{
        jet= -1.;
        vec3 speed=velocity*exp(-drag*t)-vec3(0.,9.81*travel,0.);
        float radius=(.016+.044*sq(hash(seed*2.1)))*force;
        vec3 across=cross(speed,eye-tip);
        across/=max(.001,length(across));
        vec3 along=cross(normalize(eye-tip),across);
        p=tip+across*radius*uv.x+(uv.y-.5)*(along*2.6*radius+speed*.011);
        opacity*=1.-smoothstep(.75,1.85,t);
    }
    surface=vec4(hash(seed*2.27),t,opacity,1.-exp(-d*.017));
    gl_Position=clipPoint(p);
}
void main(){
    gl_Position=vec4(0.,0.,2.,1.);uv=vec2(0.);surface=vec4(0.);jet=0.;
    int id=gl_VertexID/6;
    if(id>=96*81){impactSpray(id-96*81);return;}
    int eventId=id/96;
    bool rifle=eventId==80;
    vec4 hit;
    if(rifle){
        if(u[9].w!=4.)return;
        hit=u[30];
    }else hit=u[280+eventId];
    float scale=rifle?.43:1.;
    float t=hit.w/scale;
    if(t<.001 || t>.76)return;
    float d=distance(eye,hit.xyz);
    if(d>56.*scale)return;
    int k=id%96;
    bool sheet=k<16;
    if(sheet && t>.38)return;
    if(!sheet && d>23.*scale && k>41)return;
    int corner=gl_VertexID%6;
    uv=vec2((corner==1||corner==2||corner==4)?1.:-1.,(corner==2||corner==4||corner==5)?1.:0.);
    // A group of five droplets leaves the tip and edges of each of 16 jets.
    float base=hash2(hit.xz)+float(eventId)*.171;
    float j=float(k%16)+base*91.;
    float seed=float(id)+base;
    float q=hash(seed*4.29);
    float h=hash(j*7.51);
    float angle=(float(k%16)+hash(j)*.91+base)*PI/8.;
    float speed=mix(3.2,10.,hash(j*2.7));
    float lift=mix(3.4,11.7,h);
    // Let the faster streams clear the lip of an already excavated hole.
    lift+=max(0.,-hit.y)*(2.+5.*h);
    if(!sheet){
        t-=.034*hash(seed*1.3);
        if(t<=0.)return;
        angle+=(hash(seed*3.2)-.5)*.49;
        speed*=.81+q*.83;
        lift*=.69+hash(seed*.83)*.57;
    }
    vec3 dir=vec3(cos(angle),0.,sin(angle));
    vec3 velocity=dir*speed+vec3(0.,lift,0.);
    float drag=sheet?5.8:mix(4.2,9.,q);
    float travel=(1.-exp(-drag*t))/drag;
    float fall=9.81*(t-travel)/drag;
    vec3 origin=hit.xyz+dir*(.08*scale)+vec3(0.,.04,0.);
    vec3 tip=origin+(velocity*travel-vec3(0.,fall,0.))*scale*scale;
    if(tip.y<groundAt(tip.xz) || length(tip-eye)<.35)return;
    float opacity=smoothstep(.22,1.1,d)*(1.-smoothstep(29.*scale,56.*scale,d));
    vec3 p;
    if(sheet){
        jet=1.;
        // The tip leaves the old surface. Slower slurry keeps rising from
        // the excavated bed until the sheet tears free.
        float start=mix(.035,.48,smoothstep(.11,.35,t));
        vec3 root=origin+(start*velocity*travel-vec3(0.,fall,0.))*scale*scale;
        root.y=mix(groundAt(hit.xz)-.02,root.y,smoothstep(.16,.33,t));
        vec3 across=cross(velocity,eye-tip);
        across/=max(.001,length(across));
        float width=(.072+travel*1.65)*mix(.75,1.4,q)*mix(1.38,.54,uv.y)*scale;
        p=mix(root,tip,uv.y)+across*width*uv.x;
        opacity*=1.-smoothstep(.085,.38,t);
    }else{
        vec3 speedNow=velocity*exp(-drag*t)-vec3(0.,9.81*travel,0.);
        float radius=(.007+.018*sq(hash(seed*2.1)))*scale;
        vec3 across=cross(speedNow,eye-tip);
        across/=max(.001,length(across));
        vec3 along=cross(normalize(eye-tip),across);
        p=tip+across*radius*uv.x+(uv.y-.5)*(along*2.8*radius+speedNow*.007*scale);
        opacity*=1.-smoothstep(.4,.75,t);
    }
    surface=vec4(hash(seed*2.27),t,opacity,1.-exp(-d*.034));
    gl_Position=clipPoint(p);
}
