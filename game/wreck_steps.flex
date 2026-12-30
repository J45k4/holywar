// A fast landing needs 240 or 480 Hz. An unrelated pile or a body high
// in the air stays at 120 Hz. Potentially touching bodies always share
// the finest rate in their connected set for the whole 60 Hz tick.
global stepQueue=0;
fn landingRate(id,s){
    if load64(s+88)>=1400 || !wreckAwake(s) {return 2;}
    let v=wreckBody(id)+64;let speed2=ph_vdot(v,v);
    if ph_lt(0x44440000,speed2) {return 8;} // 28 m/s
    if ph_lt(0x43440000,speed2) {return 4;} // 14 m/s
    return 2;
}
fn sweptBounds(){
    let i=0;
    while i<rigidCount {
        let v=wreckBody(rigidId(i))+64;
        let speed=game_ph_mm(ph_sqrt(ph_vdot(v,v)));
        let spin=game_ph_mm(ph_sqrt(ph_vdot(v+24,v+24)));
        // A vertex moves at most the translation plus arc length. Add
        // skin for gravity, split correction and rounding.
        store64(section(rigidId(i))+288,110+(speed+spin*load64(cell(rigidId(i))+104)/1000)/60);
        i=i+1;
    }
}
fn shareRate(rate){
    let i=0;let head=0;let tail=0;
    while i<rigidCount {
        let s=section(rigidId(i));
        if load64(s+280)==rate {store64(stepQueue+tail,s);tail=tail+8;}
        i=i+1;
    }
    while head<tail {
        let a=load64(stepQueue+head);head=head+8;
        i=0;
        while i<rigidCount {
            let b=section(rigidId(i));
            if load64(b+280)<rate {
                let r=load64(a+288)+load64(b+288);
                if load64(a+80)<=load64(b+104)+r && load64(b+80)<=load64(a+104)+r &&
                   load64(a+96)<=load64(b+120)+r && load64(b+96)<=load64(a+120)+r &&
                   load64(a+88)<=load64(b+112)+r && load64(b+88)<=load64(a+112)+r {
                    store64(b+280,rate);store64(stepQueue+tail,b);tail=tail+8;
                }
            }
            i=i+1;
        }
    }
    return tail;
}
fn advanceSections(fastest){
    let rates=2;
    if fastest>2 {
        sweptBounds();
        if fastest==8 {shareRate(8);rates=rates|8;}
        if shareRate(4) {rates=rates|4;}
    }
    // Halving the time step also halves the exponent of air drag.
    let rate=2;let dt=0x3c088889;let linear=0x3f7fc000;let angular=0x3f7f4000;
    while rate<=fastest {
        if rates&rate {
            store64(wreckWorld+120,dt);
            let remaining=rate;
            while remaining {
                if !wreckStep(rate,linear,angular) {return 0;}
                remaining=remaining-1;
            }
        }
        rate=rate*2;dt=ph_mul(dt,0x3f000000);
        linear=ph_sqrt(linear);angular=ph_sqrt(angular);
    }
    return 1;
}
