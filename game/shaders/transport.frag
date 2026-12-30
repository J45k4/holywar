// The only sources inside the sealed ship are its overhead work lights,
// the red deployment circuit and their reflections in the deck plates.
in vec3 localPos;
in vec3 skinPos;
in vec3 worldPos;
in vec3 surfaceNormal;
in vec3 pigment;
flat in int kind;
flat in int kit;
flat in int group;
flat in int bay;
flat in int carrier;
uniform sampler2D font;
uniform int model;
out vec4 color;

float glyph(int ascii,vec2 p){
    int g=ascii-32+64;
    float width=30.;
    if(ascii==65)width=36.;
    if(ascii==76)width=27.;
    if(ascii==77)width=50.;
    vec2 uv=vec2(g%16,g/16)*64.+vec2(4.+width*.5,28.)+p*vec2(width,-43.);
    if(abs(p.x)>.53 || abs(p.y)>.56)return 0.;
    return textureLod(font,uv/vec2(1024.,512.),.55).r;
}
vec3 altimeter(){
    vec2 p=localPos.xy-vec2(0.,2.34);
    float digit=0.;
    float altitude=carrier<0?u[371].w:max(0.,traffic[1+2*carrier].y);
    if(p.x<-.307){
        float x=(p.x+.612)/.088;
        int c=x<1.?65:(x<2.?76:84);
        digit=glyph(c,vec2((x-clamp(floor(x),0.,2.)-.5)*1.32,p.y/.098));
    }else if(p.x>.456){
        digit=glyph(77,vec2((p.x-.538)/.111,p.y/.098));
    }else{
        float x=(p.x+.291)/.118;
        int slot=int(floor(x));
        if(slot>=0 && slot<6){
            int c=48+int(floor((altitude+.25)/pow(10.,float(5-slot))))%10;
            digit=glyph(c,vec2((fract(x)-.5)*1.08,p.y/.146));
        }
    }
    vec3 ink=mix(vec3(1.,.634,.305),vec3(.41,1.,.725),carrier<0?u[964].w:hulls[600+carrier].x);
    return vec3(.034,.048,.045)+ink*digit;
}
vec3 lamp(vec3 delta,vec3 n,vec3 v,vec3 base,vec3 light,float gloss,float polish){
    float d2=max(.015,dot(delta,delta));
    vec3 dir=delta*inversesqrt(d2);
    float incidence=sat(dot(n,dir));
    vec3 halfway=normalize(dir+v);
    float spec=pow(sat(dot(halfway,n)),gloss)*polish;
    float edge=pow(1.-sat(dot(v,n)),3.);
    return light*(base*(incidence+.063)+spec*(.28+edge)+edge*incidence*.14)/(.61+d2);
}
// World-space lighting for dismounted soldiers, exposed armour and the
// broken liner. Airborne and ground effects use the same storm as the hull.
vec3 fieldLight(vec3 n,vec3 v,float d,bool suit,bool wreck){
    vec2 uv=localPos.zy*vec2(.41,.72)+localPos.xy*.65;
    vec3 grain=texture(storm,uv*2.7).rgb;
    vec3 r=reflect(-v,normalize(n+(grain-.5)*.136));
    float edge=pow(1.-sat(dot(v,n)),3.);
    vec3 c=pigment*(.28+.28*sat(n.y)+.41*sat(dot(n,sun)))*(.71+.49*grain.g);
    c+=vec3(.133,.161,.189)*sat(r.y+.1)*(.51+.4*grain.b);
    c+=vec3(.148,.178,.211)*edge;
    if(suit){
        if(kind>=12)c=fieldSuit(kind,pigment,localPos,kit,n,v,d);
        c*=mix(.89,1.,hash(float(carrier*8+bay)));
        if(kind==10)c=vec3(.018,.035,.048)+vec3(.31,.44,.55)*(edge+.38*sat(r.y));
        if(kind==12)c=pigment;
        if(kind==6 && bay==0)c+=vec3(.31,.136,.01);
    }
    if(wreck){
        float age=hulls[hullSlot(carrier)+1].z;
        c*=.43+.32*grain.r;
        c+=vec3(1.,.245,.046)*exp(-age*.39)*(.065+.44*edge+.18*grain.b);
        if(kind==4 || kind==5)c*=.28;
    }
    if(blasting)c+=vec3(1.,.608,.29)*exp(-blastTime*4.5)*(1.-sat(n.y));
    if(calm>0.)return mist(worldPos,d,c);
    return mix(c,fogTint,mistAmount(worldPos,d)*.78);
}
void main(){
    vec3 n=normalize(surfaceNormal);
    vec3 p=worldPos;
    vec3 v=normalize(eye-p);
    float d=distance(eye,p);
    bool suit=model%3==1;
    bool fleet=carrier>=0;
    int ship=fleet?carrier:6;
    vec4 burn=vec4(0.,0.,0.,1.);
    if(!suit && boreCount(ship)>0){
        burn=boreFinish(ship,skinPos);
        if(burn.w<0.)discard;
    }
    float gate=hatch;
    float power=1.;
    vec3 signal=vec3(0.);
    float outside=0.;
    vec3 weather=vec3(0.);
    if(fleet){
        bool wreck=lostShip(carrier);
        gate=hulls[600+carrier].x;
        vec3 local=deckPoint(carrier,p);
        float phase=suit?hulls[608+8*carrier+bay].w:0.;
        bool exposed=suit && phase>=1. && phase<4.;
        outside=suit?smoothstep(3.83,5.48,local.z):0.;
        // Joint 4 is the ramp on the bulkhead and a boot on the soldier.
        bool exterior=!suit && (local.z>4.33 || group==4);
        if(wreck || exposed || exterior){
            color=vec4(fieldLight(n,v,d,suit,wreck && !suit)*burn.w+burn.rgb,1.);
            return;
        }
        if(outside>0.)weather=fieldLight(n,v,d,true,false);
        // Return to aisle coordinates for the local lamps and soft shadows.
        p=local*vec3(-1.,1.,-1.)+vec3(0.,0.,64.5);
        v=shipVector(carrier,v)*vec3(-1.,1.,-1.);
        n=shipVector(carrier,n)*vec3(-1.,1.,-1.);
        power=.76-.55*exp(-hulls[hullSlot(carrier)].w*6.);
        signal=mix(vec3(1.,.135,.038),vec3(.14,.79,.43),gate);
    }else{
        p.y-=u[966].x;
        power=cabinPower();signal=baySignal();
    }
    vec3 ice=vec3(.57,.831,1.0)*power;
    if(kind==9){color=vec4(altimeter(),1.);return;}
    if(kind==4){
        vec3 emitter=vec3(.70,.877,1.)*power;
        if(p.y<.59)emitter*=.49;
        color=vec4(emitter,1.);return;
    }
    if(kind==5){color=vec4(signal*1.35+.056,1.);return;}
    if(kind==12){color=vec4(pigment*.89,1.);return;}
    vec3 q=localPos;
    vec2 uv=q.xz+q.yy*vec2(.31,1.3)+q.zy*vec2(.67,-.29);
    vec4 ripple=texture(mud,uv*vec2(.61,.47));
    vec4 stain=texture(storm,uv*vec2(.38,1.47));
    vec4 grain=texture(storm,uv*vec2(2.83,6.32));
    float iris=0.;
    vec3 base=pigment;
    if(suit && kind>=13)base=uniformDye(kind,pigment,q,kit,d,iris);
    float wear=smoothstep(.57,.78,ripple.a)*smoothstep(.41,.69,stain.r);
    float rough=.05;
    float gloss=58.;
    float polish=.68;
    if(kind==16 || kind==18){
        gloss=41.;polish=.091;rough=.035;wear=0.;
    }
    if(kind==2 || kind==3 || kind==15 || kind==17){
        rough=.147;
        gloss=18.;
        polish=.164;
        if(kind==2)base*=.74+.39*grain.b;
    }
    if(kind==6 || kind==8 || kind==11){
        if(kind==8)base=mix(vec3(.073),base,step(.52,fract((q.y+q.x*.64)*6.)));
        if(kind==11){
            vec2 uv=(q.xy-vec2(sign(q.x)*.514,1.375))/vec2(.423,.625);
            float ink=glyph(q.x<0.?48:(fleet?49+carrier:55),uv);
            base=mix(base,vec3(.852,.822,.743),ink*(.86-.75*wear));
        }
        base*=.88-.39*wear;
        polish=.35;
    }
    if(kind==7){
        // Raised, staggered diamond tread on the floor of the aisle.
        vec2 tread=rot(.7854)*p.xz*15.;
        vec2 f=abs(fract(tread)-.5);
        float bump=1.-smoothstep(.02,.07,abs(f.x-.26)*.46+abs(f.y-.25)*.21);
        base*=.77+.22*bump;
        n=normalize(n+vec3(.0,bump*.16,bump*.14));
        gloss=45.;polish=.54;rough=.127;
    }
    if(kind==10 || kind==20){gloss=118.;polish=1.77;rough=.012;}
    if(suit){
        base*=vec3(.96,1.,1.02)*(.90+.20*hash(float(bay)*1.9));
        if(kind==6 && bay==4)base=vec3(.915,.54,.145);
        // Torso shading under the chin, knees and equipment.
        if(group==0)base*=.72+.28*smoothstep(-.21,.04,q.y);
        if(group==1)base*=.7+.3*smoothstep(-.08,.015,q.y);
    }
    base=base*(.68+.37*stain.r+.26*grain.b)+wear*.12;
    n=normalize(n+rough*(vec3(grain.rg,ripple.g)-.5));
    float rim=1.-sat(dot(n,v));
    vec3 c=base*vec3(.129,.153,.189)*(.84+n.y*.26);
    // Always blend the nearest pair of overhead luminaires. Move the
    // red keys to the sidewall housings, just behind each row of helmets.
    float station=floor((p.z-60.355)/1.30)*1.30+60.355;
    for(int k=0;k<2;k++){
        vec3 delta=vec3(0.,2.596,station+float(k)*1.30)-p;
        c+=lamp(delta,n,v,base,ice*1.28,gloss,polish);
    }
    float side=p.x<0.?-1.:1.;
    vec3 wall=vec3(1.40*side,2.023,station+.653);
    float hit=!fleet && u[965].y==side?hullHit:0.;
    vec3 alarm=signal*(1.46+sq(hit)*1.7);
    c+=lamp(wall-p,n,v,base,alarm,gloss,polish);
    c+=lamp(vec3(-wall.x,wall.y,wall.z)-p,n,v,base,signal*.72,gloss,polish);
    if(hit>.05){
        vec3 conduit=vec3(side*1.16,2.411,u[965].w);
        c+=lamp(conduit-p,n,v,base,vec3(2.8,1.21,.38)*sq(hit),gloss,polish);
    }
    vec3 spill=vec3(.68,.823,.972);
    vec3 opening=vec3(0.,1.62,60.125)-p;
    c+=lamp(opening,n,v,base,spill*(.51+(fleet?3.4:9.)*gate),gloss,polish);
    float rimLight=sq(rim)*(.3+.7*sat(n.y+.57));
    c+=rimLight*(.054*ice+signal*.112);
    if(suit){
        // Catch a long thin practical light in the curved face shield.
        if(kind==10 || kind==20){
            float scan=exp(-abs(q.y+.021+.016*q.x)*390.);
            c+=ice*(scan*.37+.098)+signal*(.16+.38*rim);
        }
        if(kind==16 || kind==18)c+=base*.28*power+vec3(.011,.109,.412)*iris;
        c*=.58+.42*smoothstep(.18,.912,p.y);
        c+=lamp(vec3(side*1.3,.29,wall.z)-p,n,v,base,ice*.49,gloss,polish);
    }else{
        float ao=1.-.44*smoothstep(1.29,1.72,abs(p.x));
        if(p.y<.6){
            // Soft patches under the boots and light streaks on the deck.
            vec2 shade;
            float closest=2.;
            for(int i=0;i<8;i++){
                if(fleet){
                    vec4 actor=hulls[608+8*carrier+i];
                    if(actor.w>0. && actor.w<4.)continue;
                    shade=p.xz+deckPoint(carrier,actor.xyz).xz-vec2(0.,64.5);
                }else shade=p.xz-u[956+i].xz;
                closest=min(closest,dot(shade,shade));
            }
            ao*=1.-.9*exp(-closest*7.9);
            float smear=exp(-sq(p.x)*6.)*smoothstep(.04,.77,ripple.g);
            c+=ice*smear*.127+signal*.11*exp(-sq(abs(p.x)-.71)*13.);
        }
        c*=ao;
    }
    if(!fleet && boreCount(6)>0){
        // The last strike lights the aisle and equipment around the hole.
        int last=boreBase(6)+2*boreCount(6)-1;
        vec4 entry=hulls[last];
        vec3 flash=entry.xyz*vec3(-1.,1.,-1.)+vec3(0.,0.,64.5);
        flash.z+=.43;
        c+=lamp(flash-p,n,v,base,vec3(11.,5.2,1.9)*exp(-entry.w*24.),gloss,polish);
    }
    c=c*burn.w+burn.rgb;
    if(fleet && hulls[600+carrier].w<.5){
        c=mix(c*.87,fogTint,.51*mistAmount(worldPos,d));
        color=vec4(mix(c,weather,outside),1.);
        return;
    }
    // A little suspended haze gives depth while leaving the near blacks intact.
    float haze=1.-exp(-d*(.046+gate*.084));
    vec3 fog=mix(vec3(.148,.173,.206),vec3(.492,.563,.641),gate*.82);
    fog+=signal*.052;
    // Spare alpha stores logarithmic eye depth for local contact shading.
    float depth=log2(1.+1./gl_FragCoord.w)*.286;
    color=vec4(mix(mix(c,fog,haze),weather,outside),depth);
}
