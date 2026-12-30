// Only one breach ends the fight. Fold the shins, thighs and trunk
// about shared knees and hips. Each record is sin, cos, and the moved
// YZ pivot, in millionths. The armour and the last flash use this pose.
global fallRig=0;
global fallFrom=0;
global fallenSteel=0;
global steelLength=0;
global steelImpact= -1000;
global steelQuiet=0;
global shoulderImpact= -1000;
fn resetFall(){
    if !fallRig {fallRig=alloc(96);fallFrom=alloc(176+fighterBytes());fallenSteel=alloc(256);}
    gr_zero(fallRig,96);gr_zero(fallenSteel,256);
    steelLength=0;steelImpact= -1000;shoulderImpact= -1000;steelQuiet=0;
}
// Start from the pose that was actually hit, including a half-finished
// countercut. Normalised quaternion interpolation avoids a one-frame
// jump into the default stance before the knees give way.
fn loosen(q,from,t){
    let dot=0;let j=0;
    while j<32 {dot=dot+load64(from+j)*load64(q+j);j=j+8;}
    let sign=1;if dot<0 {sign= -1;}
    let length=0;j=0;
    while j<32 {
        let v=((1000-t)*load64(from+j)+t*sign*load64(q+j))/1000;
        store64(q+j,v);length=length+v*v;j=j+8;
    }
    length=game_max(1,fixed3_root(length));j=0;
    while j<32 {store64(q+j,load64(q+j)*1000000/length);j=j+8;}
}
fn relaxGuard(id,pose){
    let age=breached-1;
    let drop=easeFlight(age,28);let arm=easeFlight(age,23);
    store64(pose+168,load64(guardAt(id)+48));
    composeLimb(pose,14400,0,-13000);
    composeLimb(pose+32,17600,-21000,-22000);
    composeLimb(pose+64,6700,7000,13100);
    let i=0;
    while i<3 {
        loosen(pose+32*i,fallFrom+i*32,arm);i=i+1;
    }
    i=96;
    while i<160 {
        let v=0;if i==104 || i==120 {v=1000000;}
        store64(pose+i,(load64(fallFrom+i)*(1000-drop)+v*drop)/1000);
        i=i+8;
    }
    if id<vanguard {
        let rig=fighterPose(id);
        composeLimb(rig,0,0,4100);
        composeLimb(rig+32,-3000,5500,-2300);
        composeLimb(rig+64,-11600,1800,6800);
        composeLimb(rig+96,8300,0,0);
        i=0;
        while i<4 {
            loosen(rig+32*i,fallFrom+176+i*32,arm);i=i+1;
        }
        i=128;
        while i<160 {
            store64(rig+i,load64(fallFrom+176+i)*(1000-drop)/1000);
            i=i+8;
        }
        while i<fighterBytes() {
            axisQ(rig+i,0,0);
            loosen(rig+i,fallFrom+176+i,drop);i=i+32;
        }
    }
    return pose;
}
fn bendAt(slot,angle,y,z){
    let p=fallRig+slot*32;
    store64(p,fixed3_sin(angle));store64(p+8,fixed3_cos(angle));
    store64(p+16,y);store64(p+24,z);
}
fn foldGuard(){
    let t=breached-1;
    let sink=easeFlight(t-4,27);let drop=easeFlight(t-25,24);
    let settle=easeFlight(t-49,7)-easeFlight(t-56,10);
    let a=guardAt(breachIndex);let yaw=load64(a+48);
    let s=fixed3_sin(yaw);let c=fixed3_cos(yaw);
    let hip=terrainAt(game_x(a)-s*72/100000,game_z(a)-c*72/100000);
    let head=terrainAt(game_x(a)-s*15/10000,game_z(a)-c*15/10000);
    let slope=fixed3_atan2_mdeg(head-hip,780);
    let lie=game_clamp((slope+540000)%360000-180000,-17000,17000);
    bendAt(0,28*sink-78*drop,93000,0);
    bendAt(1,-64*sink-51*drop+3*settle,
           93000+load64(fallRig+8)*416/1000,load64(fallRig)*416/1000);
    let y=load64(fallRig+48)+load64(fallRig+40)*421/1000;
    let z=load64(fallRig+56)+load64(fallRig+32)*421/1000;
    y=y+game_clamp(hip-game_y(a),-209,259)*drop;
    bendAt(2,19*sink-105*drop+lie*drop/1000+5*settle,y,z);
    if t==49 {
        let p=fallenSteel+224;
        game_vector(p,game_x(a)-s*12/10000,head,game_z(a)-c*12/10000);
        shoulderImpact=tick;
        worldSound(32,p,373,764);worldSound(14,p,243,997);
    }
}
// The sword is a free rod after the grip opens. Each end stores XYZ,
// velocity and its previous position. Preserve length after gravity
// and terrain response, even when only the point hits the mud.
fn steelEnd(j){return fallenSteel+j*72;}
fn steelGround(p){
    let floor=terrainAt(game_x(p),game_z(p))+16;
    if p==fallenSteel {floor=floor+18;}
    if game_y(p)>=floor {return 0;}
    store64(p+8,floor);
    return 1;
}
fn settleSteel(){
    let a=steelEnd(0);let b=steelEnd(1);let i=0;
    while i<5 {
        let d=game_max(1,distance(a,b));let j=0;
        while j<3 {
            let at=a+j*8;let end=b+j*8;
            let move=(load64(end)-load64(at))*(d-steelLength)/(2*d);
            store64(at,load64(at)+move);store64(end,load64(end)-move);
            j=j+1;
        }
        steelGround(a);steelGround(b);i=i+1;
    }
}
fn dropSword(){
    if steelQuiet>=6 {return 0;}
    let j=0;
    while j<2 {
        let p=steelEnd(j);let v=p+24;let prev=p+48;
        gr_copy(prev,p,24);
        if !steelLength {
            if !j {skinPoint(p,breachIndex,14,-220,1028,60);}
            else {skinPoint(p,breachIndex,14,-875,229,430);}
            let yaw=load64(guardAt(breachIndex)+48);
            let out=11+9*j;
            game_vector(v,game_x(p)-game_x(prev)-out*fixed3_cos(yaw)/1000000,
                        game_y(p)-game_y(prev)+7-10*j,game_z(p)-game_z(prev)+out*fixed3_sin(yaw)/1000000);
        }else{
            // 9.81 m/s^2 at 60 Hz. Carry the fractional mm between steps.
            let g=breached*9810/3600-(breached-1)*9810/3600;
            game_vector(p,game_x(p)+game_x(v),game_y(p)+game_y(v)-g,game_z(p)+game_z(v));
        }
        j=j+1;
    }
    if !steelLength {
        if breached>=10 {
            let q=fallenSteel+144;
            gr_copy(q,fieldOrientation(breachIndex,6),32);
            if breachIndex<vanguard {composeQ(q,q,fighterPose(breachIndex)+96);}
            steelLength=distance(steelEnd(0),steelEnd(1));
        }
        return 0;
    }
    settleSteel();
    let rest=1;j=0;
    while j<2 {
        let p=steelEnd(j);let v=p+24;let prev=p+48;
        let x=game_x(p)-game_x(prev);let y=game_y(p)-game_y(prev);let z=game_z(p)-game_z(prev);
        if game_y(p)<=terrainAt(game_x(p),game_z(p))+17+18*(!j) {
            if game_y(v)< -13 && steelImpact<0 {
                steelImpact=tick;gr_copy(fallenSteel+184,p,24);
                worldSound(30,p,343,712);worldSound(35,p,302,1291);
            }
            x=x*7/10;z=z*7/10;y=game_max(0,-game_y(v)/4);
        }else {rest=0;}
        if dist2(x,y,z)>9 {rest=0;}
        game_vector(v,x,y,z);j=j+1;
    }
    if rest {steelQuiet=steelQuiet+1;}else {steelQuiet=0;}
}
