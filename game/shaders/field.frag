in vec3 pos;
in vec3 fieldNormal;
in float angle;
flat in float shellSide;
out vec4 color;
// Cells are only energised near the travelling front of a deflection.
// An integer count around the circumference keeps the seam continuous.
float grid(vec2 p){
    vec2 span=vec2(1.,1.73205);
    vec2 a=mod(p,span)-.5*span;
    vec2 b=mod(p+.5*span,span)-.5*span;
    vec2 q=abs(dot(a,a)<dot(b,b)?a:b);
    return smoothstep(.417,.495,max(q.x,dot(q,vec2(.5,.866025))));
}
void main(){
    float rim=1.-abs(dot(normalize(fieldNormal),normalize(eye-pos)));
    vec2 cell=vec2(angle*8.,pos.y*1.07-seconds*.3);
    vec4 texel=texture(storm,cell*vec2(.045,.03)+vec2(.0,seconds*.014));
    float grain=smoothstep(.53,.87,texel.a);
    // A pressure ripple spreads from the crossing, shared by the centre
    // curtain and its two offset faces. Only the nearby cells turn red.
    float nearField=fieldProximity();
    float contact=0.;
    vec3 glow=vec3(0.);
    if(nearField>0.){
        vec3 delta=pos-fieldContact.xyz-vec3(0.,1.05,0.);
        float d2=dot(delta,delta);
        contact=nearField*exp(-.138*d2);
        if(d2<42.){
            float columns=floor(2.*PI*u[8].w*4.2+.5);
            vec2 uv=vec2(angle*columns/(2.*PI),pos.y*4.2)+shellSide*vec2(.24,.58);
            float edge=grid(uv);
            float pulse=.5+.5*cos(sqrt(d2)*10.-helmetTime*5.+texel.g*3.-shellSide*1.7);
            float shimmer=textureLod(storm,uv*vec2(11./columns,.009)+vec2(0.,helmetTime*.11),0.).b;
            float flecks=smoothstep(.72,.86,shimmer);
            float heat=.032+.072*pulse+.12*grain+.077*shimmer+.076*pulseWave;
            heat+=edge*(.071+.18*pulse+.53*flecks)+.19*flecks;
            float weight=mix(.56,1.,abs(shellSide))*smoothstep(.035,.18,distance(eye,pos));
            glow=contact*weight*(fieldRed*heat+vec3(1.,.32,.19)*edge*flecks*.25);
        }
    }
    if(shellSide!=0.){color=vec4(glow,0.);return;}
    float intensity=.003+.027*pow(rim,3.)+.162*pow(rim,16.);
    float lines=pow(abs(cos(angle*48.)),36.);
    intensity*=.51+.74*texel.r;
    intensity+=(lines*.025+smoothstep(.72,.80,texel.b)*.15)*(.19+pow(rim,4.));
    intensity+=grain*(.008+.6*pow(rim,8.));
    intensity+=.14*exp(-abs(pos.y)*1.24);
    float wave=fract((pos.y+seconds*5.)*.044);
    intensity+=.013*exp(-wave*21.);
    vec3 light=vec3(.32,.615,1.)*intensity;
    if(collapsed)light*=exp(-u[5].z*2.7);
    else if(flightTotal()>0){
        float columns=floor(2.*PI*u[8].w*1.12+.5);
        float mesh=grid(vec2(angle*columns/(2.*PI),pos.y*1.12));
        for(int i=0;i<flightTotal();i++){
            vec4 hit=traffic[flightSlot(i)+2];
            float t=hit.w;
            if(t>.94)continue;
            float d=distance(pos,hit.xyz);
            float r=.44+17.*t;
            if(d>r+4.5)continue;
            float ripple=d-r+.72*(texel.g-.5)+.28*(texel.b-.5);
            float front=exp(-abs(ripple)*3.3);
            float after=exp(-abs(ripple+1.37)*1.72);
            float edge=exp(-abs(ripple+.55)*.61);
            float energy=exp(-t*2.86)*(1.-smoothstep(.59,.94,t))*(1.-smoothstep(2.,4.5,d-r));
            light+=vec3(.112,.501,1.)*energy*(front*1.34+.42*after+edge*(.23+1.09*mesh));
            light+=vec3(.72,.915,1.)*energy*(sq(front)*.42+exp(-d*.53)*1.32);
        }
    }
    // Short, tighter ripples distinguish rifle fire from a heavy ricochet.
    if(!collapsed && u[9].z>0.)for(int i=0;i<4;i++){
        vec4 mark=u[997+i];
        if(mark.w>.36)continue;
        float d=distance(pos,mark.xyz);
        float front=abs(d-.11-mark.w*9.3);
        float cells=grid(vec2(angle*(64./(2.*PI)),pos.y*1.12));
        float energy=exp(-mark.w*8.6);
        light+=vec3(.18,.65,1.)*energy*(exp(-front*7.2)*(1.12+cells)+exp(-d*1.9)*1.72);
        light+=vec3(1.,.32,.19)*exp(-d*4.86-mark.w*25.)*2.7;
    }
    // Apertures are cut at actual outgoing shell intersections. The
    // active rim follows the burst across the curved wall and seals shut.
    int portCount=collapsed?0:5+int(u[967].x);
    for(int i=0;i<portCount;i++){
        vec4 port=u[i<5?1004+i:972+(i-5)];
        if(port.w>.16)continue;
        vec3 delta=pos-port.xyz;
        float d2=dot(delta,delta);
        if(d2>4.)continue;
        float d=sqrt(d2);
        float open=1.-smoothstep(.032,.15,port.w);
        float radius=open*(.53+.07*texel.b);
        if(d<radius*.92)discard;
        float band=d-radius;
        float fade=1.-smoothstep(.09,.16,port.w);
        float ring=exp(-abs(band)*22.)+.38*exp(-abs(band)*6.);
        float wake=exp(-abs(band-.13-port.w*6.)*12.);
        float cells=grid(vec2(angle*96./(2.*PI),pos.y*3.35));
        light+=vec3(.22,.62,1.)*(ring*(.7+.51*cells)+.24*wake)*fade;
        light+=vec3(1.,.46,.2)*exp(-port.w*46.-band*3.)*.92;
    }
    // A depth-tested mask in alpha limits the quiet inner lens to the
    // battlefield behind the curtain. Nearby ground and armour stay clear.
    color=vec4(light*(1.-contact)+glow,innerSide>0.?1.:0.);
}
