import "flanks.flex";

// Redirect actual surviving riflemen, including those who disembarked.
// Per file: suit index, heading, stride, gait transition, right hand
// transform, blade draw, deflection tick, XZ velocity and exchange phase.
global escorts=0;
global escortMap=0;
global escortCount=0;
global fileCount=6;
fn fileBytes(){return 128;}
fn escort(j){return escorts+j*fileBytes();}
fn escortSuit(j){return trooper(load64(escort(j)));}
fn resetEscort(){
    if !escorts {escorts=alloc(fileCount*fileBytes());escortMap=alloc(suitCount()*8);}
    escortCount=0;flankBlocks=0;
    gr_zero(escortMap,suitCount()*8);gr_zero(escorts,fileCount*fileBytes());
}
// Stagger the pairs along a fixed path through the wreckage. Leave
// room between files so a player can cross without moving the whole unit.
fn fileLane(j){return (2*(j%2)-1)*(1280+337*(j%2)+2140*(j/2));}
fn fileLead(j){return 2930-649*(j%2)-1170*(j/2);}
fn rallySquad(){
    gr_copy(marchOrigin,player,24);
    // The escape vector gives the squad a bearing while the last plates
    // are still falling. Prefer a runner already on this side of the road.
    faceRoad(fixed3_atan2_mdeg(game_x(player)-game_x(charge),game_z(charge)-game_z(player)));
    while escortCount<fileCount {
        let lane=fileLane(escortCount);
        let best= -1;let nearest=999999;let i=0;
        while i<combatants() {
            let a=trooper(i);
            let rifle=i<firstBreaker || (i>=unitCount && load64(manifestAt(i-unitCount))==DEPLOYED);
            if rifle && !down(a) && !load64(escortMap+i*8) {
                let d=planarDistance(a,player);
                let u=acrossRoad(a);
                if u*lane<0 {d=d+game_abs(u)+5500;}
                if d<nearest {nearest=d;best=i;}
            }
            i=i+1;
        }
        if best<0 {return 0;}
        let f=escort(escortCount);
        store64(f,best);
        store64(f+8,-load64(suitWalk(trooper(best))+24));
        store64(escortMap+best*8,escortCount+1);
        escortCount=escortCount+1;
    }
}
// A sprint has a flight phase. Remap the running rig's 72 cm plant
// onto a longer stride, keeping the support boot fixed until toe-off.
// The same contact drives the splash, sound and the heel mark.
fn sprintPhase(p,entry){
    if p<86000 {return p*126/86;}
    if entry>=0 && p>=180000 {
        // The first push-off starts with a walking heel on the ground.
        // Ease it into the faster recovery without snapping the knee.
        let t=(p-180000-entry)*1000/(180000-entry);
        return 126000+234*(t-t*(1000-t)*(1000-t)/1300000);
    }
    return 126000+(p-86000)*234/274;
}
fn sprintFeet(a,g,angle,step,j,grade){
    let old=load64(g+40);
    if load64(g+56)!= -2 {
        // Reuse the last walking plant. The other boot must start by
        // pushing off the ground instead of jumping to full recovery.
        let support=load64(g+32);
        let ankle=boot(g,support)+40;
        // A shorter walking step has already spent some of the first
        // run contact. Count only the distance still ahead of the hip.
        let entry=game_clamp((game_z(ankle)+runLead()+grade/4)*116,0,39000);
        old=entry;if support>0 {old=old+180000;}
        store64(g+48,entry);
        store64(g+56,-2);
    }
    let rate=game_max(5300,step*(116+j%3*3));
    // In flight, braking cannot suspend the feet above the ground.
    if step<35 {rate=8400;}
    let phase=(old+rate)%360000;
    let s=fixed3_sin(angle);let c=fixed3_cos(angle);
    if phase/180000!=old/180000 {store64(g+48,-1);}
    let entry=load64(g+48);
    gr_copy(g,a,24);store64(g+24,angle);store64(g+40,phase);
    let side= -1;
    while side<=1 {
        let shift=(side+1)*90000;
        let p=sprintPhase((phase+shift)%360000,entry);
        let before=sprintPhase((old+shift)%360000,entry);
        runBoot(a,g,side,p,before,s,c,angle,0,grade);
        if p<before {
            gr_copy(g+376,g+128,32);gr_copy(g+128,boot(g,side),24);store64(g+152,tick);
        }
        side=side+2;
    }
    store64(g+160,approach(load64(g+160),step,5));store64(g+168,-fixed3_cos(phase-39000)/1000);
    store64(g+344,500-fixed3_cos(phase*2-65000)/2000);
    // The opposite hand reaches forward with the leading leg in
    // flight, just before heel strike. Blend out of the walking swing.
    let reach= -fixed3_cos(phase+52000)/1000;
    store64(g+184,approach(load64(g+184),reach,218));
    return load64(g+152)==tick;
}
fn escortPose(f,a,yaw,walk,j,step){
    let h=poseScratch;let spine=h+32;let swing=spine+32;let tmp=swing+32;
    let hip=tmp+32;let shoulder=hip+24;let neck=shoulder+24;
    let t=drawTime()-j*4;
    let draw=easeFlight(t,46);
    let bare=easeFlight(t-unsheatheAt,29);
    let grip=easeFlight(t-42,44);
    let thrust=fileThrust(f);let evade=fileDodge(f);
    store64(f+88,bare);
    // Drawing the knife and squaring up for a fight are different
    // actions. Only the flanking pairs close into guard as they engage.
    let carry=grip;
    if j<4 {
        carry=grip*(1000-easeFlight(approachTicks-338-j*13,74))/1000;
        carry=game_min(carry,1000-easeFlight(load64(f+120),10));
    }
    let guard=grip-carry;
    axisQ(h,1,-yaw);
    let g=suitWalk(a);
    let contact=0;let grade=0;
    let fast=load64(g+56)== -2;
    // Change gaits on a footfall. A hard stop can also catch the
    // loaded leg before toe-off. Let a committed leap land first.
    let brake=fast && step<35 && load64(g+40)%180000<65000;
    if brake || (load64(g+56) && load64(g+152)==tick-1) {
        fast=marchAge && !approachTicks && (step>64 || (step>53 && fast));
    }
    if fast {
        let x=fixed3_sin(yaw)/2000;let z= -fixed3_cos(yaw)/2000;
        grade=game_clamp(terrainAt(game_x(a)+x,game_z(a)+z)-terrainAt(game_x(a)-x,game_z(a)-z),-600,600);
        contact=sprintFeet(a,g,-yaw,step,j,grade);
    }else{
        contact=strideFeet(g,a,-yaw,j,1000,-1,118+guard*78/1000,49+guard*151/1000);
    }
    let balance=load64(g+168);let swingUp=load64(g+344);let reach=load64(g+184);
    let breath=fixed3_sin(tick*(496+j*23)+j*132918)/1000;
    let run=easeFlight(load64(g+160)-38,31);
    let coil=windThrust(f);let knock=checkHand(f);
    // Walk tall over the supporting boot. On a run the body compresses
    // during contact, then rises in flight between the two strikes.
    let travel=966-36*walk*(1000-swingUp)/1000000;
    if fast {travel=914+55*swingUp/1000-game_max(0,game_abs(grade)-80)/6;}
    let brace=901+walk*(27*swingUp-16400)/1000000-run/22;
    let height=gaitMix(travel,brace,guard)+breath/300-60*thrust/1000-38*evade/1000;
    let shift=balance*(23+14*guard/1000-run/116)/1000+guard/59+thrust/23-evade/30-coil/31;
    let pelvis=placePelvis(g,-1,shift,height,-thrust/13+evade/15+coil/22+knock/33);
    offsetPose(hip,a,h,game_x(pelvis),game_y(pelvis),game_z(pelvis));
    let lean= -1760-walk*3-8*guard-12*thrust+11*evade-7*run+breath/2+6*knock;
    let twist= -reach*walk*(6+run/250)/1000-10*guard+27*thrust-15*coil-11*knock;
    composeQ(spine,h,axisQ(tmp,0,lean));
    composeQ(spine,spine,axisQ(tmp,1,twist));
    composeQ(spine,spine,axisQ(tmp,2,-balance*(720+guard)/1000-4*thrust+evade*4));
    attachPiece(a,0,hip,spine,0,980,0);
    attachPiece(a,13,hip,spine,0,980,0);
    // Let the shoulders turn under the eyes. Keep the neck seam closed.
    offsetPose(neck,hip,spine,0,549,-14);
    composeQ(swing,spine,axisQ(tmp,1,-twist*4/5+(1000-grip)*fixed3_sin(tick*894+33125*j)/216000));
    composeQ(swing,swing,axisQ(tmp,0,-lean*3/4+2800-3*bare));
    attachPiece(a,1,neck,swing,0,1529,-14);
    offsetPose(shoulder,hip,spine,0,410,0);
    let low= -17800-18*easeFlight(draw,320);
    let across=14000+reach*walk*4/1000;
    carryRifle(a,shoulder,spine,low,across,across/3,-9+swingUp*walk/90000,0,draw);
    let sway=walk*reach/1000;
    fileArms(a,f,shoulder,spine,draw,grip,thrust,evade,carry,sway,bare,run);
    let hand=pieceAt(a,11);
    // Keep the grip at the palm through changes of the bracer's mass centre.
    let bracer=kit(11);
    offsetPose(f+32,hand,hand+24,166-game_x(bracer),1251-game_y(bracer),-302-game_z(bracer));
    // Keep the outside edge clear of the right thigh on the backswing.
    // The same rotation locates both bevel segments for contact.
    let gripTurn=poseScratch+336;
    composeLimb(gripTurn,-69000+67*bare-7*thrust+51*evade-48*carry+sway*carry/123+32*knock+18*coil,
                -61000+35*grip+3*thrust-(56-j*2)*carry-21*knock,-42*bare+21*grip+5*thrust-34*evade+21*carry-19*knock);
    composeQ(f+56,h,gripTurn);
    walkLeg(a,g,-1,hip,h);walkLeg(a,g,1,hip,h);
    return contact;
}
fn marchEscort(i,a){
    if !escortCount {return 0;}
    let j=load64(escortMap+8*i)-1;
    if j<0 {return 0;}
    if marchAge && !onMarch() {syncPoseHistory(a);return 1;}
    let f=escort(j);let side= -1;if j%2 {side=1;}
    let u=fileLane(j);let v=fileLead(j);
    if age<turnBegin {
        // Wait wide of the camera until we know the way past the wreck.
        u=u+side*660;v= -1240-j*331;
    }else if !engagement {
        // Each soldier closes at his own speed and holds his ground
        // when we stop or retreat. Strafing never drags the squad.
        let headStart=easeFlight(columnProgress,860)*(480+114*(j%3))/1000;
        v=v+game_max(0,columnProgress+headStart-59*((j*5+3)%7));
    }else{
        // Open a lane for the player, then peel off in pairs to
        // meet the outer swordsmen on their own ground.
        let spread=1710+j*344+easeFlight(approachTicks-160,161);
        if j>=2 {spread=4520+(j-2)*889;}
        u=gaitMix(u,side*spread,easeFlight(engagement,144+j*7));
        let cover=columnProgress+fileLead(j)+435-59*((j*5+3)%7);
        let meet=lineFront;
        let close=meet-2070+j%3*405;
        if j<2 {close=meet-1090-528*j;}
        v=gaitMix(game_min(cover,close),close,easeFlight(approachTicks-118,160));
        if j<4 && approachTicks>306 {
            startPass(f,a,j);
            let target=guardAt(flankOpponent(j));
            let thrust=fileThrust(f);let evade=fileDodge(f);
            let closeIn=easeFlight(approachTicks-310-j*19,130+j*19);
            // Dodge back along the file, clear of the breach. Keep
            // the same reach on the diagonal as we step in.
            // Circle on the tangent while the sword passes, then
            // come back inside. Each pair takes a different line.
            let at=load64(f+120);
            let circle=fixed3_sin(at*360000/(162+11*j))*(157+31*j)/1000000;
            let flank=acrossRoad(target)-side*(1190-thrust*250/1000+circle*7/10+evade*335/1000);
            let front=alongRoad(target)-844+thrust*254/1000-evade*639/1000+circle;
            u=u+(flank-u)*closeIn/1000;
            v=v+(front-v)*closeIn/1000;
        }else if j>=4 {
            // Cut behind the flanking pair before running through.
            let start=breached-5-(j-4)*14;
            let surge=easeFlight(start-14,86);
            let lane=side*(3420-easeFlight(start,49)*2530/1000);
            u=u+(lane-u)*easeFlight(approachTicks-244,241)/1000;
            v=v-655*easeFlight(approachTicks-118,160)/1000+surge*7;
        }
    }
    let dx=roadX(u,v)-game_x(a);let dz=roadZ(u,v)-game_z(a);
    let d=fixed3_root(dx*dx+dz*dz);
    // A guide can pass the other. The foot returning under the hips
    // carries the body a little faster than the transfer of weight.
    let pace=26+(5*j)%7;
    if marchAge && !approachTicks {
        let arc=load64(suitWalk(a)+344);
        // Keep the file near the player on the long run. A straggler
        // can catch up but still brakes over the last few strides.
        pace=pace+11+(arc-550)/213+fixed3_sin(1830*marchAge+j*143063)/480000;
        pace=pace+79*easeFlight(d-105,975)/1000;
    }
    if !marchAge {pace=pace+62*easeFlight(d-2440,3410)/1000;}
    else if approachTicks>118 {pace=pace+33*easeFlight(d-1320,3340)/1000;}
    if approachTicks>285 {pace=game_max(34,pace);}
    if j<4 && (fileThrust(f) || fileDodge(f)) {pace=44;}
    if breached && j>=4 {pace=97;}
    let yaw=marchYaw;
    if !approachTicks && d>175 {
        let bearing=fixed3_atan2_mdeg(dx,-dz);
        let face=shortTurn(bearing-yaw);
        if marchAge && d<2100 {face=game_clamp(face,-22400,22400);}
        yaw=yaw+face*easeFlight(d-175,681)/1000;
    }
    if engagement {
        let target=guardAt(2-j%2);
        if j<2 && approachTicks<26+j*6 {target=guardAt(0);}
        if approachTicks>240 && j<4 {target=guardAt(flankOpponent(j));}
        let aim=fixed3_atan2_mdeg(game_x(target)-game_x(a),game_z(a)-game_z(target));
        yaw=yaw+shortTurn(aim-yaw)*easeFlight(engagement-13-4*j,47)/1000;
    }
    if breached && j>=4 {yaw=marchYaw;}
    let old=load64(f+8);
    let diff=shortTurn(yaw-old);
    yaw=old+game_clamp(approach(0,diff,game_abs(diff)/4+74),-3900,3900);
    yaw=(yaw+360000)%360000;store64(f+8,yaw);
    // Turn the boots before running off. At walking pace, leave a
    // fraction of a stride to slow down instead of stopping in one tick.
    if !engagement {pace=pace*(1000-easeFlight(game_abs(diff)-40500,51000))/1000;}
    let push=3;if pace>36 || approachTicks>285 {push=8;}
    let step=game_min(pace,game_min(d,fixed3_root(2*d*push)));
    let vx=approach(load64(f+104),dx*step/game_max(1,d),push);
    let vz=approach(load64(f+112),dz*step/game_max(1,d),push);
    store64(f+104,vx);store64(f+112,vz);
    let x=game_x(a)+vx;let z=game_z(a)+vz;
    step=fixed3_root(vx*vx+vz*vz);
    if marchAge {
        // If the player cuts across a file, let the soldier give way
        // sideways. Keep the pack and shoulders out of the camera,
        // and advance the gait only by the distance actually walked.
        let rx=x-game_x(player);let rz=z-game_z(player);
        if rx*rx+rz*rz<755*755 {
            if rx*speedX+rz*speedZ>0 {
                let turn=1;if rz*speedX-rx*speedZ<0 {turn= -1;}
                rx=rx-turn*speedZ;rz=rz+turn*speedX;
            }
            if !rx && !rz {rx=side;}
            let radius=game_max(1,fixed3_root(rx*rx+rz*rz));
            x=game_x(player)+rx*755/radius;z=game_z(player)+rz*755/radius;
            step=fixed3_root(dist2(x-game_x(a),0,z-game_z(a)));
        }
    }
    let moveX=game_x(a)-x;let moveZ=game_z(a)-z;let oldY=game_y(a);
    game_vector(a,x,terrainAt(x,z),z);
    let oldPhase=load64(a+24);
    let running=step>48 && !marchAge && !drawTime();
    let rate=281;if running {rate=175;}
    let phase=(oldPhase+step*rate)%360000;store64(a+24,phase);
    let walk=approach(load64(f+16),game_min(1000,step*37),127);
    store64(f+16,walk);
    if running {
        runningPose(a,-yaw,phase);store64(f+24,0);
    }else{
        if escortPose(f,a,yaw,walk,j,step) && marchAge {
            wetStep(a,suitWalk(a)+128);
            worldSound(32+(marchAge/22+j*11)%6,a+80,game_max(36,117-j*17),878+(j*71+phase/200)%232);
        }
        let since=load64(f+24);
        if since<9 {
            changeGait(a,moveX,oldY-game_y(a),moveZ,since+1);
            store64(f+24,since+1);
        }
    }
    return 1;
}
