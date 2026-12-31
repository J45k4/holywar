// The first six suits in the field and the six faces by the ramp have a
// fixed place in this table. Keep solver histories across disembarkation.
// Rukan wears his head shaved in both groups.
import "groom.flex";
global hairRigs=0;
global hairMotion=0;
global hairScratch=0;
global hairRange=0;
fn hairHistory(i) {return hairMotion+88*i;}
fn hairWetness(i) {return load64(hairHistory(i)+80);}
fn hairRig(i) {
    if !hairRigs || i<0 || i>=12 {return 0;}
    return load64(hairRigs+8*i);
}
fn drapeRig(i) {
    if !hairRigs || i<0 || i>=12 {return 0;}
    return load64(hairRigs+96+8*i);
}
// Put the leader opposite Izem by the camera. The same record follows
// the passenger through the ramp, evacuation and transfer to the escort.
fn squadRole(i) {
    if i==6 {return 4;}
    if i==10 {return 0;}
    return i%6;
}
fn hairActor(i) {
    if i<6 {return trooper(i);}
    return passenger(6,i-6);
}
fn resetHair() {
    if !hairRigs {return 0;}
    gr_zero(hairMotion,12*88);
    let i=0;
    while i<12 {
        if hairRig(i) {strand_reset(hairRig(i));}
        if drapeRig(i) {strand_reset(drapeRig(i));}
        i=i+1;
    }
    return 1;
}
fn moveHair(i,inside) {
    let actor=hairActor(i);let head=pieceAt(actor,1);let q=head+24;let m=hairHistory(i);
    let g=hairRig(i);let root=hairScratch;let local=hairScratch+24;
    // Use a point near the crown. Rotation as well as translation changes
    // its acceleration. Low-pass the mm-quantised samples before applying it.
    turnVector(root,q,0,850,-210,1);
    let k=0;
    while k<24 {
        let x=10*load64(head+k)+load64(root+k);
        let v=x-load64(m+k);let a=0;
        if !load64(m+72) || game_abs(v)>4500 {v=0;}
        else {
            // Part of the acceleration is carried by the stiff hairline.
            // Limit the impulse from a change of state into a ragdoll.
            a=game_clamp((v-load64(m+24+k))*160,-17000,17000);
            a=(a+2*load64(m+48+k))/3;
        }
        store64(m+k,x);store64(m+24+k,v);store64(m+48+k,a);k=k+8;
    }
    // The squad starts outside. Passengers stay dry on the deck and
    // gradually take on water after crossing the ramp or being ejected.
    let wet=load64(m+80);
    if !load64(m+72) && i<6 {wet=1000;}
    if !inside {wet=game_min(1000,wet+2+(1000-wet)/72);}
    store64(m+72,1);store64(m+80,wet);
    let wind=0;
    if !inside {wind=3200+fixed3_sin((tick*1850+i*47000)%360000)/550;}
    turnVector(local,q,wind-load64(m+48),-9810-load64(m+56),wind/3-load64(m+64),-1);
    stormHairMaterial(g,wet);
    if !strand_step(g,game_x(local),game_y(local),game_z(local)) {return 0;}
    if drapeRig(i) {
        turnVector(local,pieceAt(actor,13)+24,wind-load64(m+48),-9810-load64(m+56),wind/3-load64(m+64),-1);
        return drapeStep(drapeRig(i),squadRole(i)==5,wet,game_x(local),game_y(local),game_z(local));
    }
    return 1;
}
fn stepHair() {
    if !hairRigs {return 0;}
    let sealed=aboard || !shipLost(6);
    let i=0;
    while i<6 {
        if !aboard && hairRig(i) {moveHair(i,0);}
        if (aboard || airActive) && hairRig(6+i) {
            moveHair(6+i,aboard || (sealed && load64(seat(6,i))==ON_DECK));
        }
        i=i+1;
    }
    return 1;
}
