// Depth-tested halos, drifting dust and brief showers from a struck conduit.
out vec2 uv;
flat out int style;
flat out vec3 glow;
vec4 cabinPoint(vec3 p){
    p.y+=u[966].x;
    return clipPoint(p);
}
void main(){
    int k=gl_VertexID%6;
    uv=vec2((k==1||k==2||k==4)?1.:-1.,(k==2||k==4||k==5)?1.:-1.);
    int j=gl_VertexID/6;
    float id=float(j);
    float h=hash(id+.611);
    style=2;
    glow=vec3(0.);
    gl_Position=vec4(0.,0.,2.,1.);
    float radius=.12;
    vec3 p;
    if(j<18){
        float z=60.355+1.30*float(j/3);
        if(j%3==0){
            p=vec3(0.,2.55,z);
            glow=vec3(.321,.61,.914)*cabinPower()*.36;
            radius=.74;
        }else{
            float s=j%3==1?1.:-1.;
            p=vec3(1.33*s,2.035,z+.64);
            glow=baySignal()*.72;
            radius=.896;
        }
    }else if(j<22){
        float side=j%2==0?1.:-1.;
        p=vec3(side*.964,2.51,j<20?60.53:67.87);
        glow=baySignal()*.86;radius=1.09;
    }else if(j<134){
        float t=u[965].z-.184*hash(id*5.87+u[965].w);
        if(t<=0.||t>.784 || u[965].y==0.)return;
        float side=u[965].y;
        vec3 delta=vec3(-side*(.8+2.06*hash(id*4.12)),.77-h*2.7,hash(id*2.7)*3.1-1.42);
        p=vec3(side*1.16,2.411,u[965].w)+delta*t;
        p.y-=4.905*t*t;
        if(p.y<.195)return;
        delta.y-=9.81*t;
        vec4 a=cabinPoint(p);
        vec4 b=cabinPoint(p-delta*(.006+.012*h));
        if(min(a.w,b.w)<.15)return;
        vec2 axis=(a.xy/a.w-b.xy/b.w)*viewport;
        vec2 across=vec2(-axis.y,axis.x)/max(.001,length(axis));
        vec4 pos=mix(a,b,uv.x*.5+.5);
        pos.xy+=across*uv.y*vec2(1./aspect,1.)*max(.0032,pos.w*2.7/viewport.y);
        gl_Position=pos;
        glow=vec3(1.,.31+h*.39,.098)*(1.96-t*2.25)*(.4+h);
        style=1;return;
    }else{
        float a=cabinTime*.36+id*13.91;
        p=vec3(hash(id*2.56)*2.65-1.325+.127*sin(a),.25+2.27*fract(h-cabinTime*.034),
               60.66+7.13*hash(id*7.9)+.34*sin(a*.86));
        radius=.004+.008*hash(id*.81);
        glow=mix(vec3(.64,.806,1.),baySignal(),h)*(.079+.17*h+.32*hullHit);
    }
    vec4 c=cabinPoint(p);
    if(c.w<.04)return;
    c.xy+=uv*radius*focal*vec2(1./aspect,1.);
    glow*=smoothstep(.10,.59,c.w);
    gl_Position=c;
}
