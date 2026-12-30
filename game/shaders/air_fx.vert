// Billboard smoke and camera-facing strips follow the actual simulation
// history. All times are in game seconds, including the pause and the ramp.
out vec2 uv;
flat out vec4 glow;
flat out float seed;
flat out int style;
const vec3 jetBlue=vec3(.236,.541,1.);
const vec3 gold=vec3(1.,.51,.142);
void sprite(vec3 p,vec2 size,float a){
    vec4 c=clipPoint(p);
    if(c.w<.18)return;
    c.xy+=rot(a)*(uv*size)*focal*vec2(1./aspect,1.);
    gl_Position=c;
}
void strip(vec3 a,vec3 b,float ra,float rb){
    vec4 A=clipPoint(a),B=clipPoint(b);
    if(min(A.w,B.w)<.14)return;
    vec2 axis=(A.xy/A.w-B.xy/B.w)*viewport;
    vec2 side=vec2(-axis.y,axis.x)/max(.001,length(axis));
    float t=.5+.5*uv.y;
    vec4 c=mix(A,B,t);
    c.xy+=side*uv.x*max(c.w*1.52/viewport.y,mix(ra,rb,t)*focal)*vec2(1./aspect,1.);
    gl_Position=c;
}
void landing(int i,int j){
    vec4 ship=traffic[1+2*i];
    float d=distance(ship.xyz,eye);
    if(d>148. || ship.y>105.)return;
    float power=ship.w;
    float fade=(1.-smoothstep(66.,128.,d))*exp(-d*.0054);
    float h=hash(seed+24.);
    float side=j%2==0?1.:-1.;
    if(j<12){
        if(power<.01)return;
        float z=j%4<2? -1.98:1.98;
        vec3 p=shipPoint(i,vec3(side*5.36,.584,z));
        vec3 axis=shipTurn(i,vec3(0.,-1.,.035));
        float w=power*(.94+.08*cos(seconds*72.+float(j)));
        vec3 tint=jetBlue*(w*fade);
        if(j<4){
            glow=vec4(tint*1.68,0.);
            sprite(p+axis*.29,vec2(3.12),0.);
        }else if(j<8){
            style=1;glow=vec4(tint*1.43,0.);
            strip(p,p+axis*(2.5+2.9*w),.83,.42);
        }else{
            style=4;glow=vec4(tint*.37,0.);
            strip(p,p+axis*(4.7+6.6*w),1.04,2.24);
        }
        return;
    }
    if(j<14){
        vec3 p=shipPoint(i,vec3(side*5.36,2.663,4.33));
        glow=vec4(jetBlue*power*fade*.91,0.);
        sprite(p,vec2(2.94),0.);return;
    }
    if(j<20){
        int unit=(j-14)%3;
        vec3 at=unit==0?vec3(0.,.61,-7.12):vec3(unit==1?5.36:-5.36,1.79,-3.78);
        vec3 p=shipPoint(i,at);
        vec3 aim=shipTurn(i,normalize(vec3(-.016*at.x,-.77,-1.)));
        float facing=sat(dot(normalize(eye-p),aim));
        glow=vec4(vec3(1.,.835,.591)*(.34+.68*power)*fade,0.);
        if(j<17){
            glow*=.74+1.3*facing;
            sprite(p,vec2(1.69),0.);
        }else{
            style=4;
            glow*=.14+.24*facing;
            strip(p,p+aim*(13.+9.*power),.48,2.09);
        }
        return;
    }
    if(j<25){
        vec3 p=j==24?vec3(0.,4.57,1.56):vec3(side*8.19,3.051,j<22?.61:2.7);
        glow=vec4(vec3(1.,.074,.015)*(.54+shipFlash(i)*2.1)*fade,0.);
        sprite(shipPoint(i,p),vec2(1.491),0.);return;
    }
    if(ship.y>10.||power<.03)return;
    // The four columns of downward exhaust spread along the wet ground.
    float slow=power*(1.-smoothstep(1.,10.,ship.y));
    float a=seed*2.39+seconds*.88;
    float t=fract(seconds*(.58+.47*h)+hash(seed*4.77));
    vec3 hub=shipPoint(i,vec3(side*5.36,0.,j%4<2?-1.98:1.98));
    vec3 p=hub+vec3(cos(a),0.,sin(a))*(.62+7.61*t);
    p.y=groundAt(p.xz)+(.17+.16*h+1.42*t*t);
    // Jet wash spreads around the shell. Its billboards are large
    // enough to leak across a wall when seen from inside a closed bay.
    vec3 local=deckPoint(i,p);
    if(abs(local.x)<2.17 && local.z> -3.81 && local.z<4.2)return;
    if(hulls[600+i].w>.5 && (hulls[600+i].x==0. || local.z<4.2))return;
    if(j<66){
        style=2;
        float alpha=fade*slow*(.39+.22*h)*sin(t*PI);
        glow=vec4(mix(vec3(.718,.759,.809),vec3(.392,.343,.315),t),alpha);
        sprite(p,vec2(1.32+t*3.48,.65+1.74*t),h*.6-.3);
    }else{
        style=3;glow=vec4(vec3(.591,.653,.78)*slow*fade*.52*(1.-t),0.);
        p.y=.12+sin(PI*t)*1.46*h;
        strip(p,p-vec3(cos(a),.21,sin(a))*.46,.031,.009);
    }
}
// The history is newest first. A negative age ends a partially filled trail.
vec3 drift(vec4 p,float h){
    float t=p.w;
    return p.xyz+vec3(.69*t+.094*sin(p.z*1.74)*t,
       (.63+.22*sin(p.x*1.14+h))*t,.22*t+.10*t*sin(p.y+h));
}
void trail(int m,int j,vec4 tip,vec4 contact){
    int point=j%32;
    vec4 p=traffic[m+4+point];
    if(p.w<0. || p.w>1.49)return;
    float t=p.w;
    float d=distance(p.xyz,eye);
    float fade=(1.-smoothstep(.24,1.49,t))*(1.-smoothstep(86.,155.,d));
    bool spent=t<contact.w && contact.w<100.;
    float w=((spent?.11:.14)+.46*t)*(traffic[m+36].w>=8.?.67:1.);
    vec3 tint=spent?mix(vec3(.245,.224,.205),vec3(.695,.58,.47),exp(-t*3.1)):vec3(.919,.887,.826);
    tint=mix(tint,fogTint,1.-exp(-d*.006));
    vec3 a=drift(p,0.);
    if(j<32){
        vec4 newer=vec4(tip.xyz,0.);
        if(point!=0)newer=traffic[m+3+point];
        vec3 b=drift(newer,0.);
        if(length(a-b)<.016 || (point==0 && tip.w>2.5))return;
        style=5;
        glow=vec4(tint,(spent?.52:.64)*fade);
        strip(a,b,w,max(.095,w-.023));
    }else{
        // A sample moves through the ring every two ticks. Anchor the
        // shape of each little cloud to its birth position, not its index.
        seed=hash2(p.xz+p.y*.23)*18.5;
        float h=hash(seed*1.48);
        style=2;
        glow=vec4(tint,(.36+.18*h)*fade);
        sprite(a+vec3(.08,h-.5,.07)*(t+.1),vec2(w*2.75+h*.28),h*5.+t*.34);
    }
}
void flying(int j,vec4 tip,vec4 speed,vec4 nozzle,float size){
    if(tip.w>2.5)return;
    vec3 axis=normalize(tip.w>1.5?nozzle.xyz:speed.xyz);
    vec3 p=tip.xyz;
    bool spent=tip.w>1.5;
    float h=hash(seed+15.);
    float heat=spent?.12+1.23*nozzle.w:1.;
    float d=distance(p,eye);
    float fade=exp(-d*.0035)*sqrt(size);
    vec3 rear=p-axis*(1.75*size);
    vec3 tint=spent?vec3(1.,.284,.037):gold;
    if(j==64){
        glow=vec4(tint*fade*heat*1.38,0.);
        sprite(rear,vec2(spent?1.12+1.78*nozzle.w:2.55)*size,0.);
    }else if(j==65){
        style=1;glow=vec4(tint*fade*heat*3.63,0.);
        strip(rear,rear-axis*(spent?.42+2.98*nozzle.w:3.21+.53*sin(seconds*74.))*size,.24*size,.052*size);
    }else if(j==66){
        style=3;glow=vec4(vec3(1.,.93,.74)*fade*1.61,0.);
        strip(p-axis*.27,rear-axis*.35,.059,.096);
    }else if(j==67){
        glow=vec4((spent?jetBlue:gold)*fade*.71,0.);
        sprite(p-axis*.34,vec2(1.06),0.);
    }else{
        float t=fract(seconds*3.21+h);
        float a=seed*41.;
        vec3 off=vec3(cos(a),sin(a),h-.5);
        vec3 b=rear+off*t*(spent?1.4:.42)-axis*t*(spent?5.1:4.15);
        style=3;
        glow=vec4((spent && h<.38?jetBlue:gold)*fade*(1.-t)*1.88,0.);
        strip(b,b-axis*(.13+h*.56),.032,.014);
    }
}
void deflection(int j,vec4 hit,vec3 normal){
    float t=hit.w;
    if(t>.77)return;
    float h=hash(seed*7.9);
    vec3 c=vec3(.168,.568,1.);
    if(j<3){
        if(j==0){
            glow=vec4(c*exp(-t*7.)*1.18,0.);
            sprite(hit.xyz+normal*.09,vec2(8.9+5.*t),0.);
        }else if(j==1){
            glow=vec4(vec3(.71,.91,1.)*exp(-t*13.)*2.35,0.);
            sprite(hit.xyz+normal*.19,vec2(2.4+3.*t),0.);
        }else{
            glow=vec4(c*exp(-t*13.)*1.34,0.);
            sprite(hit.xyz,vec2(10.61,.36),0.);
        }
        return;
    }
    float a=seed*2.39;
    vec3 tangent=normalize(cross(normal,abs(normal.y)<.9?vec3(0.,1.,0.):vec3(1.,0.,0.)));
    vec3 dir=tangent*cos(a)+cross(normal,tangent)*sin(a);
    vec3 v=dir*(4.1+21.4*h)+normal*(2.+12.*hash(seed*3.37));
    vec3 p=hit.xyz+v*(1.-exp(-t*2.9))*.345-vec3(0.,5.2*t*t,0.);
    style=3;
    glow=vec4(mix(c,vec3(.67,.931,1.),h)*exp(-t*4.)*1.76,0.);
    strip(p,p-(v*exp(-t*2.9)-vec3(0.,10.4*t,0.))*.033,.065,.016);
}
void explosion(int j,vec3 at,float t){
    if(t>1.92)return;
    float h=hash(seed+.98);
    float a=seed*2.39;
    float q=hash(seed*8.41);
    vec3 base=at+vec3(0.,.58,0.);
    vec3 f=vec3(cos(a),0.,sin(a));
    float fade=1.-smoothstep(84.,143.,distance(at,eye));
    if(j<22){
        // A dirty column climbs through the sparks and blows downwind.
        style=2;
        float life=t-q*.21;
        if(life<0.)return;
        vec3 p=base+f*(.36+1.9*h+life*1.34)+vec3(1.39*life,(1.9+4.4*q)*life,0.);
        float r=.45+1.35*h+life*2.05;
        vec3 smoke=mix(vec3(.145,.126,.112),fogTint,smoothstep(.12,2.32,life)*.81);
        glow=vec4(smoke+hot*exp(-life*6.)*.87,fade*(1.-smoothstep(.63,1.92,life))*.79);
        sprite(p,vec2(r,r*1.22),h*3.+t*.44);
    }else if(j<43){
        if(t>.64)return;
        style=6;
        float phase=sqrt(t);
        vec3 p=base+f*(.23+phase*(.8+3.45*q))+vec3(0.,(.58+6.6*h)*phase,0.);
        float r=.57+1.53*phase+q;
        glow=vec4(vec3(1.,.331,.059)*(1.32-.28*t),fade*(1.-smoothstep(.06,.46+.17*q,t)));
        sprite(p,vec2(r,r*(.9+.3*h)),h*5.7+t*.74);
    }else if(j==43){
        if(t>.85)return;
        glow=vec4(gold*exp(-t*7.2)*fade*2.14,0.);
        sprite(base+vec3(0.,t*4.,0.),vec2(9.2+7.7*t),0.);
    }else{
        float life=t-h*.056;
        if(life<=0.||life>.84)return;
        vec3 v=f*(5.+17.*h)+vec3(0.,3.8+21.*q,0.);
        vec3 p=base+v*(1.-exp(-life*2.))*.5-vec3(0.,7.5*life*life,0.);
        if(p.y<0.)return;
        style=3;
        glow=vec4(mix(gold,vec3(1.,.82,.437),h)*fade*exp(-life*3.2)*2.8,0.);
        strip(p,p-(v*exp(-life*2.)-vec3(0.,15.*life,0.))*.031,.058,.009);
    }
}
// This flash and the drifting puff stay at the tube, even after recoil
// or a hit that knocks the shooter down. The moving motor has its own jet.
void backblast(int j,float t,vec4 source,vec3 speed){
    if(source.w<8. || t>1.3)return;
    vec3 axis=normalize(speed);
    vec3 rear=source.xyz-1.56*axis;
    float h=hash(seed+2.7),q=hash(seed*9.24);
    float flash=exp(-t*29.);
    if(j==0){
        glow=vec4(vec3(1.,.51,.19)*flash*1.3,0.);
        sprite(rear,vec2(1.33),0.);
    }else if(j==1){
        style=1;glow=vec4(vec3(1.,.53,.2)*flash*2.7,0.);
        strip(rear,rear-axis*(1.37+3.*t),.106,.54);
    }else if(j<11){
        if(t>.29)return;
        style=3;
        vec3 v=vec3(h-.5,q-.5,.2)*5.-axis*(7.+q*10.);
        vec3 p=rear+v*t-vec3(0.,t*t*6.,0.);
        glow=vec4(gold*(1.-t/.29)*.93,0.);
        strip(p,p-v*.018,.021,.005);
    }else{
        float life=t-q*.067;
        if(life<0.)return;
        float a=seed*2.39;
        float push=(1.-exp(-life*6.))*(.32+2.37*h);
        vec3 p=rear-axis*push+vec3(cos(a),0.,sin(a))*push*.34;
        p.y=max(p.y,groundAt(p.xz)+.14)+life*(.38+q*.86);
        p.x+=life*.91;
        style=2;
        vec3 dust=mix(vec3(.64,.62,.59),vec3(.29,.25,.24),h*.78);
        glow=vec4(dust+gold*flash, .57*(1.-smoothstep(.15,1.25,life)));
        sprite(p,vec2(.148+.54*h+life*.86),a+t*.6);
    }
}
// Dirty propellant smoke and glowing debris. The fireball stays at the
// impact while the two burning sections leave separate trails in the wind.
void rupture(int i,int j){
    int slot=hullSlot(i);
    vec4 scar=hulls[slot],state=hulls[slot+1];
    if(state.x<=0.)return;
    seed=float(i*313+j)+.76;
    float h=hash(seed),q=hash(37.51+seed);
    float a=seed*2.39996;
    vec3 outwards=vec3(cos(a),2.*q-1.,sin(a));
    float t=scar.w;
    if(state.x<1.){
        if(t>.39||j>39)return;
        if(j==0){
            glow=vec4(vec3(1.,.51,.19)*exp(-t*14.)*3.,0.);
            sprite(scar.xyz,vec2(4.6),0.);return;
        }
        vec3 v=outwards*(8.+31.*h);
        vec3 p=scar.xyz+v*(1.-exp(-4.*t))*.25;
        style=3;glow=vec4(vec3(1.,.493,.114)*exp(-t*6.8),0.);
        strip(p,p-v*.021,.064,.013);return;
    }
    if(j<104){
        if(t<1.94)explosion(j,scar.xyz,t);
        return;
    }
    if(t>25.)return;
    int side=(j-104)%2;
    int joint=side==0?0:max(1,int(state.y+.5));
    int part=jointSlot(i,joint);
    vec4 origin=hulls[part];
    float fade=(1.-smoothstep(80.,160.,distance(eye,origin.xyz)))*(1.-smoothstep(12.,24.,t));
    if(fade<.003)return;
    if(j<152){
        int n=(j-104)/2;
        vec4 v=hulls[slot+35+24*side+n];
        if(v.w<0.)return;
        // Anchor the noise to the birth time of the smoke sample.
        seed=floor((seconds-v.w)*60.+.5)+float(i+side)*136.77;
        h=hash(seed);q=hash(seed+19.);
        vec3 p=v.xyz+vec3(2.6+1.04*h,3.8+1.6*q,.5+q)*v.w;
        p+=vec3(sin(seed),.73,cos(seed))*(.6+.94*v.w);
        float r=.95+v.w*1.95+h*.94;
        style=2;
        vec3 ash=mix(vec3(.067,.061,.061),fogTint,.11+.32*v.w+.1*h);
        ash+=vec3(1.,.259,.034)*exp(-v.w*5.)*(.6+.4*q);
        glow=vec4(ash,fade*(1.-smoothstep(.88,1.98,v.w))*.94);
        sprite(p,vec2(r,r*1.12),q*6.+v.w*.54);return;
    }
    if(j<174){
        if(t<.04)return;
        float age=fract(t*1.7+h);
        vec3 p=origin.xyz+outwards*.87+vec3(.42,1.86,.18)*age;
        p.y=max(p.y,groundAt(p.xz)+.21);
        vec3 tint=mix(vec3(1.,.63,.18),vec3(.59,.069,.004),age);
        float r=(.43+.75*q)*(.64+.36*sin(age*PI));
        style=6;
        glow=vec4(tint,fade*(1.-age)*.92);
        sprite(p,vec2(r,r*1.52),h*6.28+.58*t);return;
    }
    // A streak of hot fragments leaves the actual travelling metal.
    int n=(j-174)%11;
    part=jointSlot(i,n);origin=hulls[part];
    float life=fract(t*1.78+q);
    float heat=max(exp(-t*.74),exp(-max(0.,origin.w)*5.));
    if(heat<.03)return;
    vec3 p=origin.xyz+outwards*(.34+life*1.64);
    vec3 v=hulls[part+2].xyz;
    style=3;
    glow=vec4(vec3(1.,.385,.062)*fade*heat*(1.-life),0.);
    strip(p,p-v*.036+outwards*.241,.056,.018);
}
void main(){
    int k=gl_VertexID%6;
    uv=vec2((k==1||k==2||k==4)?1.:-1.,(k==2||k==4||k==5)?1.:-1.);
    int id=gl_VertexID/6;
    gl_Position=vec4(0.,0.,2.,1.);glow=vec4(0.);style=0;
    seed=float(id)+.28;
    if(id<288*shipTotal()){
        int i=id/288,j=id%288;
        if(j<96){if(!lostShip(i))landing(i,j);}
        else rupture(i,j-96);
        return;
    }
    id-=288*shipTotal();
    int m=flightSlot(id/288);int j=id%288;
    vec4 tip=traffic[m],speed=traffic[m+1],hit=traffic[m+2],soil=traffic[m+3];
    seed=float(j)+floor((seconds-speed.w)*60.+.5)*.783;
    if(j<64)trail(m,j,tip,hit);
    else if(j<84)flying(j,tip,speed,traffic[m+38],traffic[m+36].w>=8.?.45:1.);
    else if(j<133)deflection(j-84,hit,soil.xyz);
    else if(j>=256)backblast(j-256,speed.w,traffic[m+36],traffic[m+37].xyz);
    else if(tip.w>2.5)explosion(j-133,tip.xyz,soil.w);
}
