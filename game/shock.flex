// The close-pressure response is driven by actual projectile contacts.
// A one-second burst feeds a damped view spring and a bounded hearing
// envelope. Neither moves the aiming ray or applies any damage.
global pressure=0;
global lift=0;
global tilt=0;
global liftRate=0;
global tiltRate=0;
global shockPoint=0;
global shockTick=-1000;
global earDamp=0;
global dullLeft=0;
global dullRight=0;

fn resetHearing(){
    earDamp=0;dullLeft=0;dullRight=0;
}
fn resetShock(){
    pressure=0;lift=0;tilt=0;liftRate=0;tiltRate=0;shockTick=-1000;
    if !shockPoint {shockPoint=alloc(24);}
    game_vector(shockPoint,0,0,0);resetHearing();
}
fn advanceShock(){
    pressure=pressure*94/100;
    liftRate=liftRate*72/100-lift*19/100;
    tiltRate=tiltRate*72/100-tilt*19/100;
    lift=game_clamp(lift+liftRate,-1000,1000);
    tilt=game_clamp(tilt+tiltRate,-1000,1000);
    // Within five units, integer spring forces round down to zero.
    if !liftRate && game_abs(lift)<6 {lift=0;}
    if !tiltRate && game_abs(tilt)<6 {tilt=0;}
}
fn shockAt(at,dx,dz,d){
    if d>=8500 {return 0;}
    let strength=game_min(1000,(8500-d)*(8500-d)/53000);
    let impulse=strength*(1100-pressure)/1100;
    pressure=game_min(1000,pressure+impulse);
    let turn=game_freecam_yaw(sight);
    let side=(dx*fixed3_cos(turn)+dz*fixed3_sin(turn))/game_max(800,d);
    let kick=impulse/2+strength/12;
    liftRate=liftRate+kick;tiltRate=tiltRate+side*kick/1000000;
    shake=game_max(shake,strength*2/3);
    if d<6500 && tick-shockTick>=13 {
        gr_copy(shockPoint,at,24);shockTick=tick;
    }
}
// Keep the two channels independent. The leading crack cuts through before
// the upper frequencies soften, then the rain and the whistles come back.
fn pressureMix(p,left,right){
    let target=pressure*256;
    earDamp=earDamp+(target-earDamp)/192;
    dullLeft=dullLeft+(left-dullLeft)/8;
    dullRight=dullRight+(right-dullRight)/8;
    let wet=earDamp/320;
    as_stereo_s16(p,as_limit(left+(dullLeft-left)*wet/1000),
                    as_limit(right+(dullRight-right)*wet/1000));
}
