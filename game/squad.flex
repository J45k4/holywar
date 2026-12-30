// The same fourteen poses drive drawing, swept hit tests and the initial
// state of a disintegrating suit. World positions in mm, quaternions in
// millionths, local collision boxes and masses from tools/squad.py.
import "../flexscript/libs/game/physics.flex";
import "breakup.flex";
import "launchers.flex";

global squadProfile=0;
global infantry=0;
global unitCount=12;
global kitParts=14;
global rig=0;
global poseScratch=0;
global unitHits=0;
global rifleBreaks=0;
global unitHit=-1;
global partHit=-1;
global hitSpot=0;

fn squadHeader(){
    if !squadProfile {squadProfile=alloc(256);}
    return squadProfile;
}
fn kit(j){return rig+j*56;}
// Root, gait phase, breakup tick, first body ID, quiet ticks, hit point and last
// hard landing. Each piece has a current and a previous position and angle.
fn suitBytes(){return 112+112*kitParts;}
fn trooper(i){return infantry+i*suitBytes();}
fn pieceAt(a,j){return a+112+j*112;}
fn down(a){return load64(a+32)!=0;}
fn initSquad(){
    if !squadProfile || sa_u32(squadProfile+240)!=0x31474952 || sa_u32(squadProfile+244)!=kitParts {return 0;}
    rig=alloc(kitParts*56);
    let j=0;
    while j<kitParts {
        let k=0;
        while k<7 {
            let v=sa_s16(squadProfile+16+16*j+2*k);
            if k>=3 && v<=0 {return 0;}
            store64(kit(j)+8*k,v);k=k+1;
        }
        j=j+1;
    }
    infantry=gr_zero(alloc(suitCount()*suitBytes()),suitCount()*suitBytes());
    poseScratch=alloc(512);hitSpot=alloc(24);
    if !initLaunchers() {return 0;}
    initDebris();
    return 1;
}
fn axisQ(out,axis,angle){
    game_vector(out,0,0,0);
    store64(out+axis*8,fixed3_sin(angle/2));
    store64(out+24,fixed3_cos(angle/2));
    return out;
}
fn composeQ(out,a,b){
    let x=game_x(a);let y=game_y(a);let z=game_z(a);let w=load64(a+24);
    let u=game_x(b);let v=game_y(b);let r=game_z(b);let s=load64(b+24);
    game_vector(out,(w*u+x*s+y*r-z*v)/1000000,(w*v+y*s+z*u-x*r)/1000000,
        (w*r+z*s+x*v-y*u)/1000000);
    store64(out+24,(w*s-x*u-y*v-z*r)/1000000);return out;
}
// v' = v + 2 q.xyz cross (q.xyz cross v + q.w v).
fn turnVector(out,q,x,y,z,sign){
    let a=game_x(q);let b=game_y(q);let c=game_z(q);let w=load64(q+24)*sign;
    let u=(b*z-c*y+w*x)/1000;let v=(c*x-a*z+w*y)/1000;let r=(a*y-b*x+w*z)/1000;
    return game_vector(out,x+(b*r-c*v)/500000000,y+(c*u-a*r)/500000000,z+(a*v-b*u)/500000000);
}
fn offsetPose(out,anchor,q,x,y,z){
    turnVector(out,q,x,y,z,1);
    game_vector(out,game_x(out)+game_x(anchor),game_y(out)+game_y(anchor),game_z(out)+game_z(anchor));
}
fn attachPiece(a,j,anchor,q,x,y,z){
    let p=pieceAt(a,j);let r=suitBox(a,j);
    gr_copy(p+56,p,56);
    offsetPose(p,anchor,q,game_x(r)-x,game_y(r)-y,game_z(r)-z);
    gr_copy(p+24,q,32);
    if game_abs(game_z(p)-game_z(p+56))>3000 {gr_copy(p+56,p,56);}
}
// Solve each leg to place a boot in stance or swing, then rotate the
// three rigid models around the hip, knee and ankle pivots.
fn runningLeg(a,side,hip,heading,phase,height){
    let j=2;if side>0 {j=5;}
    let swing=game_clamp((phase-126000)*180000/234000,0,180000);
    let z= -360+720*phase/126000;
    if phase>126000 {z=(360*fixed3_cos(swing)+170*fixed3_sin(2*swing))/1000000;}
    let ankle=98+fixed3_sin(swing)*(300+125*fixed3_cos(swing)/1000000)/1000000;
    let leg=fixed3_atan2_mdeg(-z,height-ankle);
    let span=game_min(880,fixed3_root((height-ankle)*(height-ankle)+z*z));
    let bend=fixed3_atan2_mdeg(fixed3_root(880*880-span*span),span);
    let toe= -fixed3_sin(swing)*(47555+24064*fixed3_cos(swing)/1000000)/1000000;
    let joint=poseScratch+232;let knee=joint+24;let foot=knee+24;
    let q=foot+24;let local=q+32;
    offsetPose(joint,hip,heading,108*side,0,0);
    composeQ(q,heading,axisQ(local,0,leg+bend));
    attachPiece(a,j,joint,q,side*108,980,0);
    offsetPose(knee,joint,q,0,-440,0);
    composeQ(q,heading,axisQ(local,0,leg-bend));
    attachPiece(a,j+1,knee,q,side*108,540,0);
    offsetPose(foot,knee,q,0,-440,0);
    composeQ(q,heading,axisQ(local,0,toe));
    attachPiece(a,j+2,foot,q,side*108,100,0);
}
fn runTrooper(i,a){
    if i>=firstGunner {return poseLauncher(i,a);}
    let side= -1;if i%2 {side=1;}
    let seed=(i*347+131)%1000;
    let speed=3100+seed;
    let x=side*(5100+seed*22);let z=46000-i*2000+(i*3745)%5000;
    if !i {z=56910;speed=3300;}
    if i==1 {z=49000;}
    if i==2 {z=39100;}
    if i==3 {x=19900;z=38000;}
    if i==6 {z=41500;}
    // Outside the opening ramp the assault is already moving. Run the
    // same gait up to the exact first battlefield pose from negative time.
    let when=tick;
    let travel=(110000-z+when*speed/60)%136000;
    let turn=game_clamp((travel-78000)/24,0,1000);
    turn=turn*turn*(3000-2*turn)/1000000;
    let yaw=side*(4580+40*turn);
    // The nearest three runners cross the central approach, then split
    // around the shield. Their routes are independent of player and guns.
    if i<3 {
        let run=game_clamp(travel-(110000-z),0,22000);
        let start=2110;let rate=31;
        if i==1 {start=2600;}
        if i==2 {start=2180;rate=26;}
        x=side*(start-run*rate/100-turn*15);
        if run>0 && run<22000 {yaw= -side*fixed3_atan2_mdeg(rate,100);}
        else {yaw= -side*turn*40;}
    }else{
        x=x+side*(fixed3_sin((travel*12)%360000)*400/1000000+turn*(15000+8*seed)/1000);
    }
    z=110000-travel;
    game_vector(a,x,terrainAt(x,z),z);
    let phase=(when*(9170+seed*26/10)+i*181521+360000*32)%360000;
    store64(a+24,phase);
    runningPose(a,-yaw,phase);
}
fn runningPose(a,angle,phase){
    let heading=poseScratch;let spine=heading+32;let swing=spine+32;let tmp=swing+32;
    let hip=tmp+32;let shoulder=hip+24;
    axisQ(heading,1,angle);
    let height=874-33*fixed3_cos(phase*2-114600)/1000000;
    offsetPose(hip,a,heading,29*fixed3_sin(phase+34400)/1000000,height,0);
    composeQ(spine,heading,axisQ(tmp,0,-9740+1432*fixed3_sin(phase*2)/1000000));
    composeQ(spine,spine,axisQ(tmp,1,-6589*fixed3_cos(phase)/1000000));
    attachPiece(a,0,hip,spine,0,980,0);
    attachPiece(a,1,hip,spine,0,980,0);
    attachPiece(a,13,hip,spine,0,980,0);
    offsetPose(shoulder,hip,spine,0,410,0);
    composeQ(swing,spine,axisQ(tmp,0,4412*fixed3_cos(phase+28650)/1000000));
    let j=8;while j<=12 {attachPiece(a,j,shoulder,swing,0,1390,0);j=j+1;}
    runningLeg(a,-1,hip,heading,phase,height);
    runningLeg(a,1,hip,heading,(phase+180000)%360000,height);
}
fn resetSquad(){
    unitHits=0;rifleBreaks=0;unitHit= -1;partHit= -1;debrisFaults=0;
    resetDebris();
    let i=0;
    while i<unitCount {
        let a=trooper(i);store64(a+32,0);store64(a+40,0);store64(a+48,0);store64(a+104,-1000);
        game_vector(a+80,0,0,0);
        if i>=firstGunner {store64(launcher(i),-10000);}
        runTrooper(i,a);
        let j=0;
        while j<kitParts {
            let p=pieceAt(a,j);gr_copy(p+56,p,56);j=j+1;
        }
        i=i+1;
    }
}
fn stepSquad(){
    if unitHits {stepPieces();}
    let i=0;
    while i<unitCount {
        let a=trooper(i);
        if !down(a) {runTrooper(i,a);}
        i=i+1;
    }
}

// Slab intersection in a moving part's own axes. Moving tracers end at
// their terrain-clipped time. A rifle ray uses the instantaneous pose.
fn partEntry(p,box,from,to,until){
    let u=poseScratch;let v=u+24;
    let previous=p;let end=1000000;
    if until {previous=p+56;end=until;}
    let x=game_x(from)-game_x(previous);let y=game_y(from)-game_y(previous);let z=game_z(from)-game_z(previous);
    let ex=game_x(to)-axisAt(previous,p,end);
    let ey=game_y(to)-axisAt(previous+8,p+8,end);
    let ez=game_z(to)-axisAt(previous+16,p+16,end);
    let q=p+24;
    if until {
        // Approximate rotation over one tick at closest centre approach.
        // Constant translation is swept exactly in this moving frame.
        let along=x*(x-ex)+y*(y-ey)+z*(z-ez);
        let t=game_clamp(along*end/game_max(1,dist2(ex-x,ey-y,ez-z)),0,end);
        q=rotationAt(v+24,q,t);
    }
    turnVector(u,q,x,y,z,-1);
    turnVector(v,q,ex,ey,ez,-1);
    return boxEntry(u,v,box);
}
fn boxEntry(u,v,box){
    let enter=0;let leave=1000000;let k=0;
    while k<24 {
        let start=load64(u+k);let delta=load64(v+k)-start;let half=load64(box+24+k);
        if !delta {
            if game_abs(start)>half {return -1;}
        }else{
            let lo=(-half-start)*1000000/delta;let hi=(half-start)*1000000/delta;
            enter=game_max(enter,game_min(lo,hi));leave=game_min(leave,game_max(lo,hi));
            if enter>leave {return -1;}
        }
        k=k+8;
    }
    return enter;
}
fn hitTrooper(from,to,until){
    if state!=LIVE {return 0;}
    let high=game_y(from)>3000 && game_y(to)>3000;
    if high && !unitHits && !airActive {return 0;}
    let x=game_x(from);let z=game_z(from);
    let left=game_min(x,game_x(to))-1250;let right=game_max(x,game_x(to))+1250;
    let near=game_min(z,game_z(to))-1250;let far=game_max(z,game_z(to))+1250;
    let first=1000001;let i=0;let target=0;let part=0;
    let count=combatants();
    while i<count {
        let a=trooper(i);
        let loose=down(a);
        let fallen=i>=unitCount && load64(manifestAt(i-unitCount))==FALLEN;
        if !fallen && (loose || ((!high || i>=unitCount) && game_x(a)>left && game_x(a)<right && game_z(a)>near && game_z(a)<far)) {
            let j=0;
            while j<kitParts {
                let p=pieceAt(a,j);
                if !loose || (game_x(p)>left && game_x(p)<right && game_z(p)>near && game_z(p)<far) {
                    let t=partEntry(p,suitBox(a,j),from,to,until);
                    // A penetrating round which starts inside an already
                    // separated part has delivered its impulse on entry.
                    if t>=0 && t<first && !(loose && until && !t) {first=t;target=i;part=j;}
                }
                j=j+1;
            }
        }
        i=i+1;
    }
    if first>1000000 {return 0;}
    game_vector(hitSpot,axisAt(from,to,first),axisAt(from+8,to+8,first),axisAt(from+16,to+16,first));
    if down(trooper(target)) {
        strikePiece(trooper(target),part,from,to,until!=0);
        return 1;
    }
    if until && target>=unitCount && load64(manifestAt(target-unitCount))==ON_DECK {
        let id=target-unitCount;
        return fellRider(id/crewCount,id%crewCount,from,to,part);
    }
    unitHit=target;partHit=part;
    let instant=1000000;
    if until {instant=first*until/1000000;}else{rifleBreaks=rifleBreaks+1;}
    unitHits=unitHits+1;
    if target>=unitCount {passengerHits=passengerHits+1;}
    breakSuit(trooper(unitHit),from,to,instant,until!=0);
    return 1;
}
