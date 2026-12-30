in vec3 surface;
in vec3 soilNormal;
in vec2 churn;
in float verticalSpeed;
out vec4 color;

float sparkle(vec3 ray,vec2 xz,vec3 source,float rough) {
    vec3 lightDir=normalize(source-eye);
    float side=dot(normalize(ray.xz),normalize(lightDir.xz));
    float spec=exp(-max(0.,1.-side)*mix(2200.,180.,rough));
    float reach=length(source.xz-eye.xz);
    return spec*sat(1.-length(xz-eye.xz)/(reach+3.));
}

// Expanding wavefronts and small broken concentric rings on the puddles.
vec2 rings(vec2 p,float seed){
    vec2 cell=floor(p);
    vec2 q=fract(p)-.5;
    float r=hash2(cell+seed);
    q+=.29*vec2(fract(r*4.),fract(r*19.))-.145;
    float t=fract(r*17.+seconds*1.65);
    float d=length(q);
    float w=(d-t*.41)*58.;
    return q*(sin(w)*exp(-abs(w)*.21)*(1.-t)*smoothstep(.0,.08,t));
}

vec3 landscape(vec3 ray,vec3 p,float d) {
    vec2 xz=p.xz;
    vec4 lo=texture(storm,xz*.055);
    vec4 wr=texture(storm,xz*.171+lo.gg*.033);
    float lod=clamp(log2(d*.14),0.,5.);
    vec4 soil=textureLod(mud,xz*.145+wr.rr*.013,lod);
    vec4 fine=textureLod(mud,xz*vec2(.47,.36),lod+.75);
    float ridges=soil.b*.57+fine.b*.41;
    float level=lo.g*.33+wr.g*.23+.44*ridges;
    float dirt=churn.x;
    float pool=(1.-smoothstep(-.999,-.51,p.y))*smoothstep(.82,.99,soilNormal.y);
    float earth=mix(smoothstep(.439,.504,level),1.-.86*pool,dirt);
    earth*=1.-calm*.87;
    float water=1.-earth;
    vec2 flow=texture(storm,xz*vec2(.1,.26)+vec2(-.04,.018)*seconds).gb-.5;
    vec2 wave=(flow+texture(storm,xz*.31+seconds*.018).rg-.5)*.10;
    // The local speed of the supporting soil agitates the puddle surface.
    wave+=clamp(verticalSpeed,-1.3,1.3)*(fine.rg-.5)*.73;
    if (d<48.) {
        wave+=(rings(xz*2.8,14.)+rings(xz*3.4+6.6,25.))*.31*(1.-smoothstep(22.,48.,d));
    }
    vec2 slope=(soil.rg-.5)*1.3+(fine.rg-.5)*1.2;
    vec3 substrate=normalize(soilNormal);
    vec2 rough=mix(wave,slope*(1.-dirt*.58),earth);
    vec3 n=normalize(substrate+vec3(rough.x,0.,rough.y));
    vec3 refl=reflect(ray,n);
    float glint=pow(1.-abs(dot(n,ray)),4.);
    vec3 dark=vec3(.065,.067,.078)+vec3(.09,.083,.073)*ridges;
    float sky=texture(storm,refl.xz*.54).r;
    float gloss=(.14+.3*glint)*sat(refl.y*2.+.53);
    vec3 env=vec3(.27,.295,.33)+.146*(sky-.5);
    vec3 col=mix(env*(.69+glint*.32),dark,earth)+env*gloss;
    // The gouge exposes dark saturated soil. Raised lips catch the cold sky
    // on one side and cast a soft contact shadow into the hollow.
    float rimLight=sat(dot(n,normalize(vec3(-.72,.31,-.64))));
    float ao=smoothstep(-1.3,.24,p.y);
    vec3 loam=mix(vec3(.047,.048,.052),vec3(.183,.157,.129),ridges);
    loam*=mix(.53,1.52,rimLight)*(.52+.48*ao);
    loam+=vec3(.119,.143,.169)*sat(refl.y)*(.7+fine.a);
    loam+=vec3(.182,.178,.168)*pow(rimLight,16.)*(.46+fine.a);
    loam*=1.-.22*churn.y;
    col=mix(col,loam,dirt*(1.-pool*.52));
    col*=.83+.24*soil.a;
    vec3 spark=vec3(0.);
    float shelter=0.;
    float wet=water*.73+.27*smoothstep(.1,.52,ridges);
    vec3 shadowDir=vec3(spire.x-eye.x,0.,spire.z-eye.z)/max(distance(eye.xz,spire.xz),.001);
    float under=exp(-sq(distance(xz,spire.xz)/10.));
    float shadow=pow(sat(dot(shadowDir.xz,normalize(ray.xz))),116.)*(.44*water+.12);
    col*=1.-(.44*under+shadow)*(collapsed?exp(-u[5].z*2.):1.);
    for(int i=0;i<5;i++){
        vec3 end=u[i+33].xyz;
        vec3 tip=u[i+25].xyz;
        float flash=gunFlash(i);
        float nearLight=exp(-.30*length(xz-end.xz));
        float a=sparkle(ray,xz,end,.07);
        float b=sparkle(ray,xz,tip,.11);
        float landed=exp(-u[i+33].w*7.2);
        spark+=hot*(landed*(a*.84+nearLight*1.03)+b*.28*flash);
    }
    float shade=0.;
    for(int i=0;i<teamSize;i++){
        vec4 actor=soldier(i);
        if(actor.w<0.)continue;
        vec2 delta=(xz-actor.xy)*vec2(2.2,1.5);
        shade=max(shade,exp(-dot(delta,delta)*.54));
        float rz=length(eye.xz-actor.xy);
        float axis=dot(eye.xz-actor.xy,ray.xz);
        if(axis<0. && d<rz && d>rz*.415 && water>.0){
            float offset=abs(dot(vec2(ray.z,-ray.x),actor.xy-eye.xz));
            shade=max(shade,(1.-smoothstep(.08,.38,offset+flow.x*.32))*water*.65);
        }
    }
    // A separate bound per landing team rejects the empty stretches of
    // mud. The shadow widens for a fallen suit and follows its actual root.
    for(int i=0;i<shipTotal();i++){
        vec4 bounds=hulls[728+i];
        if(any(lessThan(xz,bounds.xy))||any(greaterThan(xz,bounds.zw)))continue;
        for(int j=0;j<8;j++){
            vec4 unit=hulls[608+i*8+j];
            if(unit.w<.5 || unit.w>2.5)continue;
            vec2 delta=xz-unit.xz;
            float contact=exp(-dot(delta,delta)*(unit.w==1.?4.7:2.8));
            shade=max(shade,contact*(1.-smoothstep(.42,1.58,unit.y-p.y)));
        }
    }
    col*=1.-shade*.76;
    // Soft contact under the hull, plus broken streaks from engines and
    // detonations in the same puddles as the cannon reflections.
    for(int i=0;i<shipTotal();i++){
        vec4 ship=traffic[1+i*2];
        if(lostShip(i)){
            vec4 origin=hulls[hullSlot(i)];
            float fire=exp(-origin.w*4.);
            spark+=vec3(1.,.345,.087)*fire*sparkle(ray,xz,origin.xyz,.74)*1.24;
            // Keep the shadows under the separated masses, never under
            // the empty flight path left behind after a shoot-down.
            vec4 bounds=hulls[hullSlot(i)+83];
            if(any(lessThan(xz,bounds.xy))||any(greaterThan(xz,bounds.zw)))continue;
            for(int j=0;j<11;j++){
                vec4 part=hulls[jointSlot(i,j)];
                vec2 delta=xz-part.xz;
                float r=hulls[j+1].w;
                float shade=exp(-max(0.,part.y-r*.5)*.49)*exp(-dot(delta,delta)/(.48*r*r));
                col*=1.-.62*shade;
            }
            continue;
        }
        if(ship.y>32.)continue;
        vec2 delta=xz-ship.xz;
        float height=max(0.,ship.y);
        float falloff=exp(-.112*height);
        col*=1.-.63*falloff*exp(-dot(delta,delta)/(32.+height));
        if(ship.w>.02){
            float wash=exp(-dot(delta,delta)*.014)*falloff;
            float stripe=sparkle(ray,xz,ship.xyz,.49);
            spark+=vec3(.19,.57,1.)*ship.w*(wash*.46+stripe*.266*exp(-height*.036));
        }
    }
    for(int i=0;i<flightTotal();i++){
        int m=flightSlot(i);
        float age=traffic[m+3].w;
        if(age<.88){
            vec3 impact=traffic[m].xyz;
            float flame=exp(-age*5.2);
            float glow=exp(-.215*distance(xz,impact.xz));
            col+=hot*flame*glow*.84;
            spark+=vec3(1.,.424,.112)*flame*(1.15*sparkle(ray,xz,impact,.22)+glow*1.47);
        }
        vec4 hit=traffic[m+2];
        if(hit.w<.59)spark+=arc*exp(-hit.w*6.)*sparkle(ray,xz,hit.xyz,.24)*.68;
    }
    float zone=abs(distance(xz,spire.xz)-u[8].w);
    if(!collapsed){
        // Centre the reflection on the curtain so both edges of the
        // full band light up together, even on an oblique approach.
        vec2 radial=fieldContact.xz-spire.xz;
        vec2 delta=xz-spire.xz-radial*(u[8].w/max(.001,length(radial)));
        float contact=fieldProximity()*exp(-.079*dot(delta,delta));
        col+=arc*(1.-contact)*(.26*exp(-zone*.68)+.35*exp(-zone*7.));
        if(contact>.001){
            float edge=abs(zone-fieldContact.w);
            float band=1.-smoothstep(-.06,.08,zone-fieldContact.w);
            float trace=exp(-edge*24.);
            col.gb*=1.-contact*(.34*band+.27*trace);
            col+=fieldRed*contact*(.19*exp(-edge*3.1)+.16*band+.82*trace);
            spark+=fieldRed*contact*(.34*exp(-edge*1.4)+.14*band+.65*trace);
        }
    }
    if(blasting){
        float t=blastTime;
        float dBlast=distance(xz,chargePos.xz);
        vec2 toCase=(chargePos.xz-xz)/max(.01,dBlast);
        float flash=exp(-t*5.7-dBlast*.046);
        float shine=pow(sat(dot(normalize(refl.xz),toCase)),24.)*wet;
        col+=vec3(1.,.76,.46)*flash*(.76+2.35*shine);
        col+=hot*exp(-t*2.8-dBlast*.061)*1.82;
        col*=.59+.41*smoothstep(1.,10.,dBlast+soil.a*2.);
        // Light escaping the hole catches the torn, inward-facing wall.
        // Keep the sheltered floor in shadow as the exposed seams cool.
        if(dBlast<1.46*pitRadius){
            float r=dBlast/pitRadius;
            float inside=1.-smoothstep(.68,1.08,r);
            float depth=smoothstep(.15,4.0,-p.y);
            float crust=dirt*(1.-smoothstep(1.,1.4,r+.17*(wr.g-.5)));
            shelter=depth*inside;
            col*=1.-crust*(.31+.64*depth);
            // Streaks follow ejected earth radially. Vary their width
            // along the slope rather than lighting each grain separately.
            vec2 bands=textureLod(storm,toCase*.31+xz*.009,lod).rg;
            float roughness=.51*wr.g+.32*lo.g+.17*soil.b;
            float fault=roughness+.74*(bands.g-.5);
            float wall=sat(dot(substrate.xz,toCase))*(1.-smoothstep(.88,1.05,r));
            wall*=smoothstep(.37,.70,r);
            float seam=abs(p.y+1.75+2.35*(fault-.5));
            float fissure=exp(-seam*4.4);
            float strata=exp(-abs(p.y+3.5+1.1*(roughness-.5))*6.);
            float heat=exp(-t*.35)*crust*(.32+.91*smoothstep(.28,.78,fault));
            float light=wall*(.88+3.6*fissure+1.3*strata)+.12*inside;
            col+=vec3(1.,.184,.031)*heat*light;
            col+=vec3(.68,.39,.09)*heat*fissure*wall;
            float ejecta=smoothstep(.89,1.07,r)*(1.-smoothstep(1.09,1.4,r));
            col*=1.-ejecta*(.17+.54*smoothstep(.43,.69,bands.r));
            col+=vec3(1.,.65,.24)*exp(-t*2.53)*inside*(1.+3.*wall);
        }
        if(collapsed && u[368].x>0.)for(int i=0;i<24;i++){
            vec4 mark=u[972+i];
            if(mark.w>.7 || impactPower(i)<.01)continue;
            float r=distance(xz,mark.xz);
            float light=impactPower(i)*exp(-mark.w*7.-r*.45);
            col+=hot*light*(.32+.57*wet);
        }
    }else if(fuseSeconds>0.){
        float dBomb=distance(xz,chargePos.xz);
        float pulse=exp(-fract(-fuseSeconds*(fuseSeconds<1.6?4.:1.))*5.);
        col*=.47+.53*smoothstep(.24,.56,dBomb);
        col+=hot*((.09+.29*pulse)*exp(-dBomb*1.64)+.77*exp(-abs(dBomb-14.)*6.));
    }else if(u[5].y==1.){
        float atBase=distance(xz,spire.xz);
        float guide=1.-smoothstep(12.,27.,distance(eye.xz,spire.xz));
        float marks=.30+.70*smoothstep(.10,.12,fract(atan(p.z-spire.z,p.x-spire.x+.0001)*2.54648));
        col+=vec3(.35,.68,1.)*guide*(marks*exp(-abs(atBase-3.)*19.)+.19*exp(-atBase*1.5));
    }
    // Light from the shell splashes catches the broken patches of water.
    float flick=textureLod(storm,xz*vec2(.07,.67)+seconds*.009,lod).b;
    spark*=wet*(.17+1.94*smoothstep(.427,.68,flick+wave.x));
    float haze=(1.-exp(-d*.027))*(1.-.81*shelter);
    vec3 fog=fogTint+(lo.r-.5)*.12+(wr.r-.5)*.037;
    vec3 land=mix(col,fog,haze)+spark*(1.03-.42*haze);
    if(calm>0.){
        float footprints=0.,reflection=0.,ringsAtFeet=0.;
        vec2 viewer=normalize(xz-eye.xz);
        float skyLight=pow(1.-sat(-ray.y),1.81);
        float sheen=.39+.61*water;
        vec3 ground=col*vec3(.56,.669,.782);
        float rippled=rings(xz*4.25,44.).y+rings(xz*3.47,23.).y;
        ground+=vec3(.318,.426,.55)*sheen*rippled*(1.-smoothstep(4.,13.,d));
        ground+=vec3(.29,.375,.457)*sheen*skyLight*(.45+flow.x+flick*.27);
        ground+=vec3(.43,.204,.059)*sheen*pow(sat(dot(viewer,-line[1].xy*.67+line[1].zw*.74)),19.)*flick;
        // The soft body reflection is broad. At close range add a
        // narrow contact only beneath a grounded heel or forefoot.
        if(d<9.){
            float contact=0.;
            for(int i=0;i<22;i++){
                if(i<10 && line[5].x<.5)continue;
                if(i>=10+int(line[5].y)*2)break;
                // Rings stay behind in the puddle, even after the
                // walker has lifted this foot and set the next one down.
                vec4 mark=line[975+i];
                if(mark.w<.67){
                    vec2 offset=xz-mark.xz;
                    float r2=dot(offset,offset);
                    if(r2<.39){
                        float wavelet=(sqrt(r2)-.067-mark.w*.80)*94.;
                        float fade=smoothstep(.0,.05,mark.w)*(1.-smoothstep(.10,.67,mark.w));
                        ringsAtFeet+=cos(wavelet)*exp(-abs(wavelet)*.17)*fade;
                    }
                }
                vec4 sole=line[953+i];
                vec2 delta=xz-sole.xz;
                float r2=dot(delta,delta);
                if(r2>.145 || sole.w>.5)continue;
                float weight=1.-smoothstep(.012,.139,sole.y-p.y);
                contact=max(contact,weight*exp(-r2*62.));
            }
            ground*=1.-.77*contact;
        }
        if(line[5].x>.5){
            for(int i=0;i<5;i++){
                vec3 root=line[8+i*2].xyz;
                vec2 rel=root.xz-eye.xz;
                float r=distance(root.xz,xz);
                float forward=dot(viewer,rel);
                float across=abs(dot(vec2(viewer.y,-viewer.x),rel)+wave.x*.59+.26*(flick-.45));
                float echo=1.-smoothstep(.071,.339,across);
                echo*=smoothstep(.44,.67,d/max(.02,forward))*(1.-smoothstep(forward,forward+.21,d));
                reflection=max(reflection,echo);
                footprints=max(footprints,exp(-r*r*5.2));
            }
            if(line[4].z>0.){
                for(int i=921;i<=922;i++){
                    vec4 spot=line[i];
                    if(spot.w>=1.)continue;
                    float r=distance(spot.xz,xz);
                    float pulse=(r-spot.w*.91)*64.;
                    ringsAtFeet+=cos(pulse)*exp(-abs(pulse)*.19)*(1.-spot.w);
                }
            }
            ground*=1.-fogLift*max(.78*footprints,.53*sheen*reflection);
            for(int i=0;i<12;i++){
                vec4 hit=line[420+3*i];
                if(hit.w<.31){
                    vec3 source=line[456+i].xyz;
                    float falloff=1./(1.+.054*distance(eye,source));
                    ground+=vec3(.085,.42,.83)*exp(-hit.w*12.)*sheen*falloff*sparkle(ray,xz,source,.26);
                }
            }
        }
        ground+=vec3(.185,.222,.259)*ringsAtFeet*sheen;
        ground+=vec3(.394,.523,.654)*(.4+sheen)*smoothstep(.044,.144,length(wave));
        land=mix(land,roadMist(p,d,ground),calm);
    }
    return land;
}
void main(){
    float d=distance(surface,eye);
    vec3 ray=normalize(surface-eye);
    vec3 c=landscape(ray,surface,d);
    color=vec4(mix(c,fogTint,(1.-calm)*smoothstep(83.,188.,d)),1.);
}
