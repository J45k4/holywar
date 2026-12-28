// Shared packet for the GL 4.5 / WebGL2 hosts. See shaders/common.glsl.
// Vectors 10..29 follow the exact order of the five PuppyCAD mounts.
import "simulation.flex";
import "hud.flex";
import "wreck_mesh.flex";
import "terrain_draw.flex";

global frame=0;
global overhead=0;
global captureFocal=0;
fn frameBytes(){return 996*16;}
fn showCharge(){return planting || fuse;}
fn showBlast(){return blastTicks && age<150;}
fn lightQuads(){
    let count=5+24*12+216*5+40+66*unitCount+12*wreckCount;
    if blastTicks && age<138 {count=count+396;}
    return count;
}
fn vertex4(i,x,y,z,w,scale) {
    let v=frame+16*i;
    render_float(v,x,scale);render_float(v+4,y,scale);
    render_float(v+8,z,scale);render_float(v+12,w,scale);
}
fn xyz4(i,p,n) {vertex4(i,game_x(p),game_y(p),game_z(p),n,1000);}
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
    if cutReady && !collapsed {buildWreckMesh(4);}
    let camera=sight;let bank=groundRoll;let lean=groundPitch;
    if craterView {camera=craterCamera();bank=0;lean=0;}
    let yaw=game_freecam_yaw(camera);
    let s=fixed3_sin(yaw);let c=fixed3_cos(yaw);
    let pitch=game_freecam_pitch(camera)+lean;
    let fy=fixed3_sin(pitch);let cp=fixed3_cos(pitch);
    let focal=1940-sprint*98/1000+ADS*1850/1000;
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
        focal=focal-(748+spread)*game_min(25,age)/25;
    }
    if craterView {focal=1220;}
    xyz4(0,camera,tick*1000/60);
    // Bank the camera basis in world space so near and distant surfaces
    // move with the eye. Keep the underlying look controller independent.
    let cr=fixed3_cos(bank);let sr=fixed3_sin(bank);
    selectGround(camera,w,h,focal,s,c,fy,cp,sr,cr);
    let ux= -s*fy/1000000;let uz=c*fy/1000000;
    vertex4(1,(c*cr+ux*sr)/1000000,cp*sr/1000000,(s*cr+uz*sr)/1000000,w*1000000/h,1000000);
    vertex4(2,(ux*cr-c*sr)/1000000,cp*cr/1000000,(uz*cr-s*sr)/1000000,focal*1000,1000000);
    vertex4(3,s*cp/1000000,fy,-c*cp/1000000,ADS*1000,1000000);
    vertex4(4,stride*31416/1800000,moving,sprint,recoil,1000);
    vertex4(5,refill*1000/91,state*1000,age*1000/60,hurtFlash,1000);
    vertex4(6,w,h,hp,hud,1);
    xyz4(7,beacon,(!collapsed)*1000);
    vertex4(8,altitude,hullTop,hullRadius,fieldRadius,1000);
    vertex4(9,sweepGun,dodged,focused,shotKind,1);
    let i=0;
    while i<5 {
        let rec=station(i);
        xyz4(10+i,gunPos(i),integrity(i)*1000/mountHealth);
        xyz4(15+i,rec+24,(tick-jammedAt(i))*1000/60);
        xyz4(20+i,aimPoint(i),load64(rec+152)*1000);
        xyz4(25+i,muzzle(i),(tick-load64(rec+144))*1000/60);
        xyz4(33+i,splashAt(i),(tick-load64(splashAt(i)+24))*1000/60);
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
            xyz4(280+i*16+j,spray,(tick-load64(spray+24))*1000/60);
            j=j+1;
        }
        i=i+1;
    }
    xyz4(30,shot,hitAge*1000/60);
    vertex4(31,tilt,lift,pressure,game_abs(liftRate),1000);
    vertex4(32,game_max(1100,w*900/h)*1000,game_max(900,h*1100/w)*1000,planting*1000/plantDuration,shake,1000);
    xyz4(38,shockPoint,(tick-shockTick)*1000/60);
    xyz4(39,charge,fuse*1000/60);
    i=0;
    while i<unitCount {
        let a=trooper(i);
        if down(a) {xyz4(372+i,a+56,-1000-(tick-load64(a+32))*1000/60);}
        else {vertex4(372+i,game_x(a),game_z(a),game_y(a),load64(a+24)*3142/180000,1000);}
        xyz4(720+i,a+80,(tick-load64(a+104))*1000/60);
        let j=0;
        while j<kitParts {
            let p=pieceAt(a,j);let slot=384+2*(i*kitParts+j);
            let extent=kit(j)+24;
            xyz4(slot,p,game_max(game_x(extent),game_max(game_y(extent),game_z(extent))));
            vertex4(slot+1,game_x(p+24),game_y(p+24),game_z(p+24),load64(p+48),1000000);
            j=j+1;
        }
        i=i+1;
    }
    if collapsed {drawWreckFrame();}else {gr_zero(frame+360*16,16);}
    drawMud();
    vertex4(367,wavePeak,groundPitch,groundRoll,wreckDents,1);
    vertex4(368,mudCount,wreckHits,groundOffset(game_x(player),game_z(player)),neckRise,1);
    vertex4(369,blastTicks*1000/60,blastHeight(),ruptureStep*60,wreckLaunched*1000,1000);
    vertex4(370,plumeHeight(),pitRadius,terrainAt(game_x(charge),game_z(charge)),craterView*1000,1000);
    return frame;
}
