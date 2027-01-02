// Shoulder-space targets in mm. Each hand has its own elbow plane, so
// the weapon can ride, kick and be slung without rotating the entire
// upper body as a single piece. See tools/kit_pose.py for rest pivots.
fn fitSleeve(a,shoulder,spine,side,palm,flare){
    let pivot=ikScratch+112;let mid=pivot+24;let elbow=mid+24;
    let turn=elbow+24;let q=turn+32;
    let j=8;let x=side*194;
    let ex= -185;let ey=1173;let ez= -258;
    let hx=24;let hy=1272;let hz= -451;
    let upper=317;let lower=301;
    if side>0 {
        j=9;ex=251;ey=1097;ez= -118;hx=166;hy=1251;hz= -302;
        upper=312;lower=254;
    }
    let dx=game_x(palm)-x;let dy=game_y(palm);let dz=game_z(palm)+27;
    middleJoint(mid,dx,dy,dz,upper,lower,side*flare,-860,693);
    offsetPose(pivot,shoulder,spine,x,0,-27);
    alignBone(turn,ex-x,ey-1390,ez+27,game_x(mid),game_y(mid),game_z(mid));
    composeQ(q,spine,turn);attachPiece(a,j,pivot,q,x,1390,-27);
    offsetPose(elbow,pivot,q,ex-x,ey-1390,ez+27);
    alignBone(turn,hx-ex,hy-ey,hz-ez,dx-game_x(mid),dy-game_y(mid),dz-game_z(mid));
    composeQ(q,spine,turn);attachPiece(a,j+2,elbow,q,ex,ey,ez);
}
// Carry the actual rifle by the stock. The first draw sample starts
// at its last carried transform and arcs clear of the right pauldron.
fn carryRifle(a,shoulder,spine,pitch,across,roll,rise,kick,draw){
    let centre=ikScratch;let rot=centre+24;let temp=rot+32;let stowed=ikScratch+248;
    axisQ(rot,1,across);
    composeQ(rot,rot,axisQ(temp,0,pitch));
    composeQ(rot,rot,axisQ(temp,2,roll));
    turnVector(centre,rot,0,-32,-312,1);
    let x=131+game_x(centre);let y=rise+game_y(centre);let z= -95+kick+game_z(centre);
    if draw {
        let arc=fixed3_sin(draw*180)*322/1000000;
        x=gaitMix(x,72,draw)+arc;
        y=gaitMix(y,-166,draw)-arc/3;
        z=gaitMix(z,241,draw);
        axisQ(stowed,2,31000);composeQ(stowed,stowed,axisQ(temp,0,-93000));
        loosen(stowed,rot,draw);gr_copy(rot,stowed,32);
    }
    game_vector(centre,x,y,z);
    mountWeapon(a,shoulder,spine,centre,rot);
}
fn mountWeapon(a,shoulder,spine,centre,rot){
    let p=pieceAt(a,12);
    gr_copy(p+56,p,56);
    offsetPose(p,shoulder,spine,game_x(centre),game_y(centre),game_z(centre));
    composeQ(p+24,spine,rot);
    if game_abs(game_z(p)-game_z(p+56))>3000 {gr_copy(p+56,p,56);}
}
// These targets are on the fore-end and the rear grip of the rifle.
fn gripAt(side){
    let palm=ikScratch+88;
    if side<0 {offsetPose(palm,ikScratch,ikScratch+24,-32,-24,-107);}
    else {offsetPose(palm,ikScratch,ikScratch+24,23,-60,99);}
    return palm;
}
fn rifleArms(a,shoulder,spine,flare){
    fitSleeve(a,shoulder,spine,-1,gripAt(-1),flare);
    fitSleeve(a,shoulder,spine,1,gripAt(1),flare);
}
