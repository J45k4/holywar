layout(location=0) in vec3 position;
layout(location=1) in vec3 normal;
layout(location=2) in vec4 paint;
layout(location=3) in float joint;
layout(std140) uniform Bones { vec4 bones[970]; };
uniform int model; // outrider, rank, ally blade, first person
out vec3 localPos;
out vec3 worldPos;
out vec3 surfaceNormal;
out vec3 pigment;
flat out int kind;
flat out int part;
flat out int wearer;

void rollPair(inout vec2 p,inout vec2 n,float angle){
    mat2 r=rot(angle);
    p=r*p;n=r*n;
}
// The last 245 mm of the curved blade in tools/wardens.py. Work back
// along the bevel as it slips under the film, keeping the visible entry
// point fixed to the moving joint even with weapon and world FOVs apart.
vec3 edgePoint(float t){
    return normalize(vec3(-.575,.092,-.813))*(.092+.245*t)
          -normalize(vec3(0.,.813,.092))*(.043*t*t);
}
void playerHand(inout vec3 p,inout vec3 n){
    vec4 hand=line[3];
    float stow=1.-hand.x;
    float reach=smoothstep(.0,1.,hand.z);
    float press=hand.y;
    float block=smoothstep(.0,1.,hand.w);
    reach*=1.-block;
    float elapsed=(1.-line[2].w)*54.;
    float recoil=smoothstep(.0,5.,elapsed)*(1.-smoothstep(6.,22.,elapsed))*(1.-block);
    float strain=sin(helmetTime*45.)*press*(1.-smoothstep(.85,1.,press));
    float bob=u[4].y*sin(u[4].x);
    float idle=sin(helmetTime*1.9);
    // Cock the wrist as the point comes out of the belt. Reverse
    // smoothly into the guard and yield briefly after steel contact.
    float draw=sin(PI*hand.x);
    float bind=line[7].w;
    float yieldHit=block*smoothstep(.026,.093,bind)*(1.-smoothstep(.093,.263,bind));
    float sweep=sin(PI*reach)*(1.-block);
    float carry=(1.-reach)*(1.-block);
    vec3 touch=edgePoint(1.-bladeFeed());
    vec3 angle=vec3(-.192-stow*1.02-block*.94-.269*reach-.05*press+.01*strain+.192*recoil,
                    -stow*.42+.054*reach+.106*press-.35*recoil+block*.32,
                    .118*reach+.51*block-.74*stow+.058*press+.134*recoil);
    angle+=vec3(-.44,.32,.31)*draw+vec3(.29,-.23,-.09)*sweep;
    angle+=vec3(-.21,.09,.13)*yieldHit+vec3(.071,-.059,.026)*bob*carry;
    rollPair(p.xy,n.xy,angle.x);touch.xy=rot(angle.x)*touch.xy;
    rollPair(p.xz,n.xz,angle.y);touch.xz=rot(angle.y)*touch.xz;
    rollPair(p.yz,n.yz,angle.z);touch.yz=rot(angle.z)*touch.yz;
    vec3 handPos=vec3(.252+.008*bob,-.169+.004*idle+.006*u[4].y*cos(2.*u[4].x),-.421+.004*idle);
    handPos+=vec3(.082,-.32,.16)*stow+vec3(-.056,.063,-.043)*draw;
    handPos+=carry*vec3(.018*bob,-.009*u[4].y,.021*bob+.005*idle);
    if(reach>0.){
        vec3 c=camera(knifeContact.xyz-eye);
        float depth=.676+.13*smoothstep(.6,1.24,c.z)+.018*press;
        vec2 axis=clamp(c.xy/max(.24,c.z),vec2(-.26),vec2(.26));
        vec3 anchor=vec3(axis*depth*focal/1.945,-depth);
        handPos=mix(handPos,anchor-touch,reach);
        handPos+=vec3(.076,-.049,.057)*sweep;
    }
    handPos+=vec3(.077,.061,.118)*recoil+vec3(.042,-.031,.076)*yieldHit;
    float catchBlade=smoothstep(45.,58.,line[4].x)*(1.-smoothstep(61.,77.,line[4].x));
    handPos+=vec3(-.168-.222*catchBlade,.065+line[6].z,.016)*block;
    p+=handPos;
    mat3 basis=mat3(rightDir,upDir,-forwardDir);
    worldPos=eye+basis*p;
    surfaceNormal=basis*n;
    gl_Position=project(vec3(p.xy,-p.z));
    gl_Position.xy*=mix(1.945/focal,1.,block);
}
// Absolute thigh, shin and boot rotations. Share rest pivots with
// skinLeg so a strike on a moving foot lights the correct surface.
void stepLeg(inout vec3 p,inout vec3 n,int id,int leg,vec3 shift){
    int start=923+6*id+leg*3;
    vec4 thigh=line[start],shin=line[start+1],foot=line[start+2];
    float side=leg==0?-1.:1.;
    vec3 hip=vec3(.102*side,.912,0.);
    vec3 knee=vec3(.169*side,.508,-.055*side);
    vec3 ankle=knee-vec3(0.,.408,0.);
    vec3 k=hip+jointTurn(thigh,knee-hip);
    vec3 a=k+jointTurn(shin,ankle-knee);
    float upper=smoothstep(.444,.572,p.y);
    float sole=1.-smoothstep(.122,.17,p.y);
    vec3 calf=k+jointTurn(shin,p-knee);
    vec3 boot=a+jointTurn(foot,p-ankle);
    vec3 legPos=hip+jointTurn(thigh,p-hip);
    p=shift+mix(mix(calf,boot,sole),legPos,upper);
    n=normalize(mix(mix(jointTurn(shin,n),jointTurn(foot,n),sole),jointTurn(thigh,n),upper));
}
void rankLeg(inout vec3 p,inout vec3 n,int leg,vec2 turn,vec4 gait){
    mat2 upper=mat2(turn.y,turn.x,-turn.x,turn.y);
    mat2 lower=rot(radians(gait[leg]));
    vec2 h=vec2(.912,leg==0?.055:-.055);
    vec2 k=h-vec2(.404,0.),a=k-vec2(.408,0.);
    vec2 knee=h+upper*(k-h);
    vec2 ankle=knee+lower*(a-k);
    float top=smoothstep(.444,.572,p.y);
    float toe=1.-smoothstep(.122,.17,p.y);
    p.yz=mix(mix(knee+lower*(p.yz-k),ankle+p.yz-a,toe),h+upper*(p.yz-h),top);
    n.yz=mix(mix(lower*n.yz,n.yz,toe),upper*n.yz,top);
    p.y+=gait.w;
}
void main(){
    kind=int(paint.w*255.+.5);part=int(joint+.5);
    pigment=paint.rgb;localPos=position;wearer=-1;
    vec3 p=position,n=normal;
    if(model==3){playerHand(p,n);return;}
    if(model==2){
        int k=396+4*gl_InstanceID;vec4 hand=line[k+1];
        if(hand.w<=.01){gl_Position=vec4(0.,0.,2.,1.);return;}
        wearer=-2-gl_InstanceID;
        worldPos=hand.xyz+jointTurn(line[k+2],p);
        surfaceNormal=jointTurn(line[k+2],n);
        gl_Position=clipPoint(worldPos);return;
    }
    int slot=model==0?gl_InstanceID:193-gl_InstanceID;
    int id=int(line[468+slot/4][slot%4]);
    wearer=id;
    vec4 root=line[8+id*2],pose=line[9+id*2];
    float seed=hash(float(id)*13.71+3.1);
    float fall=pose.z;
    if(part==14 && fall>0. && line[918].w>0.){
        // Rotate the rigid sword from the orientation at release onto
        // its two simulated ends. Preserve the roll of the cutting edge.
        vec3 butt=vec3(-.220,1.028,.060);
        vec3 axis=jointTurn(line[920],normalize(vec3(-.655,-.799,.370)));
        vec3 dir=normalize(line[919].xyz-line[918].xyz);
        vec4 turn=normalize(vec4(cross(axis,dir),1.+dot(axis,dir)));
        worldPos=line[918].xyz+root.w*jointTurn(turn,jointTurn(line[920],p-butt));
        surfaceNormal=jointTurn(turn,jointTurn(line[920],n));
        gl_Position=clipPoint(worldPos);return;
    }
    int first=id*5;
    vec4 stepPose=bones[first+4];
    float pace=smoothstep(.97,1.63,approachTime)*(1.-smoothstep(4.40,5.04,approachTime));
    if(id==0)pace=max(pace,line[2].y);
    float sash=sin(seconds*2.7+seed*17.);
    // Forearm, sword and shoulder use the same local pivots as skinPoint.
    int jointId=part;
    int rig=890+5*id;
    if(jointId>=12){
        if(jointId==14){
            if(id<5){
                vec3 hilt=vec3(-.34,.881,.128);
                p=hilt+jointTurn(line[rig+3],p-hilt);
                n=jointTurn(line[rig+3],n);
            }
            jointId=12;
        }
        jointId-=10;
        if(id<5){
            vec3 elbow=vec3(jointId==2?-.288:.288,1.124,.016);
            vec4 turn=line[rig+jointId-1];
            p=elbow+jointTurn(turn,p-elbow);
            n=jointTurn(turn,n);
        }
    }
    if(jointId>=1 && jointId<=3){
        vec3 pivot=jointId==1?vec3(0.,1.5,0.):vec3(jointId==2?-.214:.214,1.399,0.);
        vec4 q=bones[first+jointId-1];
        p=pivot+jointTurn(q,p-pivot);n=jointTurn(q,n);
    }else if(part==4 || part==5){
        if(id<5)stepLeg(p,n,id,part-4,line[rig+4].xyz);
        else rankLeg(p,n,part-4,part==4?bones[first+3].xy:bones[first+3].zw,stepPose);
    }else if(part>=6){
        float f=sat((.956-p.y)*1.46);
        p.x+=f*f*(.026*sin(seconds*4.+p.y*6.+seed*21.+float(part))-.039);
        if(id<5){
            // Carry each half of the split coat with the associated
            // thigh. The weighted hem trails at a fraction of its turn.
            float side=smoothstep(-.086,.086,p.x);
            vec3 l=jointTurn(line[923+6*id],vec3(0.,-.404,.055));
            vec3 r=jointTurn(line[926+6*id],vec3(0.,-.404,-.055));
            vec3 drift=mix(l,r,side)+vec3(0.,.404,0.);
            p.xz+=drift.xz*f*.79;
            p.y+=drift.y*f*.43;
            p.z+=f*f*(.021*sash-.087*pace);
        }else p.z+=f*f*.023*sash;
    }
    if(part!=4 && part!=5){
        if(id<5){
            if(jointId<=3){
                vec3 pivot=vec3(0.,.932,0.);
                p=pivot+jointTurn(line[rig],p-pivot);n=jointTurn(line[rig],n);
            }
            p+=line[rig+4].xyz;
        }else{
            float above=jointId>=1 && jointId<=3?1.:smoothstep(.39,1.35,p.y);
            p.xy+=stepPose.zw*vec2(above,1.);
        }
    }
    if(fall>0.){
        int k=2;
        float pivot=.930;
        if(part==4 || part==5){
            k=p.y<.509?0:1;
            pivot=k==0?.093:.509;
        }else if(part>=6 && part<12){
            k=1;pivot=.509;
        }
        vec4 bend=line[915+k];
        mat2 r=mat2(bend.y,bend.x,-bend.x,bend.y);
        vec2 link=r*(p.yz-vec2(pivot,0.))+bend.zw;
        p.yz=k==0?mix(p.yz,link,smoothstep(.103,.251,p.y)):link;
        n.yz=r*n.yz;
    }
    mat2 facing=mat2(pose.y,-pose.x,pose.x,pose.y);
    p.xz=facing*p.xz;n.xz=facing*n.xz;
    worldPos=root.xyz+root.w*p;
    surfaceNormal=n;
    gl_Position=clipPoint(worldPos);
}
