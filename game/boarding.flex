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
