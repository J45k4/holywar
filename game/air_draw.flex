// A separate block fits beside the existing frame and mud blocks on
// WebGL2. Pack occupied slots together, including the fading smoke.
import "passenger_draw.flex";
global airBuffer=0;
global visibleMissiles=0;
global drawOrder=0;
global damageBuffer=0;
global ventCount=0;
global blendPose=0;
fn ventQuads(){
    if !ventCount {return 0;}
    return ventCount*72+aboard*240;
}
fn damagePacket(){return damageBuffer;}
fn shipVectors(){return 2+3*airParts+48+1;}
fn damageBytes(){return 1022*16;}
fn airBytes(){return (16+39*missileSlots+3*(firstGunner-firstBreaker))*16;}
fn airPacket(){return airBuffer;}
fn airRounds(){return visibleMissiles;}
fn airQuads(){return 288*fleetSize()+288*visibleMissiles;}
fn airVector(dst,p,extra,scale){
    render_float(dst,game_x(p),scale);render_float(dst+4,game_y(p),scale);
    render_float(dst+8,game_z(p),scale);render_float(dst+12,extra,scale);
}
// A suit and its equipment share position and rotation samples. Follow
// the shorter quaternion arc even if consecutive poses change sign.
fn drawPose(dst,now,old,extra){
    let p=now;
    if renderLag && game_abs(game_z(now)-game_z(old))<4000 {
        if !blendPose {blendPose=alloc(56);}
        p=blendPose;
        let dot=0;let j=24;
        while j<56 {dot=dot+load64(now+j)*load64(old+j);j=j+8;}
        let sign=1;if dot<0 {sign= -1;}
        j=0;while j<24 {store64(p+j,axisAt(now+j,old+j,renderLag));j=j+8;}
        let norm=0;
        while j<56 {
            let a=load64(now+j);
            let q=a+(sign*load64(old+j)-a)*renderLag/1000000;
            store64(p+j,q);norm=norm+q*q;j=j+8;
        }
        let length=game_max(1,fixed3_root(norm));
        j=24;while j<56 {store64(p+j,load64(p+j)*1000000/length);j=j+8;}
    }
    airVector(dst,p,extra,1000);
    airVector(dst+16,p+24,load64(p+48),1000000);
}
// Draw distant bursts before nearby ones. Slot allocation order cannot
// decide whether a flash is in front of, or behind, a cloud of mud.
fn sortFlights(camera){
    visibleMissiles=0;let i=0;
    while i<missileSlots {
        let m=missile(i);
        if load64(m+48) {
            let d=distance(camera,m);let p=drawOrder+visibleMissiles*16;
            while p>drawOrder && load64(p-8)<d {
                store64(p,load64(p-16));store64(p+8,load64(p-8));p=p-16;
            }
            store64(p,m);store64(p+8,d);
            visibleMissiles=visibleMissiles+1;
        }
        i=i+1;
    }
}
fn drawAir(camera){
    if !airBuffer {
        airBuffer=gr_zero(alloc(airBytes()),airBytes());drawOrder=alloc(missileSlots*16);
    }
    let count=fleetSize();drawDamage(count);drawPassengers(count);let i=0;
    while i<count {
        let s=lander(i);let dst=airBuffer+16+i*32;
        drawPose(dst,s,airframeState(i),load64(s+56));
        i=i+1;
    }
    visibleMissiles=0;if count {sortFlights(camera);}
    i=0;
    while i<visibleMissiles {
        let m=load64(drawOrder+i*16);
        let dst=airBuffer+(16+39*i)*16;
        let phase=load64(m+48);let tip=m;
        if renderLag && phase<3 && tick>load64(m+56) && tick>load64(m+64) {
            // The post-gravity velocity is the whole completed segment.
            // Use the exact contact sample on the tick a rocket turns.
            let v=m+24;
            tip=game_vector(missileScratch,game_x(m)-game_x(v)*renderLag/1000000,
                game_y(m)-game_y(v)*renderLag/1000000,game_z(m)-game_z(v)*renderLag/1000000);
        }
        airVector(dst,tip,phase*1000,1000);
        airVector(dst+16,m+24,battleMillis(load64(m+56)),1000);
        airVector(dst+32,m+80,battleMillis(load64(m+64)),1000);
        airVector(dst+48,m+104,battleMillis(load64(m+72))*1000,1000000);
        airVector(dst+576,m+1168,load64(m+136)*1000,1000);
        airVector(dst+592,m+1192,load64(m+1216)*31416/1800000,1000);
        airVector(dst+608,m+1240,load64(m+1264)*1000,1000000);
        let n=load64(m+128);let j=0;
        while j<32 && j<n {
            let p=m+144+((n-1-j)%32)*32;
            airVector(dst+64+j*16,p,battleMillis(load64(p+24)),1000);
            j=j+1;
        }
        // Each history quad reads its own age. Invalidate the whole
        // tail when a short new flight replaces a long one.
        while j<32 {render_float(dst+64+j*16+12,-1,1);j=j+1;}
        i=i+1;
    }
    render_float(airBuffer,count,1);render_float(airBuffer+4,visibleMissiles,1);
    render_float(airBuffer+8,shieldHits,1);render_float(airBuffer+12,missileHits,1);
    render_float(airBuffer+240,firedMissiles,1);render_float(airBuffer+244,footShots,1);
    // Keep these outside the sorted missile list. Each stream has a
    // persistent owner, including while its impact mark cools down.
    i=firstBreaker;
    while i<firstGunner {
        let b=breaker(i);let row=airBuffer+(16+39*missileSlots+3*(i-firstBreaker))*16;
        airVector(row,b,load64(b+48),1000);
        airVector(row+16,b+24,battleMillis(load64(b+72)),1000);
        render_float(row+32,load64(b+56),1000);
        render_float(row+36,load64(b+80),1000);
        render_float(row+40,battleMillis(load64(b+64)),1000);
        render_float(row+44,pressureAtSuit(b),1000);
        i=i+1;
    }
}
fn drawDamage(count){
    if !damageBuffer {
        damageBuffer=gr_zero(alloc(damageBytes()),damageBytes());
        let j=0;
        while j<airParts {
            airVector(damageBuffer+(j+1)*16,airBox(j),load64(flightHull(j)+104),1000);
            j=j+1;
        }
    }
    // The sealed bay still needs the actual perforations before any
    // exterior ships are visible. Store each tunnel in unbroken hull space.
    let ship=0;ventCount=0;
    while ship<shipCount {
        let base=damageSlot(791+ship*17);let n=breachCount(ship);
        render_float(base,n,1);
        let j=0;
        while j<n {
            let at=breach(ship,j);let dst=base+16+32*j;
            let elapsed=tick-load64(at+48);
            if elapsed<275 && (ship<count || (aboard && ship==shipCount-1)) {
                let vent=damageSlot(910+ventCount);
                render_float(vent,ship,1);render_float(vent+4,j,1);
                ventCount=ventCount+1;
            }
            airVector(dst,at,elapsed*1000/60,1000);
            airVector(dst+16,at+24,load64(at+56)*1000000,1000000);
            let floorAge= -1000;
            if load64(at+88) {floorAge=(tick+exitTick+1-load64(at+88))*1000/60;}
            airVector(damageSlot(966+8*ship+j),at+64,floorAge,1000);
            j=j+1;
        }
        ship=ship+1;
    }
    render_float(damageBuffer,lostShips,1);render_float(damageBuffer+4,cannonHits,1);
    render_float(damageBuffer+8,shardHits,1);render_float(damageBuffer+12,airDents,1);
    let i=0;
    while i<count {
        let a=airframeState(i);let dst=damageBuffer+(1+airParts+i*shipVectors())*16;
        let elapsed=tick-load64(a+120);
        airVector(dst,a+72,battleMillis(load64(a+64)),1000);
        render_float(dst+16,load64(a+56),100);render_float(dst+20,load64(a+104),1);
        render_float(dst+24,elapsed,60);render_float(dst+28,load64(a+96),1);
        if shipLost(i){
            // Bound the shadow of the current debris cloud. Outside this
            // rectangle the ground shader can skip all eleven projections.
            let bounds=dst+(shipVectors()-1)*16;
            let x0=1000000;let z0=1000000;let x1= -1000000;let z1= -1000000;
            dst=dst+32;
            let j=0;
            while j<airParts {
                let id=hullRegistered(i)+j;let s=section(id);
                let reach=load64(flightHull(j)+104)*2;
                x0=game_min(x0,game_x(s)-reach);x1=game_max(x1,game_x(s)+reach);
                z0=game_min(z0,game_z(s)-reach);z1=game_max(z1,game_z(s)+reach);
                airVector(dst,s,battleMillis(load64(s+72)),1000);
                airVector(dst+16,s+24,load64(s+48),1000000);
                let b=wreckBody(id);
                render_float(dst+32,game_ph_mm(load64(b+64)),1000);
                render_float(dst+36,game_ph_mm(load64(b+72)),1000);
                render_float(dst+40,game_ph_mm(load64(b+80)),1000);
                render_float(dst+44,load64(s+64),1);
                j=j+1;dst=dst+48;
            }
            render_float(bounds,x0,1000);render_float(bounds+4,z0,1000);
            render_float(bounds+8,x1,1000);render_float(bounds+12,z1,1000);
            j=0;
            while j<2 && elapsed<=1500 {
                let k=0;
                while k<24 {
                    let sample=elapsed/5-k;
                    if sample<0 {render_float(dst+12,-1,1);}
                    else {airVector(dst,crashTrail(i,j,sample),(elapsed-sample*5)*1000/60,1000);}
                    dst=dst+16;k=k+1;
                }
                j=j+1;
            }
        }
        i=i+1;
    }
}
