import "guard_fall.flex";
import "guard_steps.flex";

// The same joint poses drive the visible mesh and the personal field.
// Fourteen capsules and a low cone over the brim, in world mm.
global bodyPoses=0;
global fighters=0;
global bodyScratch=0;
global volumes=0;
global volumeCount=15;
global guardLimb= -1;
global guardIndex= -1;
global guardDepth=0;
fn guardPoseAt(id){return bodyPoses+id*176;}
fn fieldPart(i){return volumes+64*i;}
fn resetBodies(){
    if !bodyPoses {
        bodyPoses=alloc(guardCount*176);bodyScratch=alloc(160);
        fighters=alloc(vanguard*fighterBytes());
        volumes=alloc(64*volumeCount);
    }
    gr_zero(bodyPoses,guardCount*176);resetFall();
    guardIndex= -1;guardDepth=0;guardLimb= -1;
}
fn composeLimb(out,pitch,yaw,roll){
    let tmp=bodyScratch;
    axisQ(out,0,pitch);
    composeQ(out,axisQ(tmp,1,yaw),out);
    composeQ(out,axisQ(tmp,2,roll),out);
}
// On a parry let the blades bind for two ticks, then beat the
// sword wide. The longer recovery exposes the guard's breastplate.
fn deflection(){
    let dt=tick-clashTime;
    return easeFlight(dt-2,15)-easeFlight(dt-38,42);
}
fn braceGuard(id,pose,idle,wind,gait,t){
    let rig=fighterPose(id);
    let intent=guardIntent(id);
    let cover=easeFlight(t-2,33)-easeFlight(t-43,11);
    let ready=intent*(1000-easeFlight(t,41)+easeFlight(t-69,25))/1000;
    let passed=easeFlight(t-63,11)-easeFlight(t-74,20);
    let beaten=0;
    if !id {beaten=deflection();ready=ready*(1000-beaten)/1000;}
    let press=0;
    if bladeTarget==id {
        press=easeFlight(bladeTravel,thrustTicks);
    }
    // A hit knocks the upper body away from the contact. Leave the feet
    // planted. Using last tick's hits keeps hit-testing independent of
    // the renderer and of the order in which contacts are evaluated.
    let kick=0;let twist=0;let i=0;
    while i<hitSlots {
        let m=guardHit(i);let dt=tick-load64(m+24);
        if dt>0 && dt<22 && load64(m+56)==id {
            let pulse=easeFlight(dt,4)-easeFlight(dt-4,18);
            let arm=load64(m+96);
            let side=1;if arm==5 || arm==6 || arm>=12 {side= -1;}
            kick=kick+pulse;twist=twist+side*pulse;
        }
        i=i+1;
    }
    kick=game_min(1450,kick);twist=game_clamp(twist,-1000,1000);
    // The rear hip loads first. Shoulders unwind ahead of the elbow,
    // with the point trailing the wrist. The free arm balances the cut.
    let load=easeFlight(t-4,22)-easeFlight(t-35,19);
    let sweep=easeFlight(t-60,11)-easeFlight(t-71,21);
    let recoil=0;
    if !id {recoil=easeFlight(tick-clashTime-1,9)-easeFlight(tick-clashTime-10,23);}
    let pitch=4*ready+2*cover+6*passed-3*kick-10*press-6*beaten-6*load+6*sweep-5*recoil;
    let yaw= -14*ready-11*cover+19*passed+4*twist-6*press-23*beaten-17*load+12*sweep-5*gait;
    let roll= -2*ready-3*cover+2*passed+3*twist+2*press+6*beaten+3*load+4*sweep+3*recoil;
    composeLimb(rig,pitch,yaw,roll);
    // Keep eyes on the player while the shoulders turn. Glance down
    // at the point, and pull the open hand in to guard the ribs.
    composeLimb(pose,2360+idle*2+gait*2+ready+2*kick+21*press+7*load-8*recoil,
                wind*3-yaw*4/5-9*recoil,-1170-roll/2);
    composeLimb(rig+32,-44*ready-40*cover-3*wind-9*press-28*load-16*recoil,
                8*ready+11*cover-6*load+4*sweep,-4*ready-10*load);
    composeLimb(rig+64,-6*idle-104*intent+22*cover+12*press+57*beaten+28*load-8*sweep,
                -37*intent-9*cover-13*press+16*load,2*intent+9*load+8*recoil);
    let lag=easeFlight(t-19,19)-easeFlight(t-46,9);
    composeLimb(rig+96,-17*ready-19*cover-17*press-15*lag+19*sweep-29*recoil,
                -9*ready-8*cover-13*lag+20*sweep,3*ready-9*press+8*load-17*recoil);
}
fn rankHeading(id){return -marchYaw+((id*379+47)%1000-500)*32;}
// Generate from the fixed simulation tick. A hit before the end of the
// tick and the render pass both reuse the exact same solved stance.
fn poseGuard(id){
    let pose=guardPoseAt(id);let a=guardAt(id);
    if load64(pose+160)==tick+1 {return pose;}
    store64(pose+160,tick+1);
    if load64(a+56) {return relaxGuard(id,pose);}
    let gait=0;
    let seed=(id*379+47)%1000-500;
    let idle=fixed3_sin((tick*(1540+seed/3)+id*55701)%360000)/1000;
    let wind=fixed3_sin((tick*2038+id*78159)%360000)/1000;
    let yaw=rankHeading(id);
    let opponent=player;
    if id<vanguard {
        let face=fixed3_atan2_mdeg(game_x(player)-game_x(a),game_z(player)-game_z(a));
        yaw= -marchYaw+shortTurn(face+marchYaw)*easeFlight(12500-planarDistance(player,a),6900)/1000;
        let j=guardOpponent(id);
        if j>=0 {
            opponent=escortSuit(j);
            let face=fixed3_atan2_mdeg(game_x(opponent)-game_x(a),game_z(opponent)-game_z(a));
            yaw=yaw+((face-yaw+540000)%360000-180000)*easeFlight(approachTicks-281-j*16,116)/1000;
        }
    }
    let t=0;
    if id<vanguard {
        t=guardStroke(id);
        gait=guardFeet(id,yaw,t);
    }
    store64(pose+168,yaw);
    composeLimb(pose,2360+idle*2+gait*2,wind*3,-1170+seed*4);
    let pitch=12400-gait*14-seed*7+idle*2;
    let twist= -4270+idle*3+seed*9;
    let roll= -4560-wind*2;
    if t {
        // Dip, draw back, hold the high guard, then release into a
        // diagonal cut. Contact uses the transformed cutting edge.
        let dip=easeFlight(t,9)-easeFlight(t-9,15);
        let windup=easeFlight(t-9,26)-easeFlight(t-38,16);
        let cock=easeFlight(t-3,36)-easeFlight(t-42,12);
        let up=easeFlight(t-8,32);
        let cut=easeFlight(t-47,19);
        let through=easeFlight(t-66,9);
        let rest=easeFlight(t-75,19);
        pitch=pitch+(-90000-pitch)*up/1000+17*cock+34*cut+42*through+(pitch+14000)*rest/1000;
        twist=twist+(-23000-twist)*up/1000+75*cut-7*through+(twist-45000)*rest/1000;
        roll=roll+(-25000-roll)*up/1000+30*cut-13*through+(roll+8000)*rest/1000;
        pitch=pitch+15*dip-8*windup;
        twist=twist-13*windup;roll=roll-10*windup;
        // A swordsman standing on the rim cuts downhill. Adjust the
        // real arc at the shoulder before the two blades meet.
        let slope=fixed3_atan2_mdeg(game_y(a)-game_y(opponent),planarDistance(a,opponent));
        pitch=pitch+game_clamp((slope+540000)%360000-180000,-19000,19000)*(up-rest)/1000;
    }
    if !id && counterBlocks {
        let knocked=deflection();
        let spring=easeFlight(tick-clashTime-2,9)-easeFlight(tick-clashTime-11,22);
        pitch=pitch+(-13500-pitch)*knocked/1000-29*spring;
        twist=twist+(-34500-twist)*knocked/1000;
        roll=roll+(-33000-roll)*knocked/1000;
    }
    composeLimb(pose+32,pitch,twist,roll);
    let balance=0;
    if id<vanguard {balance=guardIntent(id)+easeFlight(t-2,32)-easeFlight(t-34,18);}
    composeLimb(pose+64,7100+gait*15+seed*6-18*balance,3150+wind*4-seed*5+4*balance,
                3490+idle*3+3*balance);
    store64(pose+144,gait*28+seed*24);store64(pose+152,0);
    if id<vanguard {braceGuard(id,pose,idle,wind,gait,t);}
    else {rankStance(pose,id);}
    return pose;
}
// Apply the articulated part's rigid transformation, then height and
// heading. The pivots are in the bind pose in tools/wardens.py.
fn skinPoint(dst,id,part,x,y,z){
    let pose=guardPoseAt(id);let a=guardAt(id);
    let rig=fighterPose(id);
    if part>=12 {
        if part==14 {
            if id<vanguard {
                turnVector(dst,rig+96,x+340,y-881,z-128,1);
                x=game_x(dst)-340;y=game_y(dst)+881;z=game_z(dst)+128;
            }
            part=12;
        }
        part=part-10;
        if id<vanguard {
            let elbow=(part*2-5)*288;
            turnVector(dst,rig+32*(part-1),x-elbow,y-1124,z-16,1);
            x=game_x(dst)+elbow;y=game_y(dst)+1124;z=game_z(dst)+16;
        }
    }
    if part>=1 && part<=3 {
        let dx=0;let dy=1500;
        if part>=2 {dx=(part*2-5)*214;dy=1399;}
        turnVector(dst,pose+32*(part-1),x-dx,y-dy,z,1);
        x=game_x(dst)+dx;y=game_y(dst)+dy;z=game_z(dst);
    }
    if part==4 || part==5 {
        if id<vanguard {skinLeg(dst,id,part*2-9,x,y,z);}
        else {rankLeg(dst,pose,part-4,x,y,z);}
        x=game_x(dst);y=game_y(dst);z=game_z(dst);
    }else if id<vanguard {
        turnVector(dst,rig,x,y-932,z,1);
        x=game_x(dst)+load64(rig+128)/1000;
        y=game_y(dst)+932+load64(rig+136)/1000;
        z=game_z(dst)+load64(rig+144)/1000;
    }else{
        let body=easeFlight(y-390,960);
        if part>=1 && part<=3 {body=1000;}
        x=x+body*load64(pose+144)/1000000;
        y=y+load64(pose+152)/1000;
    }
    if load64(a+56) {
        let slot=2;let pivot=930;
        if part==4 || part==5 {
            slot=1;pivot=509;
            if y<509 {slot=0;pivot=93;}
        }
        let hinge=fallRig+slot*32;
        let s=load64(hinge);let c=load64(hinge+8);let dy=y-pivot;
        y=(load64(hinge+16)*1000+dy*c-z*s)/1000000;
        z=(load64(hinge+24)*1000+dy*s+z*c)/1000000;
    }
    let yaw=load64(pose+168);let s=fixed3_sin(yaw);let c=fixed3_cos(yaw);
    let scale=load64(a+40);
    game_vector(dst,game_x(a)+(x*c+z*s)*scale/1000000000,game_y(a)+y*scale/1000,
                    game_z(a)+(z*c-x*s)*scale/1000000000);
}
fn coverPart(i,id,part,x,y,z,ex,ey,ez,r){
    let b=fieldPart(i);
    skinPoint(b,id,part,x,y,z);
    skinPoint(b+32,id,part,ex,ey,ez);
    store64(b+24,r*load64(guardAt(id)+40)/1000);
    store64(b+56,1000);
}
fn fitField(id){
    poseGuard(id);
    coverPart(0,id,1,0,1510,17,0,1662,22,164);
    coverPart(1,id,1,0,1698,9,0,1946,9,366);
    store64(fieldPart(1)+56,-1000);
    coverPart(2,id,0,0,936,12,0,1294,10,242);
    coverPart(3,id,0,-203,1368,0,203,1368,0,181);
    coverPart(4,id,0,0,737,0,0,956,0,253);
    let j=0;
    while j<2 {
        let d=j*2-1;let p=2+j;let k=5+j*2;
        let wrist=128-j*47;
        coverPart(k,id,p,d*230,1399,0,d*288,1124,16,146);
        coverPart(k+1,id,p+10,d*288,1124,16,d*340,866,wrist,125);
        p=4+j;k=9+j*3;
        let z= -d*55;
        coverPart(k,id,p,d*102,912,0,d*169,508,z,158);
        coverPart(k+1,id,p,d*169,513,z,d*169,122,z,134);
        coverPart(k+2,id,p,d*169,93,z-15,d*169,93,z+134,115);
        j=j+1;
    }
}
// Intersect the perpendicular projection with the cylinder, then
// test the hemispherical ends. Direction components are millionths.
fn fieldBall(x,y,z,dx,dy,dz,r){
    let rate=game_max(1,fixed3_root(dist2(dx,dy,dz)));
    let along=(x*dx+y*dy+z*dz)/rate;
    let disc=r*r-dist2(x,y,z)+along*along;
    if disc<0 || along<0 {return 1000000;}
    return game_max(0,along-fixed3_root(disc))*1000000/rate;
}
// A finite cone from the lower lip to the crown, oriented with the
// head. Test both quadratic roots and the disc under the brim.
fn brimRay(b,x,y,z,dx,dy,dz,r){
    let u=game_x(b+32)-game_x(b);let v=game_y(b+32)-game_y(b);let w=game_z(b+32)-game_z(b);
    let span=fixed3_root(dist2(u,v,w));
    x=x+u;y=y+v;z=z+w;
    let h=(x*u+y*v+z*w)/span;let dh=(dx*u+dy*v+dz*w)/span;
    let k=1000+r*r*1000/(span*span);
    let a=(dist2(dx,dy,dz)-dh*dh*k/1000)/1000000;
    let mid=(dx*x+dy*y+dz*z-h*dh*k/1000)/1000;
    let c=dist2(x,y,z)-h*h*k/1000;
    let disc=mid*mid-a*c;
    let near=1000000;
    if dh>0 && h>=span {
        let t=(h-span)*1000000/dh;
        if dist2(x-u-dx*t/1000000,y-v-dy*t/1000000,z-w-dz*t/1000000)<=r*r {near=t;}
    }
    if disc>=0 && a {
        let root=fixed3_root(disc);
        let side= -1;
        while side<=1 {
            let t=(mid+side*root)*1000/a;
            let at=h-dh*t/1000000;
            if t>=0 && t<near && at>=0 && at<=span {near=t;}
            side=side+2;
        }
    }
    return near;
}
fn volumeRay(b,from,dx,dy,dz){
    let x=game_x(b)-game_x(from);let y=game_y(b)-game_y(from);let z=game_z(b)-game_z(from);
    let r=load64(b+24);
    if load64(b+56)<0 {return brimRay(b,x,y,z,dx,dy,dz,r);}
    let u=game_x(b+32)-game_x(b);let v=game_y(b+32)-game_y(b);let w=game_z(b+32)-game_z(b);
    let span=dist2(u,v,w);
    let off=x*u+y*v+z*w;let speed=dx*u+dy*v+dz*w;
    let t=fieldBall(x-off*u/span,y-off*v/span,z-off*w/span,
                    dx-speed*u/span,dy-speed*v/span,dz-speed*w/span,r);
    if t<1000000 {
        let side=t*speed/1000000-off;
        if side>=0 && side<=span {return t;}
    }
    return game_min(fieldBall(x,y,z,dx,dy,dz,r),fieldBall(x+u,y+v,z+w,dx,dy,dz,r));
}
fn armourRay(i,from,dx,dy,dz){
    fitField(i);
    let j=0;
    while j<volumeCount {
        let t=volumeRay(fieldPart(j),from,dx,dy,dz);
        if t<guardDepth {guardDepth=t;guardIndex=i;guardLimb=j;}
        j=j+1;
    }
}
fn guardRay(from,dx,dy,dz,limit){
    let i=0;guardDepth=limit;guardIndex= -1;guardLimb= -1;
    let extent=companies*companyPitch/2+companyRows*rowPitch+19000;
    if planarDistance(from,guardAt(0))>limit+extent {return 0;}
    while i<guardCount {
        if i>=vanguard && !((i-vanguard)%companySize()) && outsideCompany(i,from,guardDepth) {
            i=i+companySize();
        }else{
            let a=guardAt(i);
            let x=game_x(a)-game_x(from);let y=game_y(a)+1000-game_y(from);let z=game_z(a)-game_z(from);
            let along=(x*dx+y*dy+z*dz)/1000000;
            if along> -1300 && along<guardDepth+1300 && !load64(a+56) &&
               dist2(x,y,z)-along*along<1300*1300 {
                armourRay(i,from,dx,dy,dz);
            }
            i=i+1;
        }
    }
    return guardIndex>=0;
}
fn armourNormal(n,id,at){
    fitField(id);
    let b=fieldPart(guardLimb);
    let x=game_x(at)-game_x(b);let y=game_y(at)-game_y(b);let z=game_z(at)-game_z(b);
    let u=game_x(b+32)-game_x(b);let v=game_y(b+32)-game_y(b);let w=game_z(b+32)-game_z(b);
    let t=game_clamp((x*u+y*v+z*w)*1000/game_max(1,dist2(u,v,w)),0,1000);
    x=x-u*t/1000;y=y-v*t/1000;z=z-w*t/1000;
    if load64(b+56)<0 {
        if t<15 {x= -u;y= -v;z= -w;}
        else {
            let taper=load64(b+24)*load64(b+24)*(1000-t)/dist2(u,v,w);
            x=x+u*taper/1000;y=y+v*taper/1000;z=z+w*taper/1000;
        }
    }
    let r=game_max(1,fixed3_root(dist2(x,y,z)));
    return game_vector(n,x*1000000/r,y*1000000/r,z*1000000/r);
}
