// The inside four files take the opposing pairs on either side of the
// player. Both the approach and the counter use the live opponent.
global flankBlocks=0;
fn flankOpponent(j){return 2+j-2*(j%2);}
fn guardOpponent(id){
    if !id {return -1;}
    let j=id-2+2*(id%2);
    if j<0 || j>=escortCount || down(escortSuit(j)) {return -1;}
    return j;
}
fn startPass(f,a,j){
    let target=guardAt(flankOpponent(j));
    let t=load64(f+120);
    if load64(target+56) {t=0;}
    else if t {
        t=t+1;
        if t>=162+11*j {t=0;}
    }else if planarDistance(a,target)<=1590 {t=1;}
    store64(f+120,t);
    if t==12 {worldSound(29,a,197,970+j*61);}
    if t==101 {worldSound(29,target,226,841+j*39);}
}
// Advance into the thrust, then snap back on real field contact.
fn fileThrust(f){
    let t=load64(f+120);
    let since=tick-load64(f+96);
    if since<t {
        // Start the rebound from the extension at impact, even on a
        // glancing blow that stopped the arm early.
        return easeFlight(t-since-10,15)*(1000-easeFlight(since,13))/1000;
    }
    return easeFlight(t-10,15)-easeFlight(t-29,16);
}
fn fileDodge(f){
    let t=load64(f+120);
    return easeFlight(t-79,21)-easeFlight(t-114,34);
}
fn fileAttack(id){
    let j=guardOpponent(id);
    if j<0 {return 0;}
    let t=load64(escort(j)+120)-46;
    if t>=1 && t<94 {return t;}
    return 0;
}
// Pull the hand back first, then drive through. A real field contact
// turns the wrist out and interrupts the lunge at its current length.
fn windThrust(f){
    let t=load64(f+120);
    return easeFlight(t,10)-easeFlight(t-10,13);
}
fn checkHand(f){
    let t=tick-load64(f+96);
    if t<0 || t>=load64(f+120) {return 0;}
    return easeFlight(t,7)-easeFlight(t-7,23);
}
fn fileArms(a,f,shoulder,spine,draw,grip,thrust,evade,carry,sway,bare,run){
    let coil=windThrust(f);let knock=checkHand(f);
    let side= -1;
    while side<=1 {
        let target=gripAt(side);
        // Release the forward grip first. Reach to the belt for the
        // new weapon while the rifle rides up its sling.
        let release=easeFlight(draw-26,430);
        let x= -114-coil/15-thrust/10-evade/23;
        let y= -53+coil/16-thrust/30+evade/10;
        let z= -346-coil/9+thrust/9+evade/24;
        if side>0 {
            release=easeFlight(draw-247,533);
            x=217+coil/18-thrust/14-evade/11+knock/20;
            y= -144-coil/10+thrust/9+evade/5+knock/12;
            z= -405+coil/7-thrust/7+evade/10+knock/17;
        }
        let guard=grip-carry;
        let swing=side*sway;
        let belt=easeFlight(draw-235,603);
        // The elbow hangs close to the ribs during the backswing. Let
        // the forearm fold as the hand comes forward past the belt.
        let lowX=side*(246+game_abs(swing)/55);
        let lowY= -538+game_abs(swing)/39-47*(side<0)-swing/53;
        let lowZ= -102+142*swing/1000;
        // Fold the elbows and drive the hands in opposition to the
        // thighs when running. The low knife clears the passing knee.
        lowY=lowY+run*(151-78*swing/1000)/1000;
        lowZ=lowZ+run*(-26+116*swing/1000)/1000;
        x=gaitMix(lowX,x,guard);y=gaitMix(lowY,y,guard);z=gaitMix(lowZ,z,guard);
        if side>0 {
            let unsheathe=fixed3_sin(bare*180)/1000;
            x=x+(1000-belt)/7+unsheathe/20;
            y=y+unsheathe/6;
            z=z-(1000-belt)/6-unsheathe/9;
        }
        game_vector(target,gaitMix(game_x(target),x,release),gaitMix(game_y(target),y,release),
                          gaitMix(game_z(target),z,release));
        let flare=386+release/4+knock/5;
        fitSleeve(a,shoulder,spine,side,target,flare-release*(1000-guard)/2110);
        side=side+2;
    }
}
// Test the curved blade in two lengths, from the guard to the middle
// bevel and from there to the horn tip. Only a physical touch flashes.
fn fileContact(f,id){
    let a=duelScratch;let b=a+24;let d=b+24;
    offsetPose(a,f+32,f+56,-53,8,-75);
    offsetPose(b,f+32,f+56,-123,9,-176);
    offsetPose(d,f+32,f+56,-194,-12,-279);
    let i=0;
    while i<2 {
        let length=game_max(1,distance(a,b));
        let x=game_x(b)-game_x(a);let y=game_y(b)-game_y(a);let z=game_z(b)-game_z(a);
        guardIndex= -1;guardDepth=length+1;
        armourRay(id,a,x*1000000/length,y*1000000/length,z*1000000/length);
        if guardIndex==id {
            game_vector(d,game_x(a)+x*guardDepth/length,game_y(a)+y*guardDepth/length,game_z(a)+z*guardDepth/length);
            glance(f+32,d,id,3);
            store64(f+96,tick);return 1;
        }
        a=b;b=d;i=i+1;
    }
    return 0;
}
fn checkFiles(){
    let i=0;
    while i<4 && i<escortCount {
        let f=escort(i);let t=load64(f+120);let id=flankOpponent(i);
        if t>=11 && t<=29 && tick-load64(f+96)>30 && !down(escortSuit(i)) && !load64(guardAt(id)+56) {
            fileContact(f,id);
        }
        i=i+1;
    }
}
