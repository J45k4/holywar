in vec3 localPos;
in vec3 worldPos;
in vec3 surfaceNormal;
in vec3 pigment;
flat in int kind;
flat in int kit;
flat in int group;
flat in float coverage;
uniform int model;
out vec4 color;
// Anisotropic wear, water beads and broad wet highlights on clothing and steel.
vec3 equipment(vec3 n,vec3 v,vec3 p){
    vec3 surface=localPos;
    vec2 uv=vec2(surface.z+surface.y*.68,surface.x+surface.y*.61);
    vec4 grain=texture(storm,uv*vec2(.48,1.42));
    vec4 weather=texture(mud,uv*vec2(.29,.41));
    float cloth=float(kind==2);
    float sheen=smoothstep(.525,.693,grain.g);
    vec2 drops=uv*217.;
    vec2 baseCell=floor(drops);
    vec2 center=vec2(hash2(baseCell),hash2(baseCell+114.35))*.56+.22;
    vec2 q=fract(drops)-center;
    float size=.078+.186*hash2(baseCell-23.);
    float bead=(1.-smoothstep(size*.57,size,length(q)))*step(.78,hash2(baseCell-11.));
    float rough=mix(.11,.35,cloth);
    vec3 wetN=normalize(n+(vec3(weather.rg,grain.b)-.5)*rough+
                   vec3(q.x,-q.y,-q.y)*bead*3.);
    vec3 r=reflect(-v,wetN);
    float rim=1.-sat(dot(v,wetN));
    float diff=.54+.5*dot(wetN,sun);
    float top=sat(wetN.y*.65+.46);
    vec3 c=pigment*(.20+diff*.39+top*.17)*(.68+.54*grain.r+.2*grain.b);
    c+=vec3(.11,.127,.148)*sat(r.y+.04)*(.51+sheen*.7)*(.99-cloth*.6);
    float lobe=pow(sat(dot(r,sun)),mix(28.,10.,cloth));
    float back=pow(sat(dot(r,vec3(.783,.591,-.191))),23.);
    vec3 key=vec3(1.,.817,.662)*(.46+.33*gunFlash(2));
    c+=(lobe*key*.51+back*vec3(.274,.346,.46))*(1.-cloth*.58);
    c+=vec3(.30,.328,.36)*pow(rim,3.8)*mix(.76,.44,cloth);
    c+=vec3(.5,.42,.334)*bead*(.17+.41*top);
    c+=vec3(.18,.15,.113)*smoothstep(.76,.84,weather.a)*(1.-cloth)*top;
    if(model==2){
        float flash=exp(-u[30].w*31.);
        c+=hot*flash*(top+.14)*(.43-.86*p.z);
        vec3 light=normalize(u[25+2].xyz-worldPos);
        c+=vec3(1.,.539,.338)*(.26+.54*gunFlash(2))*pow(sat(dot(r,light)),16.)*.38;
        c*=.77+.30*smoothstep(-.046,.06,surface.y);
        c+=fieldRed*immersion()*(.061+.33*rim+.17*bead+.19*pow(abs(r.x),5.));
        if(kind==4)c=mix(vec3(.15,.55,.49),vec3(.86,.153,.045),fieldLoad)
                         *(1.-.94*interference);
        c+=fieldRed*pulseWave*(.018+.12*rim);
    }
    return c;
}

vec3 enamel(vec3 n,vec3 v,vec3 p) {
    float a=atan(localPos.z,localPos.x);
    vec2 uv=vec2(a*.94,(collapsed?localPos.y:p.y)*.16);
    vec4 brushed=texture(storm,uv*vec2(1.63,.37));
    vec4 weather=texture(storm,uv*.19);
    vec3 wetN=normalize(n+vec3(brushed.bg-.5,.0)*.086);
    vec3 r=reflect(-v,wetN);
    float rim=1.-sat(dot(n,v));
    float face=sat(dot(n,sun)*.54+.5);
    vec3 paint=model==4?vec3(.30,.326,.371):pigment;
    vec3 base=paint*(.17+.23*face);
    base+=vec3(.031,.039,.043)*sat(r.y*.9+.32);
    base+=vec3(.157,.171,.189)*pow(rim,2.4);
    base+=vec3(.234,.246,.264)*pow(sat(dot(r,sun)),10.);
    base*=.78+.21*weather.g+.135*brushed.b;
    if(group==0){
        // Fine vertical, staggered panel joins on the six larger revolved skins.
        vec2 cell=vec2(a*(10./PI),localPos.y*.391);
        cell.x+=floor(cell.y)*.5;
        float seam=abs(fract(cell.x)-.5)/max(fwidth(cell.x),.0001);
        base*=1.-.112*exp(-seam*1.35);
        base+=.01*(hash2(floor(cell))-.5);
    }
    if(group==16 && u[7].w>0. && pigment.r>.72)base=vec3(1.,.34,.22)*(.74+.26*sin(seconds*2.7));
    if(group==17 && u[7].w>0.)base=vec3(.975,.53,.18);
    if((group>=1 && group<=5) || (group>=11 && group<=15)) {
        int i=group>10?group-11:group-1;
        float powered=u[10+i].w;
        base+=vec3(.14)*pow(sat(dot(r,sun)),8.);
        base*=.32+powered*.68;
        if(pigment.r>.9 && powered>0.)base+=hot*(.7+gunFlash(i));
    }
    if(!collapsed)for(int i=0;i<5;i++){
        vec3 offset=u[25+i].xyz-p;
        float dist=length(offset);
        float heat=gunFlash(i);
        base+=vec3(1.,.43,.25)*heat*(.125+.72*sat(dot(n,normalize(offset))))/(.77+.20*dist*dist);
        base*=1.-.30*exp(-sq(distance(u[10+i].xyz,p))*.62);
    }
    if(collapsed){
        float travel=timeSinceRupture(localPos.y);
        if(travel<0.)return base;
        float t=max(0.,travel);
        float heat=exp(-t*4.);
        // The two sides of a tear share the same coordinates in the
        // original solid. Its burnt ribs and conduits travel with the cut.
        bool endFace=group>20;
        vec2 faceUV=localPos.xz+localPos.y*vec2(.31,.67);
        vec2 scorch=endFace?faceUV*.22:uv*vec2(.48,1.3);
        vec4 slag=texture(storm,scorch*.72);
        float torn=slag.r*.76+texture(mud,scorch*1.6).a*.24;
        base*=.52+.63*torn;
        base+=hot*heat*(.10+.59*smoothstep(.45,.7,torn));
        base+=hot*.42*smoothstep(.60,.74,torn)*exp(-t*.63);
        if(endFace){
            float rad=length(localPos.xz);
            float ring=abs(fract(rad*2.1+.05)-.5);
            float ribs=pow(abs(cos(a*12.)),23.);
            float vent=exp(-abs(rad-2.7)*9.)+exp(-abs(rad-1.42)*12.);
            float spacing=abs(fract(localPos.y*1.41)-.5);
            float plate=smoothstep(.012,.065,spacing);
            vec3 steel=vec3(.139,.15,.167)*(.44+.5*slag.g+.61*ribs)*(.55+face*.6);
            steel*=1.-.54*smoothstep(.33,.46,ring);
            float live=exp(-t*.41)*(.55+.55*slag.b);
            float spill=(.6+1.6*torn)*exp(-rad*rad*1.21);
            float fissure=smoothstep(.548,.664,torn);
            float core=1.15*vent*(.11+.8*plate)*smoothstep(.31,.6,slag.g)+1.44*spill+fissure*.98+.65*(1.-plate);
            base=steel*(.42+.58*plate)+hot*(live*core+heat*(.32+1.61*torn));
            base+=vec3(.9,.22,.022)*exp(-t*.13)*pow(1.-plate,3.)*fissure;
        }
        if(model==4){
            float edge=min(pigment.x,min(pigment.y,pigment.z))*10.2;
            vec3 q=localPos;
            vec2 grain=vec2(q.x*.74+q.z*.56,q.y+q.z*.43);
            vec4 dents=texture(mud,grain*.62);
            vec4 rough=texture(storm,grain*vec2(4.,1.4));
            float pitting=rough.b*.48+dents.a*.52;
            float lip=edge+(.49-pitting)*.18;
            float heatLine=exp(-max(0.,lip)*15.);
            float slagBand=1.-smoothstep(.06,.32,lip);
            float flecks=smoothstep(.4,.68,dents.g*.39+rough.b*.61);
            base*=.58+.57*dents.g+.32*rough.g;
            base*=1.-slagBand*.68;
            base+=vec3(.39,.405,.42)*rough.g*exp(-abs(lip-.096)*48.)*(.25+face);
            base+=vec3(1.,.218,.041)*heatLine*(.31+2.7*flecks)*exp(-t*.22);
            base+=hot*slagBand*flecks*(.29+heat*.86);
            base+=vec3(.59,.195,.074)*exp(-t*.47)*max(0.,-n.y)*(.24+torn);
        }
    }
    return base;
}
void main() {
    if(coverage<1. && coverage<=fract(52.982*fract(dot(gl_FragCoord.xy,vec2(.06711,.00584)))))discard;
    vec3 n=normalize(surfaceNormal);
    vec3 v=normalize(eye-worldPos);
    float d=distance(eye,worldPos);
    vec3 bounced=vec3(0.);
    if(blasting && blastTime<1.28){
        vec3 source=chargePos;
        source.y=min(blastFront,chargePos.y+6.5);
        vec3 delta=source-worldPos;
        float lamp=(.19+.81*sat(dot(n,normalize(delta))))/(1.+.0017*dot(delta,delta));
        bounced=vec3(1.,.56,.31)*lamp*exp(-blastTime*4.8)*2.8;
    }
    if(model==2){
        vec3 surface=kind==13?fieldSuit(kind,pigment,localPos,0,n,v,d):equipment(n,v,localPos);
        color=vec4(surface+bounced,1.);return;
    }
    if(model==3){
        vec3 shell=equipment(n,v,localPos)*1.32;
        float pulse=exp(-fract(-fuseSeconds*(fuseSeconds<1.6?4.:1.))*5.);
        if(kind==4){
            float lit=fuseSeconds>0.?step(float(group),ceil(fuseSeconds)):step(float(group),planting*7.);
            shell=mix(vec3(.073,.081,.099),hot*(1.4+pulse),lit);
        }
        color=vec4(mist(worldPos,d,shell),1.);
        return;
    }
    vec3 base=vec3(0.);
    if(model!=1)base=enamel(n,v,worldPos);
    if(model==0 && !collapsed)for(int i=0;i<flightTotal();i++){
        vec4 hit=traffic[flightSlot(i)+2];
        if(hit.w>.61)continue;
        vec3 delta=hit.xyz-worldPos;
        float spill=exp(-hit.w*7.)/(1.+.054*dot(delta,delta));
        base+=vec3(.118,.486,1.)*spill*(.13+.81*sat(dot(n,normalize(delta))));
    }
    if(model==1){
        if(d<.58)discard;
        base=kind>=12?fieldSuit(kind,pigment,localPos,kit,n,v,d):equipment(n,v,localPos)*.84;
        for(int i=0;i<flightTotal();i++){
            int slot=flightSlot(i);
            float t=traffic[slot+1].w;
            if(t>.23 || traffic[slot+36].w<8.)continue;
            vec3 rear=traffic[slot+36].xyz-1.56*normalize(traffic[slot+37].xyz);
            vec3 delta=rear-worldPos;
            float amount=exp(-t*24.)/(.46+dot(delta,delta));
            base+=vec3(.98,.438,.17)*amount*(.18+sat(dot(n,normalize(delta))));
        }
        base*=.83+.17*smoothstep(.04,.69,worldPos.y);
        if(kind<13 || kind==14)base+=vec3(.39,.297,.221)*pow(sat(dot(normalize(vec3(.67,.46,-.57)),reflect(-v,n))),14.);
    }
    color=vec4(mist(worldPos,d,base+bounced),1.);
}
