// Screen-aligned splashes, tracers, and light scattered in the rain. The
// endpoints are actual world positions so opaque geometry occludes the effects.
out vec2 uv;
flat out int style;
flat out vec3 glow;
vec2 corner;

void blob(vec3 p,float radius,vec3 rgb,int shape){
    vec4 c=clipPoint(p);
    if(c.w<.04 || radius<=0.)return;
    c.z-=.000036*c.w;
    c.xy+=corner*radius*focal*vec2(1./aspect,1.);
    gl_Position=c;
    glow=rgb;
    style=shape;
    uv=corner;
}
void streak(vec3 a,vec3 b,float width,vec3 rgb,int shape){
    vec4 ca=clipPoint(a),cb=clipPoint(b);
    // Keep the visible part of a near miss as the head crosses the eye.
    if(ca.w<.07 && cb.w<.07)return;
    if(ca.w<.07)ca=mix(ca,cb,(.07-ca.w)/(cb.w-ca.w));
    if(cb.w<.07)cb=mix(cb,ca,(.07-cb.w)/(ca.w-cb.w));
    vec2 delta=(cb.xy/cb.w-ca.xy/ca.w)*viewport;
    vec2 tangent=delta/max(.0001,length(delta));
    vec2 side=vec2(-tangent.y,tangent.x);
    vec4 c=mix(ca,cb,corner.x*.5+.5);
    c.xy+=side*corner.y*max(width*focal,2.1*c.w/viewport.y)*vec2(1./aspect,1.);
    c.z-=.000008*c.w;
    gl_Position=c;
    glow=rgb;
    style=shape;
    uv=corner;
}
void fleck(vec3 p,float t,float k,float size,vec3 rgb) {
    float a=hash(k)*6.283;
    float spread=hash(k*4.)*.83;
    float h=hash(k*1.3);
    vec3 speed=vec3(cos(a)*spread,h+.07,sin(a)*spread)*size;
    vec3 start=p+speed*t;
    start.y-=t*t*size*.85;
    if(start.y< -2.4)return;
    streak(start,start+vec3(speed.x,speed.y-t*1.7*size,speed.z)*.061,
           size*.006,rgb*max(0.,1.-t)*(.4+h),1);
}
// Short-lived sparks originate at the precise armor contact.
void armorStrike(vec4 unitPose,int spark,float seed){
    float t=-1.-unitPose.w;
    if(t>.31)return;
    vec3 p=unitPose.xyz;
    vec3 metal=vec3(1.,.61,.28);
    if(spark==0)blob(p,.83+t*2.,metal*2.7*exp(-23.*t),2);
    else{
        vec3 v=vec3(hash(seed*6.),hash(seed*4.)+.24,hash(seed*11.))-.5;
        v*=6.+5.*hash(seed);
        vec3 start=p+v*t-vec3(0.,4.905*t*t,0.);
        if(start.y<groundAt(start.xz))return;
        vec3 tail=start-(v-vec3(0.,9.81*t,0.))*.019;
        streak(tail,start,.008,metal*(.57+hash(seed))*exp(-8.*t),1);
    }
}
void main() {
    int k=gl_VertexID%6;
    corner=vec2((k==1||k==2||k==4)?1.:-1.,(k==2||k==4||k==5)?1.:-1.);
    gl_Position=vec4(0.,0.,2.,1.);
    style=0;glow=vec3(0.);uv=vec2(0.);
    int j=(gl_VertexID/6);
    int blastStart=5+24*12+175*5+40+66*teamSize+12*wreckCount;
    if(j>=blastStart){
        // A second fan vents from the roof as the pressure front exits.
        // Keep both seeds stable as the hull inserts its own sparks.
        int index=j-blastStart;
        if(index<14){
            int slot=1009+(index/2)*2;
            vec4 head=u[slot];
            vec3 tail=u[slot+1].xyz;
            if(head.w==0. || head.w==1.)return;
            float age=max(0.,head.w-2.);
            vec3 spark=vec3(1.,.68,.37)*exp(-age*.082);
            if(index%2==0)streak(tail,head.xyz,.037,spark*1.56,1);
            else blob(head.xyz,.34,spark*1.3,0);
            return;
        }
        index-=14;
        int contacts=int(hulls[727].y)*24;
        if(index<contacts){
            vec4 site=hulls[735+index/24];
            // Keep each pattern tied to its source as older events expire.
            float key=float(index%24)+dot(site.xz,vec2(1.37,2.1));
            if(site.w<0.)armorStrike(site,index%24,key);
            else fleck(site.xyz,site.w*2.35,key,1.33+hash(key)*.76,vec3(.39,.349,.32));
            return;
        }
        index-=contacts;
        bool upper=index>=156;
        float seed=float(index)+.364;
        float t=(upper?timeSinceRupture(u[8].y):blastTime)-hash(seed*4.77)*(upper?.24:.115);
        if(t<=0.)return;
        float angle=hash(seed)*6.283;
        float radius=3.+hash(seed*.341)*(upper?30.:14.);
        float speed=upper?38.+69.*hash(seed*4.03):24.+61.*hash(seed*4.03);
        vec2 side=vec2(cos(angle),sin(angle))*radius;
        if(!upper)side-=(chargePos.xz-spire.xz)*3.;
        vec3 velocity=vec3(side.x,speed,side.y);
        float drag=upper?.96:1.52;
        float travel=(1.-exp(-t*drag))/drag;
        vec3 start=upper?spire+vec3(0.,u[8].y,0.):chargePos;
        vec3 p=start+velocity*travel-vec3(0.,9.81/drag*(t-travel),0.);
        velocity=velocity*exp(-t*drag)-vec3(0.,9.81*travel,0.);
        vec3 spark=mix(vec3(1.,.15,.036),vec3(1.,.74,.34),hash(seed*2.7));
        float energy=upper?3.5*exp(-t*1.94):2.1*exp(-t*2.76);
        streak(p-velocity*(upper?.037:.022),p,.015+.027*hash(seed*3.1),spark*energy,1);
        return;
    }
    if(j==0){
        if(u[7].w<=0.)return;
        blob(u[7].xyz+vec3(0.,.0,.13),1.5,vec3(1.,.147,.06)*(.77+.21*cos(seconds*4.)),0);
        return;
    }
    if(j<5){
        if(fuseSeconds>0.){
            float blink=exp(-fract(-fuseSeconds*(fuseSeconds<1.6?4.:1.))*5.);
            if(j==1)blob(chargePos+vec3(0.,.22,0.),.42,hot*(blink+.23),0);
            if(j==2)blob(chargePos+vec3(0.,.45,0.),.99,hot*.17*blink,2);
        }else if(blasting && blastTime<1.6){
            float t=blastTime;
            vec3 bottom=chargePos+vec3(0.,.28,0.);
            vec3 top=spire;
            vec3 front=mix(chargePos,top,sat(t/u[369].x));
            front.y=plumeTop;
            vec3 bright=vec3(1.,.72,.38);
            if(j==1)blob(bottom,9.+t*18.,bright*4.3*exp(-t*5.7),2);
            if(j==2){
                float roof=u[8].x+u[8].y;
                // The gas column rises from the case at 132 m/s.
                float breakout=t-(roof-chargePos.y-1.)/132.;
                float vent=smoothstep(roof,roof+24.,plumeTop)*(1.-smoothstep(.22,.74,breakout));
                front.y-=10.*vent;
                blob(front,7.+min(10.,t*45.)+3.8*u[8].z*vent,bright*3.6*exp(-t*4.)+hot*.88*vent,2);
            }
            if(j==3 && collapsed)blob(top,18.+t*12.,hot*2.14*exp(-ruptureTime*4.2),2);
            if(j==4)blob(mix(bottom,front,.4),17.+t*14.,hot*1.52*exp(-t*3.45),2);
        }
        return;
    }
    j-=5;
    if(j<24*12){
        if(!collapsed)return;
        int index=j/12;
        float age=u[972+index].w;
        vec3 p=u[972+index].xyz;
        float power=impactPower(index);
        if(power<.01 || age>.88)return;
        float key=float(j)+115.;
        if(j%12==0)blob(p+vec3(0.,.55,0.),3.8*power,hot*power*.58*exp(-age*9.),2);
        else fleck(p,age*(1.15+hash(key*.67)),key,(5.+hash(key*3.)*4.)*power,hot*1.28);
        return;
    }
    j-=24*12;
    if(j<5*175){
        int i=j/175;
        int part=j-i*175;
        vec3 a=u[25+i].xyz;
        float id=float(i);
        float heat=gunFlash(i);
        float landed=u[33+i].w;
        vec3 crater=u[33+i].xyz;
        float flash=exp(-landed*7.35);
        float seed=float(j);
        vec3 ember=vec3(1.,.193,.067);
        vec3 whiteHot=vec3(1.,.585,.33);
        if(part==0){
            blob(a,7.3,heat*vec3(.39,.119,.040),2);
        }else if(part==1){
            blob(a,2.1,heat*(whiteHot*1.34+.1),0);
        }else if(part==2){
            blob(a,.64,heat*(whiteHot+.4)*2.1,0);
        }else if(part==3){
            blob(crater+vec3(0.,.24,0.),3.8,hot*flash*.66,2);
        }else if(part==4){
            blob(crater+vec3(0.,.14,0.),1.43,whiteHot*flash*.93,0);
        }else if(part<77){
            // One core, its halo and its point of light belong to the same
            // swept body. A negative status ends on this frame's contact.
            int slot=40+i*48+((part-5)/3)*2;
            vec4 head=u[slot];
            if(head.w==0.)return;
            vec4 tail=u[slot+1];
            vec3 delta=head.xyz-tail.xyz;
            if(dot(delta,delta)<1e-8)return;
            // Resolve fractional battle ticks without moving a tracer
            // beyond the last collision-tested point or its impact.
            if(head.w>0.){
                float lag=(1.-battleFraction)*sat(fieldLoad*2.+innerSide);
                head.xyz-=delta*lag;
                tail.xyz-=delta*lag*step(1.95,seconds*60.-tail.w);
            }
            float energy=mix(.81,1.18,hash(tail.w*3.1+id));
            float scale=clamp(length(delta)*.5,.57,1.21);
            int layer=(part-5)%3;
            if(layer==0)streak(tail.xyz,head.xyz,.66*scale,vec3(1.,.089,.024)*.19*energy,3);
            if(layer==1)streak(tail.xyz,head.xyz,.076*scale,vec3(1.,.252,.145)*energy,1);
            if(layer==2){
                // A round coming straight at the camera projects to a dot.
                float front=pow(sat(dot(normalize(delta),normalize(eye-head.xyz))),14.);
                blob(head.xyz,(.19+.73*front)*scale,vec3(1.,.312,.15)*energy*(.89+front),0);
            }
        }else if(part<157){
            // Keep the older impacts alive as the barrage walks across the mud.
            vec4 hit=u[280+i*16+(part-77)/5];
            if(hit.w>.52)return;
            fleck(hit.xyz,hit.w*1.94+hash(seed)*.14,seed,5.1,vec3(1.,.386,.154)*exp(-hit.w*3.9));
        }else{
            if(heat<.01)return;
            fleck(a,fract(seconds*5.7+hash(seed)),seed,2.35,hot*heat);
        }
        return;
    }
    j-=5*175;
    if(j<40){
        float t=u[30].w;
        if(t<.36 && u[9].w>.0 && u[9].w<5.){
            vec3 p=u[30].xyz;
            if(u[9].w==2.){
                if(j==0)blob(p,.84+t*4.,vec3(.40,.82,1.)*1.6*exp(-18.*t),0);
                else fleck(p,t*(2.1+hash(float(j))),float(j),1.95,vec3(.32,.68,1.));
                return;
            }
            if(j==0)blob(p,1.+t*6.,vec3(1.,.66,.35)*1.6*exp(-12.*t),0);
            else fleck(p,t*(1.9+hash(float(j))),float(j),1.81,vec3(1.,.72,.38));
        }
        return;
    }
    j-=40;
    if(j>=teamSize*66){
        if(!collapsed)return;
        int index=(j-teamSize*66)/12;
        if(index>=wreckCount)return;
        vec4 body=u[732+index*3];
        vec3 origin=u[734+index*3].xyz+spire;
        float t=timeSinceRupture(origin.y-u[8].x);
        if(t<0.)return;
        float key=float(j);
        if((j-teamSize*66)%12==0){
            vec3 front=body.xyz+normalize(eye-body.xyz)*body.w*.55;
            float pulse=exp(-t*6.5);
            blob(front,(1.+body.w)*1.76,hot*(.32+hash(key))*(.32*pulse+.19*exp(-1.6*t)),2);
            return;
        }
        if(t>2.8)return;
        vec3 dir=vec3(hash(key*7.7),hash(key*4.1),hash(key*13.))-.5;
        vec3 v=normalize(vec3(origin.x-spire.x,.8,origin.z-spire.z))*3.6+dir*(14.+hash(key)*31.);
        v.y+=10.+hash(key*.67)*15.;
        vec3 p=origin+v*t-vec3(0.,4.905*t*t,0.);
        if(p.y<groundAt(p.xz))return;
        vec3 prev=p-(v-vec3(0.,9.81*t,0.))*.024;
        streak(prev,p,.016+.017*hash(key),hot*exp(-t*(.9+hash(key)))*2.,1);
        return;
    }
    if(j<teamSize*66){
        int id=j/66;
        vec4 unitPose=soldier(id);
        float seed=float(j+861);
        if(unitPose.w<0.){
            int spark=j%66;
            if(spark>=31){
                vec4 landing=u[720+id];
                if(landing.w<.38){
                    fleck(landing.xyz,landing.w*2.35,seed,1.35+hash(seed)*.83,vec3(.39,.349,.32));
                }
                return;
            }
            armorStrike(unitPose,spark,seed);
            return;
        }
        if(id>=8)return; // Braced launcher crews keep their boots planted.
        float phase=(mod(seed,2.)<.5?0.:.5);
        float flight=fract(unitPose.w/(2.*PI)+phase+hash(seed)*.29);
        if(flight>.64)return;
        float side=phase-.25;
        vec3 foot=vec3(unitPose.x+side*.62,groundAt(unitPose.xy)+.017,unitPose.y+.45+flight*1.62);
        fleck(foot,flight*1.3,seed,1.23,vec3(.30,.298,.29)*(.8+.41*hash(seed)));
    }
}
