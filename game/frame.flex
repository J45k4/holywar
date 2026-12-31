// World uniforms for the programmable scene. See shaders/common.flex.
// Vectors 10..29 follow the exact order of the five PuppyCAD mounts.
import "simulation.flex";
import "portraits.flex";
import "hud.flex";
import "wreck_mesh.flex";
import "terrain_draw.flex";
import "air_draw.flex";
import "line_draw.flex";
import "lighting.flex";

global frame=0;
global overhead=0;
global deckEye=0;
global captureFocal=0;
global renderLag=0;
fn battleMillis(start){return ((tick-start)*1000+battleFraction)/60;}
fn frameBytes(){return 1023*16;}
fn drawPort(slot,p){
    vertex4(slot,game_x(p)+spireX,game_y(p)+altitude,game_z(p)+spireZ,
            battleMillis(load64(p+24)),1000);
}
// The shield and the shattered hull are mutually exclusive. Borrow the
// impact slots until collapse so the WebGL block still fits in 16 KiB.
fn drawClosingPorts(){
    let count=0;let j=0;
    while j<closingPorts {
        let p=firingPort(5+j);
        if tick-load64(p+24)<10 {drawPort(972+count,p);count=count+1;}
        j=j+1;
    }
    vertex4(967,count,0,0,0,1);
}
// In reach of the field, add the two faces of the resisting layer.
fn fieldVertices(){
    if !collapsed && !aboard && fieldOffset()<fieldHalfWidth+4000 {return 144*27*6;}
    return 144*25*6;
}
fn showWeapon(){return !spectator && !craterView && (!aboard || runOut>530);}
fn showCharge(){return (!spectator && planting) || fuse;}
fn showBlast(){return blastTicks && age<150;}
fn lightQuads(){
    let count=5+24*12+175*5+40+66*unitCount+12*wreckCount+24*passengerEffects;
    count=count+ricochetSlots*2;
    if engagement && !craterView {count=count+448;}
    if blastTicks && age<138 {count=count+396;}
    return count;
}
fn vertex4(i,x,y,z,w,scale) {
    let v=frame+16*i;
    render_float(v,x,scale);render_float(v+4,y,scale);
    render_float(v+8,z,scale);render_float(v+12,w,scale);
}
fn xyz4(i,p,n) {vertex4(i,game_x(p),game_y(p),game_z(p),n,1000);}
fn drawSuit(a,first){writeSuit(frame+first*16,a);}
fn drawCabin(){
    // Crew and wreckage never coexist. Reuse the hull slots to stay
    // within WebGL2's guaranteed 16 KiB uniform block size.
    let i=0;
    while i<crewCount {
        let a=crewMember(i);
        drawSuit(a,732+i*kitParts*2);
        xyz4(956+i,a,load64(seat(shipCount-1,i))*1000);
        i=i+1;
    }
    vertex4(371,1000,door,runOut,heightAboveGround()*1000,1000);
    vertex4(964,cabinTime*1000/60,flight*1000/60,thrust,(flight>=hatchRelease)*1000,1000);
    vertex4(965,hullHit,hitSide*1000,impactAge*1000/60,hitZ,1000);
    vertex4(966,game_y(lander(shipCount-1)),game_y(airframeState(shipCount-1)),0,0,1000);
}
// A render-only camera, available after detonation. The listener, movement
// and all ground response stay at the player's actual position.
fn craterCamera(){
    if !overhead {overhead=game_freecam(0,0,0,0,0,1);}
    let yaw=(age*85-12000)%360000;
    let rise=game_clamp(age-120,0,320);
    let y=9400+rise*20;
    let reach=4800+rise*9;
    let x=game_x(charge)-fixed3_sin(yaw)*reach/1000000;
    let z=game_z(charge)+fixed3_cos(yaw)*reach/1000000;
    game_freecam_set(overhead,x,y,z,yaw,-67200);
    return overhead;
}
fn drawFrame(w,h) {
    if !frame {frame=gr_zero(alloc(frameBytes()),frameBytes());}
    // Interpolate completed sweeps only. Never extrapolate a fast body
    // through a player, a shield contact or a terrain impact.
    renderLag=(1000-battleFraction)*game_min(1000,fieldLoad*2+innerSide);
    if cutReady && !collapsed {buildWreckMesh(4);}
    let camera=sight;let bank=groundRoll;let lean=groundPitch;
    if aboard {bank=cabinBank;lean=cabinPitch;}
    if craterView {camera=craterCamera();bank=0;lean=0;}
    if spectator {camera=spectator;bank=0;lean=0;}
    let yaw=game_freecam_yaw(camera);
    let s=fixed3_sin(yaw);let c=fixed3_cos(yaw);
    let pitch=game_freecam_pitch(camera)+lean;
    let fy=fixed3_sin(pitch);let cp=fixed3_cos(pitch);
    let focal=1940-sprint*98/1000+ADS*1850/1000-502*duelView/1000;
    if aboard {
        // Keep the full crown in view as the eye clears the troop bay.
        // Settle onto the normal rifle lens before returning control.
        focal=1450-150*easeFlight(flight-640,53)/1000+640*easeFlight(flight-716,27)/1000;
    }
    // A distant recording already has room for the plume. Hold its lens
    // steady while the normal tracking camera follows the falling hull.
    if captureFocal {focal=captureFocal;}
    else if blastTicks {
        let spread=0;
        if trackCollapse {
            // From just outside the danger zone the near side of the
            // expanding head can pass overhead. Leave room for both ends.
            let close=game_clamp(43500-spireDistance(),0,29000);
            spread=(150+close/190+close*close/5500000)*game_clamp(216-age,0,110)/110;
        }
        let widen=game_min(25,age)*40;
        if trackCollapse==1 && state!=LOST {widen=widen*(1000-easeFlight(age-turnBegin,marchStart-turnBegin))/1000;}
        if marchAge {widen=0;}
        focal=focal-(748+spread)*widen/1000;
    }
    if craterView {focal=1220;}
    // See the live battlefield through holes while the ramp is still
    // locked. Cabin vibration stays local to the deck and the listener.
    if aboard {
        if !deckEye {deckEye=alloc(24);}
        game_vector(deckEye,game_x(camera),game_y(camera)+game_y(lander(shipCount-1)),game_z(camera));
        camera=deckEye;
    }
    xyz4(0,camera,localTick()*1000/60);
    // Bank the camera basis in world space so near and distant surfaces
    // move with the eye. Keep the underlying look controller independent.
    let cr=fixed3_cos(bank);let sr=fixed3_sin(bank);
    let ux= -s*fy/1000000;let uz=c*fy/1000000;
    // The local eye rolls about the sight axis, after yaw and pitch.
    if !engine_position(battleScene,battleHead,game_x(camera),game_y(camera),game_z(camera)) ||
       !engine_rotation(battleScene,battleHead,pitch,-yaw,0) ||
       !engine_rotation(battleScene,battleEyes,0,0,bank) ||
       !engine_fps_lens(battleLens,focal*1000,10,3000000) {return 0;}
    vertex4(1,(c*cr+ux*sr)/1000000,cp*sr/1000000,(s*cr+uz*sr)/1000000,w*1000000/h,1000000);
    vertex4(2,(ux*cr-c*sr)/1000000,cp*cr/1000000,(uz*cr-s*sr)/1000000,focal*1000,1000000);
    vertex4(3,s*cp/1000000,fy,-c*cp/1000000,ADS*1000,1000000);
    vertex4(4,stride*31416/1800000,moving,sprint,recoil,1000);
    vertex4(5,refill*1000/91,state*1000,age*1000/60,hurtFlash,1000);
    vertex4(6,w,h,hp,hud,1);
    xyz4(7,beacon,(!collapsed)*1000);
    vertex4(8,altitude,hullTop,hullRadius,fieldRadius,1000);
    vertex4(9,sweepGun,dodged,rifleBlocks,shotKind,1);
    let i=0;
    while i<5 {
        let rec=station(i);
        xyz4(10+i,gunPos(i),liveFeed(i)*1000);
        xyz4(15+i,rec+24,0);
        drawPort(1004+i,firingPort(i));
        xyz4(20+i,aimPoint(i),load64(rec+152)*1000);
        xyz4(25+i,muzzle(i),battleMillis(load64(rec+144)));
        xyz4(33+i,splashAt(i),battleMillis(load64(splashAt(i)+24)));
        let j=0;
        while j<slots {
            let b=roundAt(i,j);
            let slot=40+(i*slots+j)*2;
            xyz4(slot,b,load64(b+104)*1000);
            xyz4(slot+1,b+72,load64(b+96)*1000);
            j=j+1;
        }
        j=0;
        while j<16 {
            let spray=splashHistory(i,j);
            xyz4(280+i*16+j,spray,battleMillis(load64(spray+24)));
            j=j+1;
        }
        i=i+1;
    }
    vertex4(996,spireX,altitude,spireZ,fieldOffset(),1000);
    xyz4(1001,player,fieldHalfWidth);
    // Spare room under the 16 KiB WebGL2 uniform block minimum.
    vertex4(1002,battleMillis(0),fieldLoad,innerSide,fieldPulse,1000);
    vertex4(1003,interference,holdingBreath*1000,battleFraction,transits*1000,1000);
    i=0;
    while i<ricochetSlots {
        let b=ricochet(i);
        xyz4(1009+i*2,b,load64(b+72)*1000);
        xyz4(1010+i*2,b+48,0);
        i=i+1;
    }
    i=0;
    while i<4 {
        let mark=rifleMarks+32*i;
        vertex4(997+i,game_x(mark)+spireX,game_y(mark)+altitude,game_z(mark)+spireZ,
                battleMillis(load64(mark+24)),1000);
        i=i+1;
    }
    xyz4(30,shot,hitAge*1000/60);
    if spectator {vertex4(31,0,0,0,0,1);}
    else {vertex4(31,tilt,lift,pressure,game_abs(liftRate),1000);}
    vertex4(32,game_max(1100,w*900/h)*1000,game_max(900,h*1100/w)*1000,planting*1000/plantDuration,shake,1000);
    xyz4(38,shockPoint,(tick-shockTick)*1000/60);
    xyz4(39,charge,fuse*1000/60);
    i=0;
    while i<unitCount {
        let a=trooper(i);
        if down(a) {xyz4(372+i,a+56,-1000-battleMillis(load64(a+32)));}
        else {vertex4(372+i,game_x(a),game_z(a),game_y(a),load64(a+24)*3142/180000,1000);}
        xyz4(720+i,a+80,battleMillis(load64(a+104)));
        drawSuit(a,384+i*kitParts*2);
        i=i+1;
    }
    if collapsed {drawWreckFrame();}else {gr_zero(frame+360*16,16);drawClosingPorts();}
    prepareView(camera,w,h,focal,s,fy,c,cp);
    drawAir(camera);drawMud();drawLine();
    if portraitBlock {gr_copy(riderPacket(1)+984*16,portraitBlock,192);}
    writeHair(riderPacket(1));
    vertex4(367,wavePeak,groundPitch,groundRoll,wreckDents,1);
    vertex4(368,mudCount,wreckHits,groundOffset(game_x(player),game_z(player)),neckRise,1);
    vertex4(369,blastTicks*1000/60,blastHeight(),ruptureStep*60,wreckLaunched*1000,1000);
    vertex4(370,plumeHeight(),pitRadius,terrainAt(game_x(charge),game_z(charge)),craterView*1000,1000);
    if aboard {drawCabin();}else {gr_zero(frame+371*16,16);}
    if !battleLighting(battleScene,camera,stormBreak(),s*cp/1000000,fy,-c*cp/1000000) {return 0;}
    return frame;
}
