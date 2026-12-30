// Flashes, hot spall and smoke come from each hole independently. The
// fragments and the rising plume share the ship frame until it breaks up.
out vec2 uv;
flat out vec4 glow;
flat out float seed;
flat out int style;
void puff(vec3 at,vec2 size,float angle){
    vec4 c=clipPoint(at);
    if(c.w<.14)return;
    c.xy+=rot(angle)*(uv*size)*focal*vec2(1./aspect,1.);
    gl_Position=c;
}
void streak(vec3 a,vec3 b,float width){
    vec4 A=clipPoint(a),B=clipPoint(b);
    if(min(A.w,B.w)<.10)return;
    vec2 d=(A.xy/A.w-B.xy/B.w)*viewport;
    vec2 side=vec2(-d.y,d.x)/max(.001,length(d));
    vec4 c=mix(A,B,uv.y*.5+.5);
    c.xy+=side*uv.x*max(width*focal,2.4*c.w/viewport.y)*vec2(1./aspect,1.);
    gl_Position=c;style=3;
}
// Draw the actual segment again inside the cabin, where an opaque
// surface would otherwise mask the outdoor tracer pass.
void passingRound(int id){
    int k=40+id/2*2;
    vec4 head=u[k];
    if(head.w==0.)return;
    vec3 a=u[k+1].xyz,b=head.xyz;
    a.y+=u[966].x-u[966].y;
    if(abs(b.x)>4. || b.z<60.3 || a.z>68.1 || abs(b.y-u[966].x-1.4)>4.)return;
    vec3 delta=b-a;
    if(delta.z>.001)a+=delta*sat((60.36-a.z)/delta.z);
    bool core=id%2==1;
    glow=vec4(core?vec3(3.3,1.52,.46):vec3(1.,.092,.014),0.);
    streak(a,b,core?.017:.061);
}
void main(){
    int k=gl_VertexID%6;
    uv=vec2((k==1||k==2||k==4)?1.:-1.,(k==2||k==4||k==5)?1.:-1.);
    gl_Position=vec4(0.,0.,2.,1.);glow=vec4(0.);style=0;seed=0.;
    int id=gl_VertexID/6;
    if(aboard){
        if(id<240){passingRound(id);return;}
        id-=240;
    }
    ivec2 record=ivec2(hulls[910+id/72].xy);
    int ship=record.x;
    int j=id%72;
    int slot=boreBase(ship)+1+record.y*2;
    vec4 entry=hulls[slot],vector=hulls[slot+1];
    float age=entry.w;
    vec3 at=entry.xyz;
    vec3 dir=vector.xyz;
    int part=int(vector.w);
    bool own=aboard && ship==6;
    float gate=own?hatch:hulls[600+ship].x;
    bool leaf=part==2 && at.z>4.17 && abs(at.x)<1.22 && at.y<2.4;
    if(leaf)at.x=at.x*(1.-gate*.49)+sign(at.x)*1.234*gate;
    vec3 up=vec3(0.,1.,0.);
    if(own){
        at=vec3(-at.x,at.y+u[966].x,64.5-at.z);
        dir.xz=-dir.xz;
    }else if(lostShip(ship)){
        int joint=jointSlot(ship,part);
        vec4 q=hulls[joint+1];
        at=hulls[joint].xyz+jointTurn(q,at-hulls[1+part].xyz);
        dir=jointTurn(q,dir);
    }else{
        at=shipPoint(ship,at);
        dir=shipTurn(ship,dir);
        up=shipTurn(ship,up);
    }
    bool inside=own || hulls[600+ship].w>.5;
    float dist=distance(eye,at);
    if(dist>81.)return;
    seed=float(slot*79+j)+.48;
    float h=hash(seed),q=hash(seed*1.07);
    vec3 source=at+dir*(inside?.24:-.26);
    vec3 jet=inside?dir:-dir;
    float flash=exp(-age*23.);
    float fade=1.-smoothstep(42.,81.,dist);
    // Spark at the real floor crossing, which can follow the entry by
    // several simulation ticks. The air jet lifts thin strands from the cut.
    if(own && j>=28 && j<43){
        vec4 cut=hulls[966+ship*8+record.y];
        if(cut.w<0.)return;
        vec3 floorHit=vec3(-cut.x,cut.y+u[966].x+.021,64.5-cut.z);
        float t=cut.w;
        if(j==28){
            glow=vec4(vec3(1.63,.454,.102)*exp(-t*26.),0.);
            puff(floorHit,vec2(.76),0.);return;
        }
        if(j<37){
            if(t>.46)return;
            vec3 v=vec3(cos(h*6.28),1.05+q*2.35,sin(h*6.28))*1.28;
            vec3 p=floorHit+v*t-vec3(0.,4.905*t*t,0.);
            if(p.y<floorHit.y)return;
            glow=vec4(vec3(1.58,.65,.128)*exp(-t*4.3),0.);
            streak(p,p-(v-vec3(0.,9.81*t,0.))*.016,.004);
            return;
        }
        t-=h*.76;
        if(t<0. || t>1.92)return;
        float drift=sin(3.26*t+seed);
        vec3 p=floorHit+vec3(.087*drift,t*(.51+.33*q),t*.24);
        float width=.072+.23*t;
        float opacity=.29*smoothstep(0.,.16,t)*(1.-smoothstep(.21,1.92,t));
        glow=vec4(vec3(.246,.232,.262)+vec3(.13,.027,.014)*warningPulse(),opacity);
        style=2;
        puff(p,vec2(width,width*1.56),drift*.51);
        return;
    }
    if(j==0){
        glow=vec4(vec3(2.,.69,.13)*fade*flash,0.);
        puff(source,vec2(1.48),0.);return;
    }
    if(j<43){
        // A brief fan of broken fasteners and incandescent steel.
        float t=age-h*.067;
        if(t<0. || t>.68)return;
        float a=q*6.283;
        vec3 side=normalize(cross(jet,abs(jet.y)>.96?vec3(1.,0.,0.):up));
        vec3 v=jet*(2.3+6.6*hash(seed*4.85))+
               (side*cos(a)+cross(side,jet)*sin(a))*(.51+4.4*hash(seed*5.31));
        vec3 p=source+v*t-4.905*up*t*t;
        if(inside){
            float height=entry.y+dot(p-at,up);
            if(height<.20 || height>2.66)return;
        }
        float heat=(.62+.97*h)*(1.-smoothstep(.06,.68,t));
        if(j<9){
            glow=vec4(vec3(.29,.146,.039)*heat*fade,0.);
            puff(p,vec2(.127),0.);
        }else{
            glow=vec4(vec3(1.97,.41+.68*h,.073)*heat*fade,0.);
            streak(p,p-(v-9.81*up*t)*(.006+.016*h),.004+.005*q);
        }
        return;
    }
    // A pressure puff pushes into the aisle. Smaller sustained wisps
    // decelerate, rise and spread beneath the ceiling as the vents clear.
    float delay=pow(h,1.67)*2.35;
    float t=age-delay;
    float life=1.34+.95*q;
    if(t<0. || t>=life)return;
    float u=t/life;
    float size=.116+(.38+.47*hash(2.83*seed))*sqrt(u);
    float push=(.41+1.6*hash(seed*3.13))*exp(-delay*.76)*(1.-exp(-t*4.1));
    float lift=t*(.49+.72*q);
    float swirl=sin(t*3.47+q*6.28);
    vec3 p=source+jet*push+vec3(swirl*.22,.0,t*.088);
    if(inside)lift=min(lift,2.48-entry.y-dot(p-at,up));
    p+=up*lift;
    float opacity=smoothstep(.0,.11,t)*sq(1.-u)*(.27+.17*q)*fade*(1.-.77*gate);
    vec3 c=vec3(.128,.15,.187);
    if(inside){
        c+=vec3(.125,.157,.194)*smoothstep(.15,1.1,t);
        c+=vec3(.22,.047,.013)*(.39+.61*warningPulse());
        if(own)c+=vec3(.064,.103,.155)*cabinPower();
    }
    c+=vec3(1.48,.46,.085)*exp(-age*7.7);
    glow=vec4(c,opacity);style=2;
    puff(p,vec2(size,size*(1.12+.32*q)),h*6.28+swirl*.5);
}
