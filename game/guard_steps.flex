// The front five have independent hip, knee and ankle joints per leg.
// The first 5 vec4s live next to the waist and arms in Line, the last
// six follow the fallen sword. Preserve the same layout through a fall.
fn fighterBytes(){return 352;}
fn fighterPose(id){return fighters+fighterBytes()*id;}
fn guardLeg(id,side){return fighterPose(id)+160+(side+1)*48;}
fn guardIntent(id){
    if !id {return guardReady;}
    return easeFlight(approachTicks-286-id*31,65)*(512+id*57)/1000;
}
fn guardStroke(id){
    if !id {
        if parriedAt {return parriedAt;}
        return counter;
    }
    return fileAttack(id);
}
fn guardFeet(id,angle,t){
    let a=guardAt(id);let g=guardWalk(id);
    let intent=guardIntent(id);let beaten=0;if !id {beaten=deflection();}
    let coil=easeFlight(t-2,33)-easeFlight(t-40,15);
    let drive=(easeFlight(t-39,19)-easeFlight(t-65,26))*(1000-beaten)/1000;
    let press=0;if bladeTarget==id {press=easeFlight(bladeTravel,thrustTicks);}
    // Set the stance before the cut. Lift the leading foot as the arm
    // loads, land just ahead of the blade and recover onto the back leg.
    let stride=easeFlight(t-19,19)-easeFlight(t-60,18);
    let width=156+(intent*75+coil*15)/1000;
    let lead=57+intent*111/1000+stride*78/1000;
    let plant=strideFeet(g,a,angle,id+1,load64(a+40),1,width,lead);
    // A render can still settle the feet behind the debrief. Only
    // footsteps taken during the live encounter belong in the mix.
    if plant && engagement>65 && onMarch() {
        worldSound(32+(id+engagement/23)%6,g+128,84+drive/7,731+id*37);
    }
    let balance=load64(g+168);let pace=game_min(1000,load64(g+160)*60);
    let sway=(balance*43+coil*29-drive*51+beaten*42+press*20)/1000;
    let weight=(drive*84-coil*47-beaten*78-press*37)/1000;
    let y=897+pace*(load64(g+344)*29-30600)/1000000;
    y=y-(intent*41+coil*26+drive*43+beaten*23+press*19)/1000;
    let pelvis=placePelvis(g,1,sway,y,weight);
    let delta=fighterPose(id)+128;
    game_vector(delta,1000*game_x(pelvis),1000*(game_y(pelvis)-912),1000*game_z(pelvis));
    let gait=load64(g+184)*pace/1000;
    store64(delta+24,gait*1000);
    legTurns(guardLeg(id,-1),g,-1,1);
    legTurns(guardLeg(id,1),g,1,1);
    return gait;
}
// The waiting ranks carry a little weight on bent knees. Keep both
// soles planted as the torso shifts above them and the head scans.
fn rankStance(pose,id){
    let bend=4900+(id*2257)%5420;
    let c=fixed3_cos(bend);let s= -fixed3_sin(bend);
    game_vector(pose+96,s,c,s);store64(pose+120,c);
    store64(pose+128,bend*1000);store64(pose+136,bend*1000);
    store64(pose+152,812*c/1000-812000);
}
// Same absolute rotations and bind pivots as guard_vertex.flex. Keep the two
// endpoints at a joint together even on a wide lateral step.
fn skinLeg(dst,id,side,x,y,z){
    let q=guardLeg(id,side);let delta=fighterPose(id)+128;
    let dx=side*169;let dz= -side*55;
    let px=side*102+game_x(delta)/1000;let py=912+game_y(delta)/1000;let pz=game_z(delta)/1000;
    if y>=508 {
        turnVector(dst,q,x-side*102,y-912,z,1);
    }else{
        turnVector(dst,q,side*67,-404,dz,1);
        px=px+game_x(dst);py=py+game_y(dst);pz=pz+game_z(dst);
        if y>122 {turnVector(dst,q+32,x-dx,y-508,z-dz,1);}
        else {
            turnVector(dst,q+32,0,-408,0,1);
            px=px+game_x(dst);py=py+game_y(dst);pz=pz+game_z(dst);
            turnVector(dst,q+64,x-dx,y-100,z-dz,1);
        }
    }
    game_vector(dst,px+game_x(dst),py+game_y(dst),pz+game_z(dst));
}
fn rankLeg(dst,pose,leg,x,y,z){
    let s=load64(pose+96+leg*16);let c=load64(pose+104+leg*16);
    let offset=(1-2*leg)*55;
    let py=912+load64(pose+152)/1000;let pz=offset;
    z=z-offset;
    if y>=508 {y=y-912;}
    else {
        py=py-404*c/1000000;pz=pz-404*s/1000000;
        let shin=load64(pose+128+leg*8)/1000;
        s=fixed3_sin(shin);c=fixed3_cos(shin);
        if y>122 {y=y-508;}
        else {
            py=py-408*c/1000000;pz=pz-408*s/1000000;
            y=y-100;s=0;c=1000000;
        }
    }
    game_vector(dst,x,py+(y*c-z*s)/1000000,pz+(y*s+z*c)/1000000);
}
