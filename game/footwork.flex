// Foot contacts belong to the simulation. The same millimetre targets
// drive the visible joints, swept armour, field and wet ground effects.
// A step keeps the support point fixed in world XZ while the pelvis moves.
global footwork=0;
global ikScratch=0;
fn walkBytes(){return 416;}
fn suitWalk(a){return footwork+((a-infantry)/suitBytes())*walkBytes();}
fn guardWalk(id){return footwork+(suitCount()+id)*walkBytes();}
fn clearWalks(){
    let bytes=(suitCount()+vanguard)*walkBytes();
    if !footwork {footwork=alloc(bytes);ikScratch=alloc(320);}
    gr_zero(footwork,bytes);
}
// +0 previous root and heading, +32 moving side, clock, duration, seed.
// A sprint uses the clock and duration for phase and first stride offset.
// +64 takeoff and +96 touchdown (XYZ and heading), +128 last footfall.
// +160 speed, weight transfer, planted height, stride. Each foot stores
// world sole XYZ, yaw, pitch, and a local ankle. +320 pelvis and swing.
// +352 filtered velocity in micrometres per tick and angular velocity.
// +376 previous footfall, left in the water when the other boot lands.
// +408 angle of the airborne boot carried into a walk from a sprint.
fn boot(g,side){return g+224+side*32;}
fn shortTurn(a){return (a%360000+540000)%360000-180000;}
fn gaitMix(a,b,t){return a+(b-a)*t/1000;}
fn stepSite(out,a,s,c,x,z,angle){
    let u=game_x(a)+(x*c+z*s)/1000000;
    let v=game_z(a)+(z*c-x*s)/1000000;
    game_vector(out,u,terrainAt(u,v),v);store64(out+24,angle);
}
// Roll about the heel when landing, ball when pushing off. The ankle
// shifts with the roll so that even a tilted boot doesn't stab the floor.
fn ankleFromSole(p,a,s,c,yaw,scale,forward){
    let x=(game_x(p)-game_x(a))*1000/scale;
    let y=(game_y(p)-game_y(a))*1000/scale;
    let z=(game_z(p)-game_z(a))*1000/scale;
    let local=p+40;
    let pitch=load64(p+32);
    let pivot= -forward*82;
    if pitch*forward>0 {pivot=forward*173;}
    if marchAge && forward<0 && (game_abs(game_x(p))>102400 || game_abs(game_z(p)-10000)>102400) {
        // Follow the grade from heel to toe. The centre remains the
        // footprint, but the joint rolls about the loaded end of the sole.
        let u=fixed3_sin(load64(p+24));let v=fixed3_cos(load64(p+24));
        let heel=hillHeight(game_x(p)+82*u/1000000,game_z(p)+82*v/1000000);
        let tip=hillHeight(game_x(p)-173*u/1000000,game_z(p)-173*v/1000000);
        let support=heel;if pitch<0 {support=tip;}
        y=y+support-hillHeight(game_x(p),game_z(p));
        pitch=pitch+shortTurn(fixed3_atan2_mdeg(tip-heel,255));store64(p+32,pitch);
    }
    let si=fixed3_sin(pitch);let co=fixed3_cos(pitch);
    let offset=(pivot*(1000000-co)+100*si)/1000000;
    let toe=load64(p+24)-yaw;
    game_vector(local,(x*c-z*s+offset*fixed3_sin(toe))/1000000,
                y+(100*co+pivot*si)/1000000,(x*s+z*c+offset*fixed3_cos(toe))/1000000);
}
fn footError(p,target){
    let turn=shortTurn(load64(target+24)-load64(p+24))/227;
    return dist2(game_x(target)-game_x(p),turn,game_z(target)-game_z(p));
}
fn beginStride(g,a,angle,seed){
    gr_zero(g,walkBytes());
    gr_copy(g,a,24);store64(g+24,angle);store64(g+56,seed+1);
    store64(g+152,-10000);store64(g+400,-10000);
    store64(g+32,1-(seed%2)*2);
}
// heading is the model's Y rotation. Troopers face -Z, the line faces
// +Z. Predict the next support using actual velocity, including lateral
// steps, a reversal or a turn in place. Never move a planted foot to aim.
fn strideFeet(g,a,angle,seed,scale,forward,spread,stagger){
    // Keep the loaded boot fixed when braking out of a sprint. The
    // first walking step starts with the other boot already in the air.
    let reset=dist2(game_x(a)-game_x(g),0,game_z(a)-game_z(g))>480*480;
    let landing=!reset && load64(g+56)== -2 && load64(g+40)%180000<86000;
    if landing {
        let plant= -1;if load64(g+40)>=180000 {plant=1;}
        store64(g+32,plant);store64(g+40,0);store64(g+56,seed+1);
        game_vector(g+352,(game_x(a)-game_x(g))*1000,(game_z(a)-game_z(g))*1000,0);
    }
    let start=load64(g+56)<=0 || reset;
    if start {beginStride(g,a,angle,seed);}
    let s=fixed3_sin(angle);let c=fixed3_cos(angle);
    // A millimetre of rounding error can otherwise change a predicted
    // touchdown by several centimetres. Filter velocity, never contacts.
    let dxTick=game_x(a)-game_x(g);let dzTick=game_z(a)-game_z(g);
    let distanceTick=fixed3_root(dxTick*dxTick+dzTick*dzTick);
    let vx=(3*load64(g+352)+dxTick*1000)/4;
    let vz=(3*load64(g+360)+dzTick*1000)/4;
    let turn=(3*load64(g+368)+shortTurn(angle-load64(g+24)))/4;
    game_vector(g+352,vx,vz,turn);
    let speed=fixed3_root(vx*vx+vz*vz)/1000;
    let lateral=(vx*c-vz*s)/1000000000;let along=forward*(vx*s+vz*c)/1000000000;
    let pace=approach(load64(g+160),speed,5);store64(g+160,pace);
    let stride=game_clamp(45*pace,0,1000);
    let cross=game_min(1000,game_abs(lateral)*1000/game_max(9,speed));
    // Give an unopposed forward walk a longer, lower swing. A planted
    // fighting stance, obstacle sidestep or retreat uses shorter steps.
    let stroll=0;
    if forward<0 {stroll=easeFlight(along-10,11)*(1000-easeFlight(cross,620))/1000;}
    let length=530+(194+seed%3*19)*stroll/1000;
    // Close the tracks under the centre of mass during forward travel.
    // Keep room for the boot passing the planted calf and for side steps.
    let width=spread+(112-spread)*stride/1000+cross*98/1000-36*stroll/1000;
    let lead=stagger*(1000-stride)/1000;
    let age=load64(g+40);let side=load64(g+32);let duration=load64(g+48);
    let foot=boot(g,side);let other=boot(g,-side);
    let home=ikScratch;let opposite=home+32;
    let cant=forward*(8700-6*stride);
    stepSite(home,a,s,c,side*width*scale/1000,-side*lead*scale/1000,angle+side*cant);
    stepSite(opposite,a,s,c,-side*width*scale/1000,side*lead*scale/1000,angle-side*cant);
    if start {
        gr_copy(foot,home,32);gr_copy(other,opposite,32);
    }
    if !age {
        let r=footError(foot,home);let l=footError(other,opposite);
        let moving=speed>=5 || distanceTick>=10;
        if moving {
            // When the body reverses, change the leading foot too.
            r=r-14*(dxTick*(game_x(foot)-game_x(home))+dzTick*(game_z(foot)-game_z(home)));
            l=l-14*(dxTick*(game_x(other)-game_x(opposite))+dzTick*(game_z(other)-game_z(opposite)));
        }
        if landing || moving || game_max(l,r)>88*88 {
            // Carry the other leg through unless changing direction,
            // opening the stance or pivoting requires this one first.
            if landing || l+55*55>=r {
                side= -side;foot=other;home=opposite;
            }
            duration=game_clamp(37-speed*6/10-cross/105-game_abs(turn)/460,10,31);
            duration=duration+stroll*(4+seed%3)/1000;
            if !moving {duration=15+(seed%4);}
            if speed>38 {duration=game_clamp((595+stroll/8)/speed,8,18);}
            gr_copy(g+64,foot,32);
            store64(g+408,landing*load64(foot+32));
            store64(g+32,side);store64(g+48,duration);age=1;
        }
    }
    let balance=0;let swing=0;
    if age {
        // The transfer clock advances by time or by distance, whichever
        // is faster. A dodge can start in the middle of a quiet step.
        let support=boot(g,-side);
        let separation=planarDistance(a,support);
        let advance=game_max((1000+duration-1)/duration,distanceTick*1000/length);
        let retreat=dxTick*(game_x(a)-game_x(support))+dzTick*(game_z(a)-game_z(support));
        // On the first step out of a halt the support starts under
        // the hips. Shorten this first swing before the leg runs out
        // of reach, instead of rushing the boot through at the end.
        let past=0;
        if stroll && distanceTick {
            past=((game_x(support)-game_x(a))*s+(game_z(support)-game_z(a))*c)/1000000;
            let room=game_max(distanceTick,419-past+distanceTick);
            advance=game_max(advance,(1001-age)*distanceTick*stroll/(1000*room));
        }
        if stroll<1000 && separation>270 && retreat>0 {
            let timeLeft=game_max(2,(478-separation)*separation/retreat);
            advance=game_max(advance,(1001-age)/timeLeft);
        }
        let progress=game_min(1000,age-1+advance);
        let amount=easeFlight(progress,1000);
        let target=g+96;let from=g+64;
        // Steer the swinging leg while it is high. Blend out corrections
        // before contact to avoid snapping through the last few frames.
        let leadTime=(1500-progress)*game_min(duration,1000/advance)/1000;
        let follow=(1000-easeFlight(progress-595,390))*game_min(625,247+speed*8)/1000;
        let ahead=game_min(1000,393000/game_max(1,speed*duration/2));
        let dx=game_x(home)+vx*leadTime*ahead/1000000;
        let dz=game_z(home)+vz*leadTime*ahead/1000000;
        // A fast start can double the speed within one swing. Limit
        // remaining travel by the reach of the planted leg, but still
        // land a heel ahead of the hips on the shortened first step.
        let drive=stroll*easeFlight(distanceTick*duration-740,160)/1000;
        if drive {
            let travel=game_min(game_max(0,419-past),distanceTick*(1000-progress)/advance);
            let aheadFoot=game_min(312,speed*duration/2);
            dx=gaitMix(dx,game_x(home)-(travel+aheadFoot)*s/1000000,drive);
            dz=gaitMix(dz,game_z(home)-(travel+aheadFoot)*c/1000000,drive);
        }
        let yaw=load64(home+24)+game_clamp(turn*leadTime,-21700,21700);
        if age>1 {
            let limit=game_max(66,2*speed)+drive*game_max(0,480-progress)/3000;
            dx=approach(game_x(target),gaitMix(game_x(target),dx,follow),limit);
            dz=approach(game_z(target),gaitMix(game_z(target),dz,follow),limit);
            yaw=load64(target+24)+shortTurn(yaw-load64(target+24))*follow/1000;
        }
        // Keep the crossing foot on its side of the supporting ankle.
        // On a strafe the trailing step closes the stance before the
        // leading leg reaches out again.
        let gap=side*((dx-game_x(support))*c-(dz-game_z(support))*s)/1000000;
        let space=game_max(0,(177-29*stroll/1000)*scale/1000-gap);
        dx=dx+side*space*c/1000000;dz=dz-side*space*s/1000000;
        let floor=terrainAt(dx,dz);
        game_vector(target,dx,floor,dz);store64(target+24,yaw);
        let x=gaitMix(game_x(from),dx,amount);let z=gaitMix(game_z(from),dz,amount);
        let path=game_min(1450,planarDistance(from,target));
        let arc=fixed3_sin(progress*180)/1000;
        let clearance=side*arc*stroll/70000;
        x=x+clearance*c/1000000;z=z-clearance*s/1000000;
        let height=arc*(35+path/18+game_max(0,pace-39)*2-stroll*49/1000)/1000;
        let recovery=load64(g+408);
        if recovery {height=0;}
        let y=game_max(terrainAt(x,z),gaitMix(game_y(from),floor,amount))+height;
        game_vector(foot,x,y,z);
        store64(foot+24,load64(from+24)+shortTurn(yaw-load64(from+24))*amount/1000);
        // Heel leaves first. The toe comes through just above the mud.
        let roll= -22*(easeFlight(progress,216)-easeFlight(progress-216,397));
        roll=roll+11*(easeFlight(progress-511,311)-easeFlight(progress-822,178));
        roll= -forward*roll*game_clamp(along,-23,23)/23;
        if stroll {
            // Continue the stance roll through toe-off, then bring the
            // heel forward as the boot passes the supporting calf.
            roll=gaitMix(roll,-21000-12*easeFlight(progress,174)+43*easeFlight(progress-182,542),stroll);
        }
        if recovery {roll=gaitMix(recovery,roll,easeFlight(progress,550));}
        store64(foot+32,roll);
        balance= -side*arc;
        swing=arc;age=progress+1;
        if progress==1000 {
            age=0;
            gr_copy(g+376,g+128,32);
            gr_copy(g+128,foot,24);store64(g+152,tick);
        }
        store64(g+40,age);
    }
    gr_copy(g,a,24);store64(g+24,angle);
    store64(g+168,approach(load64(g+168),balance,237));
    store64(g+344,swing);
    // A raised contact plane (a deck or lip) can sit above the height
    // map. Add local relief relative to the actor's actual support.
    let support=game_y(a)-terrainAt(game_x(a),game_z(a));
    let d= -1;
    while d<=1 {
        let p=boot(g,d);
        if !age || side!=d {
            store64(p+8,terrainAt(game_x(p),game_z(p)));store64(p+32,0);
        }
        // The heel starts to rise before the next swing. Roll around
        // the toe while it still bears weight, then meet the ground on
        // the other heel. Leave the footprint fixed through both pivots.
        if forward<0 {
            let z=((game_x(p)-game_x(a))*s+(game_z(p)-game_z(a))*c)/1000000;
            let rocker=10*easeFlight(-z-144,144)-24*easeFlight(z-184,310);
            // Finish the roll already in progress when braking.
            let amount=game_max(stroll,easeFlight(game_abs(z)-219,90));
            if age && side==d {
                amount=amount*(1000-easeFlight(swing,720))/1000;
                if load64(g+408) && age<=550 {amount=0;}
            }
            store64(p+32,gaitMix(load64(p+32),rocker,amount));
        }
        ankleFromSole(p,a,s,c,angle,scale,forward);
        if support {store64(p+48,load64(p+48)+support*1000/scale);}
        d=d+2;
    }
    let left=boot(g,-1)+40;let right=boot(g,1)+40;
    let reach=forward*(game_z(right)-game_z(left));
    let span=550+stroll/5;
    store64(g+184,approach(load64(g+184),game_clamp(reach*1000/span,-1000,1000),204));
    return load64(g+152)==tick;
}

// Smooth the requested height before limiting leg extension. Even a
// sudden drop in the ground must leave the supporting boot in contact.
fn placePelvis(g,forward,x,height,z){
    let hip=108;let length=873;
    if forward>0 {hip=102;length=814;}
    let old=load64(g+176);
    if old {height=approach(old,height,15);}
    let side= -1;
    while side<=1 {
        let p=boot(g,side)+40;
        let dx=game_x(p)-x-side*hip;let dz=game_z(p)-z;
        let rise=fixed3_root(length*length-dx*dx-dz*dz);
        height=game_min(height,game_y(p)+rise);
        side=side+2;
    }
    height=game_max(height,686);
    store64(g+176,height);game_vector(g+320,x,height,z);
    return g+320;
}
// Shortest rotation between two directions. Inputs are in mm and the
// quaternion is in the same fixed-point units as the collision rig.
fn alignBone(q,x,y,z,dx,dy,dz){
    let a=y*dz-z*dy;let b=z*dx-x*dz;let c=x*dy-y*dx;
    let w=fixed3_root(dist2(x,y,z)*dist2(dx,dy,dz))+x*dx+y*dy+z*dz;
    let n=fixed3_root(dist2(a,b,c)+w*w);
    if !n {return axisQ(q,0,0);}
    game_vector(q,a*1000000/n,b*1000000/n,c*1000000/n);store64(q+24,w*1000000/n);
    return q;
}
// Intersect the two bone spheres, then choose the point on their circle
// nearest the pole. Return the joint relative to the hip (or shoulder).
fn middleJoint(out,x,y,z,upper,lower,px,py,pz){
    let len=game_max(1,fixed3_root(dist2(x,y,z)));
    let projection=game_clamp((len*len+upper*upper-lower*lower)/(2*len),0,upper);
    let radius=fixed3_root(upper*upper-projection*projection);
    let dot=px*x+py*y+pz*z;
    let r2=game_max(1,dist2(x,y,z));
    px=px-dot*x/r2;py=py-dot*y/r2;pz=pz-dot*z/r2;
    let n=game_max(1,fixed3_root(dist2(px,py,pz)));
    game_vector(out,x*projection/len+px*radius/n,y*projection/len+py*radius/n,
                  z*projection/len+pz*radius/n);
}
// Absolute rotations from each bone's rest vector into the model's
// local axes. Both factions use this solve, including angled shin pads.
fn legTurns(out,g,side,forward){
    let upper=440;let lower=440;let width=108;
    let bx=0;let by= -440;let bz=0;
    if forward>0 {upper=413;lower=408;width=102;bx=side*67;by= -404;bz= -side*55;}
    let p=boot(g,side);let ankle=p+40;let pelvis=g+320;let knee=ikScratch;
    let x=game_x(ankle)-game_x(pelvis)-width*side;
    let y=game_y(ankle)-game_y(pelvis);
    let z=game_z(ankle)-game_z(pelvis);
    // The knee follows the toe. A wide duelling stance calls for more
    // outward rotation than the narrow foot track of a runner.
    let pole=217;
    if forward<0 {pole=51+game_clamp(side*game_x(ankle)-94,0,104);}
    middleJoint(knee,x,y,z,upper,lower,side*pole,0,forward*1000);
    alignBone(out,bx,by,bz,game_x(knee),game_y(knee),game_z(knee));
    alignBone(out+32,0,-lower,0,x-game_x(knee),y-game_y(knee),z-game_z(knee));
    axisQ(out+64,1,shortTurn(load64(p+24)-load64(g+24)));
    composeQ(out+64,out+64,axisQ(ikScratch,0,load64(p+32)));
}
fn walkLeg(a,g,side,hip,heading){
    let rotations=ikScratch+32;let joint=rotations+96;let knee=joint+24;let ankle=knee+24;let q=ankle+24;
    let j=2;if side>0 {j=5;}
    legTurns(rotations,g,side,-1);
    offsetPose(joint,hip,heading,side*108,0,0);
    composeQ(q,heading,rotations);attachPiece(a,j,joint,q,side*108,980,0);
    offsetPose(knee,joint,q,0,-440,0);
    composeQ(q,heading,rotations+32);attachPiece(a,j+1,knee,q,side*108,540,0);
    offsetPose(ankle,knee,q,0,-440,0);
    composeQ(q,heading,rotations+64);attachPiece(a,j+2,ankle,q,side*108,100,0);
}
fn wetStep(a,point){
    game_vector(a+80,game_x(point),game_y(point)+17,game_z(point));store64(a+104,tick);
}
