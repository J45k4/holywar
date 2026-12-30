in vec3 localPos;
in vec3 worldPos;
in vec3 surfaceNormal;
in vec3 pigment;
flat in int kind;
flat in int part;
flat in int wearer;
uniform int model;
out vec4 color;

float stitch(float x){
    return sin(x)*(1.-smoothstep(.42,3.8,fwidth(x)));
}
void main(){
    vec3 n=normalize(surfaceNormal),v=normalize(eye-worldPos);
    if(dot(n,v)<0.)n=-n;
    float d=distance(worldPos,eye);
    vec3 p=localPos;
    vec3 side=vec3(line[1].x,0.,line[1].y),fwd=vec3(line[1].z,0.,line[1].w);
    vec3 top=normalize(.17*side+.58*fwd+vec3(0.,.86,0.));
    vec3 firelight=normalize(-side+.73*fwd+vec3(0.,.29,0.));
    vec3 cold=vec3(.69,.85,1.),gold=vec3(1.,.57,.267);
    bool armour=kind==1 || kind==3 || kind==4;
    bool tooth=kind==7;
    bool glove=kind==8;
    if(model==2 && tooth){
        // Draw the edge past the belt, keeping hilt and glove full size.
        float drawn=line[397+4*(-2-wearer)].w;
        if(dot(p,normalize(vec3(-.575,.092,-.813)))>.092+.248*drawn)discard;
    }
    bool cap=part==1 && p.y>1.711;
    vec2 uv=vec2(p.x+p.z*.59,p.y-.32*p.z);
    if(cap)uv=p.xz;
    float lod=clamp(log2(max(.05,d)*.78),0.,3.8);
    vec4 wear=textureLod(mud,uv*1.41,lod);
    vec3 grit=textureLod(storm,uv*3.23,lod+.6).rgb-.5;
    float ridge=stitch((p.x+.54*p.z)*1130.+p.y*177.);
    float bias=stitch((p.y-p.x-.36*p.z)*1081.);
    float fold=stitch((p.x+p.z*.34)*377.+wear.g*4.);
    float fibre=kind==2?.105*ridge+.18*fold:.07*ridge*bias;
    float wet=armour?.68:.27;
    if(glove)wet=.36;
    if(kind==9)wet=.03;
    if(kind==6)wet=.085;
    if(tooth)wet=.44;
    // Beads catch a tiny sharp image of the sky on the lacquer.
    vec2 grid=uv*vec2(273.,236.);
    vec2 drop=fract(grid)-.5;
    float h=hash2(floor(grid));
    drop.x+=.43*(h-.5);drop.y+=.36*(fract(h*15.)-.5);
    float bead=(1.-smoothstep(.042,.169,length(drop)))*step(.61,h)*(1.-smoothstep(1.7,4.2,d));
    vec3 grain=vec3(wear.rg-.5,grit.x);
    float rough=armour?.112:.181;
    if(tooth || kind==4)rough=.053;
    n=normalize(n+rough*(grain+grit*.64)+.86*bead*vec3(drop.x,drop.y,0.));
    vec3 refl=reflect(-v,n);
    float edge=pow(1.-sat(dot(v,n)),3.6);
    float sky=sat(.5+.5*n.y);
    float key=sat(dot(n,top));
    float warm=sat(dot(n,firelight));
    float shadow=mix(.69,1.,smoothstep(.0,.53,p.y));
    if(model>=2)shadow=1.;
    if(part==1 && p.y<1.726)shadow*=.69;
    if(part==0 && p.y>1.40)shadow*=.72;
    float roughness=.87+.24*wear.b+.31*grit.b+fibre;
    vec3 base=pigment*roughness*(vec3(.31,.345,.38)+sky*.28+key*cold*.54+warm*gold*.39);
    float glint=pow(sat(dot(refl,top)),armour?87.:36.);
    float hotSpot=pow(sat(dot(refl,firelight)),62.);
    float band=smoothstep(.03,.7,refl.y)*smoothstep(-.77,.41,dot(refl,fwd));
    vec3 spec=cold*(key*.05+band*.21+.69*glint+.55*edge*(.23+key));
    spec+=gold*(.53*hotSpot+warm*(.091+edge*.69));
    base+=spec*wet*(.75+.51*wear.r+grit.g*.28);
    base+=bead*cold*(.123+.39*edge);
    if(kind==5)base=pigment*.98;
    if(kind==4){
        base+=cold*(.13+.5*edge+.46*key)+gold*warm*.22;
        base*=.878+.18*wear.b;
    }
    if(tooth){
        float marble=.816+.221*wear.b+.039*stitch(uv.y*913.+sin(uv.x*211.)+grit.r*2.);
        float tip=smoothstep(.04,.31,-p.z);
        base=pigment*marble*(.66+.23*n.y+.20*tip)+spec*.52;
        base+=vec3(.26,.26,.23)*pow(sat(n.y),3.);
    }
    if(model<2){
        base*=.94+.115*hash(float(wearer)+19.);
        // At rifle range the wet edge is narrower than a pixel.
        // Broaden the sky highlight over the brim and shoulder plates.
        float rim=smoothstep(9.,24.,d)*smoothstep(1.13,1.53,p.y);
        base+=cold*rim*(.19*edge+sat(n.y)*(cap?.32:.13));
    }
    base*=shadow;
    if(model==3 && kind==13)base=fieldSuit(kind,pigment,p,0,n,v,d);
    // The first-person mesh can hide the spark at a successful parry.
    // Light both wet blades and the glove from the same crossing point.
    vec4 clash=line[7];
    if(clash.w<.14 && d<1.6){
        vec3 delta=clash.xyz-worldPos;
        float r=length(delta);
        float facing=sat(dot(n,delta)/max(r,.001));
        float flash=exp(-clash.w*30.);
        float spill=(.27+.73*facing)*exp(-9.*r);
        float steel=(tooth || kind==4)?1.:.26;
        base+=flash*(gold*spill*1.24+vec3(1.,.69,.24)*steel*3.1*exp(-33.*r));
    }
    if(line[5].z>0. && d<34.){
        for(int i=0;i<12;i++){
            int b=420+i*3;
            vec4 spark=line[b];
            if(spark.w>.27)continue;
            vec3 delta=line[456+i].xyz-worldPos;
            float light=exp(-spark.w*13.-length(delta)*3.2)*sat(dot(n,normalize(delta)));
            base+=vec3(.19,.674,1.)*light*.127/(.29+dot(delta,delta)*3.);
        }
    }
    float force=line[3].y;
    if(model==3){
        if(force>0.){
            float along=dot(p,normalize(vec3(-.575,.092,-.813)));
            float inside=along-(.337-.245*bladeFeed());
            if(inside>.036)discard;
            float heat=(.36+.65*force)*line[3].z;
            base*=1.-.61*smoothstep(.0,.034,inside);
            base+=pressureLight()*heat*(1.12*exp(-abs(inside)*93.)+.33*exp(-abs(inside)*9.));
        }
        color=vec4(base,1.);return;
    }
    if(wearer==int(line[4].w) && force>0.){
        vec3 light=knifeContact.xyz-worldPos;
        float diffuse=.32+.68*sat(dot(n,normalize(light)));
        base+=pressureLight()*(.29+force*.84)*diffuse*exp(-6.5*length(light));
    }
    color=vec4(roadMist(worldPos,d,base),1.);
}
