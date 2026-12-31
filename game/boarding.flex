// A camera in the normal mission replay. Coordinates are relative to the
// moving deck, in mm. It never steers the player, moves a suit or spawns fire.
fn watchBay(i,x,y,z,tx,ty,tz,lens){
    if !spectator {spectator=game_freecam(0,0,0,0,0,1);}
    let s=lander(i);let target=landingGear;
    offsetPose(spectator,s,s+24,x,y,z);
    offsetPose(target,s,s+24,tx,ty,tz);
    let dx=game_x(target)-game_x(spectator);
    let dy=game_y(target)-game_y(spectator);
    let dz=game_z(target)-game_z(spectator);
    let yaw=fixed3_atan2_mdeg(dx,-dz);
    let pitch=fixed3_atan2_mdeg(dy,fixed3_root(dx*dx+dz*dz));
    let px=game_x(spectator);let py=game_y(spectator);let pz=game_z(spectator);
    game_freecam_set(spectator,px,py,pz,yaw,pitch);
    listen();
    captureFocal=lens;hud= -1;
}
fn boardingView(){
    if tick<=104 {
        // Fall back with the opening squad as the last pair clears the sill.
        let t=easeFlight(tick+12,130);
        watchBay(6,-180-t*4,1450+t/3,8250+t*4,0,1240,2790+t*3,1560);
    }else if tick<=208 {
        // Ride in the next ship until the lamps change and the ramp extends.
        let t=easeFlight(tick-104,112);
        watchBay(2,114-t/5,1620+t/9,-3110+t,0,1270,3660,1380);
    }else if tick<=285 {
        let t=easeFlight(tick-190,116);
        watchBay(2,670+t*4,1160+t/2,8950+t*5,0,1100,3460+t*3,1620);
    }else if tick<=446 {
        // The flight pose freezes when the hull splits. Follow the debris
        // down to the plain, keeping the real ejection trajectories in view.
        let t=easeFlight(tick-285,173);
        let drop=easeFlight(tick-320,101);
        watchBay(4,7450+t*6,3850-drop*15,16500+t*7,0,1450-drop*16,550,1790);
    }else{
        // Walk from the landing pad into another transport, toward its guards.
        let t=easeFlight(tick-446,202);
        watchBay(3,690-t*4/5,1480+t/7,9410-t*10,0,1340,-3270,1460);
    }
}

// Cast portrait for --capture enfeil. Pose the actual animated armour in a
// close file after a drill replay. This only runs just before the still.
fn enfeilPortrait(){
    let phase=23500;
    approachTicks=341;let j=0;
    while j<unitCount {
        let a=trooper(j);
        let x=0;let z=0;
        if j==1 {x=942;z=805;}
        if j==2 {x= -867;z=975;}
        if j==3 {x=612;z=2330;}
        if j==4 {x= -478;z=2470;}
        if j==5 {x= -1372;z=2353;}
        if j>=6 {x=1680-(j-6)*792;z=4747+j%2*1332;}
        game_vector(a,x,terrainAt(x,z-32600),z-32600);
        let strideAngle=(phase+j*148127)%360000;
        store64(a+24,strideAngle);
        if j<6 {
            let f=escort(j);store64(f,j);
            store64(f+120,0);store64(f+96,0);
            // The stance is history-dependent. Walk into the shot,
            // taking a different number of approach steps per actor.
            gr_zero(suitWalk(a),walkBytes());
            let k=66+(j*13)%31;
            while k>=0 {
                let depth=z-32600+k*(25+j%3);
                game_vector(a,x,terrainAt(x,depth),depth);
                escortPose(f,a,-x*4,950,j,0);
                k=k-1;
            }
        }else {runningPose(a,x*2,strideAngle);}
        syncPoseHistory(a);
        j=j+1;
    }
    spectator=game_freecam(154,1247,-34384,180000,0,1);
    captureFocal=3440;hud= -1;
}
