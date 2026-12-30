layout(location=0) in vec3 position;
layout(location=1) in vec3 normal;
layout(location=2) in vec4 paint;
layout(location=3) in float joint;
layout(std140) uniform RidersA {vec4 front[896];};
layout(std140) uniform RidersB {vec4 rear[672];};
uniform int model;
out vec3 localPos;
out vec3 skinPos;
out vec3 worldPos;
out vec3 surfaceNormal;
out vec3 pigment;
flat out int kind;
flat out int kit;
flat out int group;
flat out int bay;
flat out int carrier;
vec4 rider(int idx){
    if(idx<896)return front[idx];
    return rear[idx-896];
}
// Ship 07 is also drawn in cabin coordinates before the player exits.
// Keep each passenger's face and helmet tied to the same seat in both views.
int passengerKit(int ship,int seat){
    return fieldKit(ship==6?seat:seat+3*(ship+2));
}
void main(){
    vec3 p=position,n=normal;
    kit=0;
    bay=gl_InstanceID;
    kind=int(paint.w*255.+.5);
    group=int(joint+.5);
    pigment=paint.rgb;
    localPos=position;
    skinPos=position;
    int part=model%3;
    bool fleet=model>=3;
    bool farView=model>=6;
    carrier=-1;
    float gate=hatch;
    if(fleet){
        if(part==1){
            int id=int(hulls[farView?719-bay:664+bay].x);
            carrier=id/8;bay=id%8;
            kit=passengerKit(carrier,bay);
            if(!wearKit(kit,kind,p,group)){
                gl_Position=vec4(0.,0.,2.,1.);return;
            }
            int k=2*(id*14+group);
            vec4 q=rider(k+1);
            p=jointTurn(q,p)+rider(k).xyz;
            n=jointTurn(q,n);
        }else{
            int count=part==0?6:2;
            int idx=bay/count;
            carrier=int(hulls[farView?726-idx:720+idx].x);
            bay=bay%count;
            gate=hulls[600+carrier].x;
            // A sealed hull only exposes the weather face of its hatch.
            if(gate==0. && hulls[600+carrier].w<.5 && !lostShip(carrier) && boreCount(carrier)==0 && (part==0 || bay!=0)){
                gl_Position=vec4(0.,0.,2.,1.);return;
            }
        }
    }else if(part==1){
        bay=(bay+4)%8;
        kit=passengerKit(6,bay);
        if(!wearKit(kit,kind,p,group)){
            gl_Position=vec4(0.,0.,2.,1.);return;
        }
        int slot=732+2*(bay*14+group);
        vec4 q=u[slot+1];
        p=jointTurn(q,p)+u[slot].xyz;
        n=jointTurn(q,n);
    }
    if(part!=1){
        // The near cabin and the field model share fixtures, pivots, leaves
        // and sill. Work in the descent coordinates until the last transform.
        p.y+=.18;
        if(part==0){
            p.z+=60.95+1.30*float(bay);
            if(group==3){
                vec3 anchor=vec3(sign(p.x)*.893,2.431,60.95+1.3*float(bay)+.286);
                float age=fleet?hulls[hullSlot(carrier)].w:u[965].z;
                float phase=fleet?seconds+float(carrier):cabinTime;
                float sw=sin(phase*4.7+float(bay)*1.3)*.10
                     +(fleet?.36:u[965].y*.58)*sin(age*12.)*exp(-age*2.7);
                mat2 swing=rot(sw);
                p.xy=anchor.xy+swing*(p.xy-anchor.xy);
                n.xy=swing*n.xy;
            }
        }else if(bay==0){
            // Telescoping doors nest behind the two outer armour cheeks.
            if(group==1 || group==2)
                p.x=p.x*(1.-gate*.49)+(group==1?-1.:1.)*1.234*gate;
            if(group==4){
                if(gate<.001){gl_Position=vec4(0.,0.,2.,1.);return;}
                p.z*=gate;
                p.y=.18+(p.y-.18)*gate;
            }
            p.z+=60.3;
        }else{
            if(group==4){gl_Position=vec4(0.,0.,2.,1.);return;}
            p.xz=vec2(0.,68.1)-p.xz;
            n.xz=-n.xz;
        }
        // Sample damage in material space. The door's paint and torn
        // holes travel as one when the two leaves retract.
        skinPos=vec3(-p.x,p.y,64.5-p.z);
        if(part==2 && bay==0 && (group==1 || group==2))skinPos.x=-position.x;
        if(fleet){
            p.xz=vec2(0.,64.5)-p.xz;n.xz=-n.xz;
            if(lostShip(carrier)){
                // Two pressure frames travel with the hatch, four with the
                // centre shell. The forward bulkhead stays with the nose.
                int piece=part==2?(bay==0?2:1):(bay<2?2:0);
                int k=jointSlot(carrier,piece);
                vec4 q=hulls[k+1];
                p=hulls[k].xyz+jointTurn(q,p-hulls[1+piece].xyz);
                n=jointTurn(q,n);
            }else{
                p=shipPoint(carrier,p);
                n=shipTurn(carrier,n);
            }
        }
    }
    if(!fleet && part!=1)p.y+=u[966].x;
    worldPos=p;
    surfaceNormal=n;
    gl_Position=clipPoint(p);
}
