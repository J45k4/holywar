layout(location=0) in vec3 position;
layout(location=1) in vec3 normal;
layout(location=2) in vec4 paint;
layout(location=3) in float joint;
uniform int model;
out vec3 localPos;
out vec3 worldPos;
out vec3 surfaceNormal;
out vec3 pigment;
flat out int kind;
flat out int kit;
flat out int group;
flat out float coverage;
vec3 swing(vec3 v,vec3 axis,float c){
    // Rodrigues rotation between the rest and target barrel directions.
    return v+cross(axis,v)+cross(axis,cross(axis,v))/max(.0001,1.+c);
}
vec3 spin(vec3 v,vec4 q){return v+2.*cross(q.xyz,cross(q.xyz,v)+q.w*v);}
void main() {
    kit=0;
    group=int(joint+.5);
    kind=int(paint.w*255.+.5);
    pigment=paint.rgb;
    localPos=position;
    vec3 n=normal;
    vec3 p=position;
    coverage=1.;
    if(model==1){
        // The last four suits exchange the rifle for a launcher and a
        // spare tube. Both follow the physical weapon and pack if dropped.
        kit=fieldKit(gl_InstanceID);
        if(!wearKit(kit,kind,p,group)){
            gl_Position=vec4(0.,0.,2.,1.);return;
        }
        bool heavy=gl_InstanceID>=8;
        if((group==12 && heavy) || (group>=14 && !heavy)){
            gl_Position=vec4(0.,0.,2.,1.);return;
        }
        if(group>=14)group-=2;
        int slot=384+2*(gl_InstanceID*14+group);
        vec4 q=u[slot+1];
        p=spin(p,q);
        n=spin(n,q);
        p+=u[slot].xyz;
    }
    if(model==2){
        // X and Y in camera space. The open hood's origin coincides with
        // the centre ray at full aim regardless of pitch, recoil and FOV.
        float phase=u[4].x,run=u[4].z,walk=u[4].y;
        float kick=sq(u[4].w);
        float change=sin(PI*u[5].x);
        float bob=sin(phase)*walk;
        float lift=cos(phase*2.)*walk;
        float idle=sin(helmetTime*2.15)*(1.-holdingBreath);
        float freeHand=1.-ads;
        if(group==1)p.y-=pow(change,5.)*.26;
        if(group==2){
            p.y-=.162*change;
            p.z+=.213*change;
        }
        float pitch=freeHand*(-.176+lift*.012+.0037*idle-.10*run+.22*change)+kick*.035;
        float yaw=freeHand*(-.042+.013*bob+.091*run-.087*change);
        float roll=freeHand*(bob*.035-run*.34+change*.89);
        // The field rattles the weapon around its grip. Bracing the
        // optic reduces the excursion and never perturbs the shot ray.
        float tension=fieldLoad*(.16+.84*freeHand);
        pitch+=tension*(.009*sin(helmetTime*94.)+.005*sin(helmetTime*137.));
        yaw+=tension*(.007*sin(helmetTime*113.)+.004*sin(helmetTime*79.));
        roll+=tension*(.013*sin(helmetTime*83.)+.021*interference);
        p.xy=rot(roll)*p.xy;n.xy=rot(roll)*n.xy;
        p.yz=rot(pitch)*p.yz;n.yz=rot(pitch)*n.yz;
        p.xz=rot(yaw)*p.xz;n.xz=rot(yaw)*n.xz;
        p+=mix(vec3(.178+.011*bob+.002*idle-.06*change,-.208+.005*lift-.04*change-.019*run,-.387),
               vec3(0.,-.081,-.189),ads);
        p.z+=.047*kick;
        float lower=smoothstep(.0,.21,planting)+smoothstep(4.62,5.0,fuseSeconds);
        if(calm>0.)lower+=line[6].x+.095*(1.-smoothstep(.0,.69,contactTime))*calm*(1.-ads);
        if(aboard)lower=1.-smoothstep(.54,.975,runOut);
        p.y-=lower*.46;
        p.x+=lower*.11;
        mat3 basis=mat3(rightDir,upDir,-forwardDir);
        worldPos=eye+basis*p;
        surfaceNormal=basis*n;
        gl_Position=project(vec3(p.xy,-p.z));
        gl_Position.xy*=mix(1.945,2.44,ads)/focal;
        return;
    }
    if(model==3){
        if(planting>0.){
            // Carry the case into view and set it down in world space.
            vec3 held=eye+forwardDir*.95-upDir*(.27+.54*(1.-smoothstep(.0,.27,planting)));
            p+=mix(held,chargePos,smoothstep(.31,.88,planting));
        }else p+=chargePos;
    }
    if(model==0){
        p+=spire;
        if(group>=1 && group<=5){
            int i=group-1;
            vec3 center=u[10+i].xyz;
            vec3 a=normalize(u[15+i].xyz);
            vec3 b=normalize(u[25+i].xyz-center);
            vec3 axis=cross(a,b);
            float c=dot(a,b);
            p=center+swing(p-center,axis,c);
            n=swing(n,axis,c);
        }
    }
    if(model==4 || (model==0 && collapsed)){
        int id=kind;
        if(model==0){
            // Replace the intact skin. Each full CAD mount, including
            // its aimed barrel, rotates about its own detached body.
            if((group<1 || group>5) && (group<11 || group>15)){
                gl_Position=vec4(0.,0.,2.,1.);return;
            }
            id=hullCount+(group>10?group-11:group-1);
            p-=spire;
        }
        int slot=732+3*id;
        // Keep the cutaway readable as a large plate passes through the
        // overhead camera. Restore full opacity before it hits the soil.
        if(overheadView){
            vec4 body=u[slot];
            float gap=distance(eye,body.xyz)-body.w;
            float nearLens=1.-smoothstep(.75,3.8,gap);
            coverage=1.-nearLens*smoothstep(.10,2.4,u[slot+2].w);
        }
        vec4 q=u[slot+1];
        p=u[slot].xyz+spin(p-u[slot+2].xyz,q);
        n=spin(n,q);
        // A fallen convex plate may straddle the rally point. Keep its
        // exterior, but never render the inside against the player's
        // face. Each planar triangle has a constant signed eye distance.
        if(model==4 && calm>0.){
            float gap=dot(eye-p,n);
            coverage*=mix(1.,smoothstep(.10,.42,gap),smoothstep(.06,.68,calm));
        }
    }
    worldPos=p;
    surfaceNormal=n;
    gl_Position=clipPoint(p);
}
