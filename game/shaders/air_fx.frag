// Premultiplied output. Light adds to the scene and smoke also obscures it.
in vec2 uv;
flat in vec4 glow;
flat in float seed;
flat in int style;
out vec4 color;
void main(){
    float r=dot(uv,uv);
    if(style==0){
        color=glow*max(0.,exp(-4.3*r)-.013)*(.41+exp(-19.*r)*1.04);return;
    }
    float t=uv.y*.5+.5;
    float x=abs(uv.x);
    if(style==1){
        float band=.95+.142*sin(t*24.-seconds*48.);
        float jet=exp(-sq(x)*3.2)*sq(1.-t)*band;
        vec3 core=vec3(.681,.81,.89)*exp(-sq(x)*15.)*sq(1.-t)*.62;
        color=vec4(glow.rgb*jet+core*sat(glow.b+glow.g),0.);return;
    }
    if(style==3){
        color=glow*exp(-sq(x)*4.3)*(1.-sq(uv.y));return;
    }
    if(style==4){
        color=glow*exp(-sq(x)*3.7)*sq(1.-t);return;
    }
    if(style==5){
        float haze=glow.a*exp(-sq(x)*4.1);
        color=vec4(glow.rgb*haze,haze);return;
    }
    if(r>1.)discard;
    vec2 scroll=vec2(seed*.719,seed*.39-seconds*.064);
    vec2 warp=textureLod(storm,uv*.24+scroll,1.).rg-.5;
    vec4 vapor=textureLod(storm,uv*.34+warp*.18+scroll,1.4);
    float grain=vapor.r*.5+vapor.g*.32+vapor.b*.18;
    float density=glow.a*(1.-smoothstep(.04,1.,r));
    if(style==2){
        float opacity=density*smoothstep(.26,.65,grain);
        vec3 c=glow.rgb*(.78+.38*grain+.07*uv.y);
        color=vec4(c*opacity,opacity);
    }else{
        float f=smoothstep(.21,.89,grain+.34*density-.24*r);
        float opacity=density*f;
        vec3 c=glow.rgb*f+vec3(.41,.64,.48)*pow(f,7.);
        color=vec4(c*opacity,opacity*.93);
    }
}
