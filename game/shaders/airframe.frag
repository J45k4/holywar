in vec3 localPos;
in vec3 worldPos;
in vec3 surfaceNormal;
flat in vec3 pigment;
flat in int kind;
flat in int ship;
uniform int model;
out vec4 color;
void main(){
    vec3 n=normalize(surfaceNormal);
    vec3 v=normalize(eye-worldPos);
    float d=distance(eye,worldPos);
    if(model==1){
        vec3 c=pigment*(.28+.59*sat(dot(n,sun)));
        c+=vec3(.122,.179,.269)*pow(1.-sat(dot(v,n)),2.);
        if(kind==7)c=vec3(1.,.51,.13);
        color=vec4(mix(c,fogTint,.42*mistAmount(worldPos,d)),1.);return;
    }
    float veil=smoothstep(83.,137.,worldPos.y);
    if(veil>0. && veil>=hash2(gl_FragCoord.xy))discard;
    vec3 p=localPos;
    vec4 burn=boreFinish(ship,p);
    if(burn.w<0.)discard;
    vec2 uv=p.xz+p.yy*vec2(.34,1.14)+p.zy*vec2(.53,.43);
    vec4 plates=texture(mud,uv*vec2(.135,.182));
    vec4 wear=texture(storm,uv*vec2(.34,.72));
    int slot=hullSlot(ship);
    vec4 scar=hulls[slot],damage=hulls[slot+1];
    bool torn=damage.x>=1.;
    float thrust=traffic[1+2*ship].w;
    vec3 ice=vec3(.4,.754,1.);
    float top=sat(n.y);
    n=normalize(n+(vec3(plates.rg,wear.b)-.5)*.127);
    vec3 reflected=reflect(-v,n);
    float edge=pow(1.-sat(dot(n,v)),3.);
    vec3 hull=pigment*mix(.8,1.05,hash(float(ship)+.55))*(.67+.26*plates.b+.22*wear.r);
    float shelter=smoothstep(.15,2.4,p.y);
    float key=sat(dot(n,sun));
    vec3 c=hull*(.24+.52*key+.18*top)*(.68+.32*shelter);
    c+=vec3(.137,.157,.194)*sat(reflected.y+.18)*(.27+.5*plates.a);
    c+=vec3(.76,.806,.834)*pow(sat(dot(reflected,sun)),24.)*.27;
    c+=edge*vec3(.114,.129,.15)*(.62+.52*top);
    if(kind==2)c=vec3(.025,.037,.057)+.161*edge+sat(reflected.y)*vec3(.18,.23,.27);
    // Cold spill from the lift jets and a warmer bounce from the hot exhaust.
    float nearJet=length(abs(p.xz)-vec2(5.36,1.98));
    c+=ice*thrust*exp(-nearJet*.65)*.32*(1.-smoothstep(.75,2.,p.y));
    if(blasting)c+=vec3(1.,.607,.271)*exp(-blastTime*4.5)*(1.-top);
    if(kind==3)c=vec3(1.,.168,.021)*(.4+2.*shipFlash(ship));
    if(kind==4)c=vec3(1.,.88,.665)*1.48;
    if(kind==5)c=mix(vec3(.052),ice*1.94,thrust);
    if(kind==6)c=mix(vec3(.976,.167,.04),vec3(.12,1.,.659),hulls[600+ship].x);
    if(damage.x>0.){
        float r=distance(worldPos,scar.xyz);
        float heat=exp(-scar.w*5.);
        float charred=smoothstep(.35,.76,wear.b*.59+plates.r*.63);
        if(torn){
            c*=.39+.32*charred;
            if(kind>=3 && kind!=8)c=hull*.17;
            if(kind==8){
                float ribs=pow(abs(sin(p.x*7.4)*cos(p.y*6.6)),4.);
                c=vec3(.041,.032,.031)+vec3(1.,.232,.026)*exp(-damage.z*.225)*(.07+charred*.72+ribs);
            }
            c+=vec3(.92,.178,.017)*exp(-damage.z*.42)*pow(edge,.63)*charred;
        }else{
            c*=1.-.91*exp(-r*.54)*damage.x;
        }
        c+=vec3(1.,.34,.073)*heat*exp(-r*.37)*2.;
    }
    c=c*burn.w+burn.rgb;
    float depth=d*(.0069+.0087*exp(-worldPos.y*.22));
    vec2 layer=worldPos.xy*vec2(.018,.04)+worldPos.zy*vec2(.012,.017)+seconds*.009;
    float vapor=textureLod(storm,layer,1.).r;
    float fade=exp(-depth*(.64+.58*vapor))*(1.-smoothstep(66.,144.,worldPos.y));
    if(kind>=3)fade=sqrt(fade);
    vec3 fog=fogTint-vec3(.14,.13,.11)*smoothstep(5.,64.,worldPos.y)+(vapor-.5)*.122;
    if(calm>0.)c=mix(c,roadMist(worldPos,d,c),calm);
    color=vec4(mix(fog,c,fade),1.);
}
