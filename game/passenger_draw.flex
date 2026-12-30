// Fixed suit IDs across the seven transports. Split after four ships to
// stay below WebGL2's guaranteed 16 KiB per uniform block. Near and far
// draws read the very same pose, including individual pieces after a hit.
global passengerBuffer=0;
global nearTeams=0;
global farTeams=0;
global passengerEffects=0;
global nearCabins=0;
global farCabins=0;
global viewOrigin=0;
global viewX=0;
global viewY=0;
global viewZ=0;
global viewCone=0;
fn riderBytes(bank){if bank {return 672*16;}return 896*16;}
fn riderPacket(bank){return passengerBuffer+bank*riderBytes(0);}
fn drawnTroops(far){if far {return farTeams;}return nearTeams;}
fn drawnCabins(far){if far {return farCabins;}return nearCabins;}
fn damageSlot(k){return damageBuffer+16*k;}
fn writeSuit(dst,a){
    let j=0;
    while j<kitParts {
        let p=pieceAt(a,j);let extent=suitBox(a,j)+24;
        drawPose(dst,p,p+56,game_max(game_x(extent),game_max(game_y(extent),game_z(extent))));
        dst=dst+32;j=j+1;
    }
}
// Test a conservative sphere against the camera. Only opaque, sealed
// compartments can hide their occupants. An opened bay stays visible
// from either end after its nose and tail have torn away.
fn visibleSphere(p,r){
    let x=game_x(p)-game_x(viewOrigin);let y=game_y(p)-game_y(viewOrigin);let z=game_z(p)-game_z(viewOrigin);
    let forward=(x*viewX+y*viewY+z*viewZ)/1000000;
    if forward< -r {return 0;}
    return (forward+2*r)*(forward+2*r)*viewCone>=dist2(x,y,z)*1000;
}
fn prepareView(camera,w,h,focal,s,fy,c,cp){
    viewOrigin=camera;viewX=s*cp/1000000;viewY=fy;viewZ= -c*cp/1000000;
    let ratio=w*1000/h;
    viewCone=1250+(1000000+ratio*ratio)*1150/(focal*focal);
}
fn drawPassengers(count){
    if !passengerBuffer {
        let n=riderBytes(0)+riderBytes(1);
        passengerBuffer=gr_zero(alloc(n),n);
    }
    nearTeams=0;farTeams=0;nearCabins=0;farCabins=0;passengerEffects=0;
    let info=damageSlot(607);
    render_float(info,walkingDeck+1,1);render_float(info+4,thrown,1);
    render_float(info+8,disembarked,1);render_float(info+12,passengerHits,1);
    let nearest= -1;let radius=18000;let i=0;
    while i<count {
        let s=lander(i);let gate=gateOpen(i);let torn=shipLost(i);
        let d=distance(s,viewOrigin);
        let meta=damageSlot(600+i);
        render_float(meta,gate,1000);render_float(meta+4,seatsAboard(i),1);
        render_float(meta+8,tick-load64(s+64),60);
        let inside=0;
        if !torn && d<radius {nearest=i;radius=d;}
        if !torn && d<6400 {
            let at=landingGear;
            deckRelative(at,s,viewOrigin);
            inside=game_abs(game_x(at))<1520 && game_z(at)> -3630 && game_z(at)<4480 &&
                   game_y(at)>0 && game_y(at)<2680;
        }
        render_float(meta+12,inside,1);
        let visible=game_y(s)<144000 && visibleSphere(s,8800);
        if torn {
            // The bay, nose bulkhead and aft frames separate. A fragment
            // can still be in the camera long after the flight path ends.
            let start=hullRegistered(i);let k=0;
            visible=0;d=999000;
            while k<3 {
                let part=section(start+k);
                if visibleSphere(part,5200) {
                    visible=1;d=game_min(d,distance(viewOrigin,part));
                }
                k=k+1;
            }
        }
        if visible {
            let idx=720+nearCabins;
            if d<20200 {nearCabins=nearCabins+1;}
            else {idx=726-farCabins;farCabins=farCabins+1;}
            render_float(damageSlot(idx),i,1);
        }
        let x0=999000;let x1= -999000;let z0=999000;let z1= -999000;
        let j=0;
        while j<crewCount {
            let a=passenger(i,j);let r=seat(i,j);let id=i*crewCount+j;
            let phase=load64(r);let full=down(a);
            if full {phase=3;}
            airVector(damageSlot(608+id),a,phase*1000,1000);
            let contact=a+80;let ageMs=battleMillis(load64(a+104));
            if full && tick-load64(a+32)<19 {
                contact=a+56;ageMs= -1000-battleMillis(load64(a+32));
            }
            if ageMs<380 && visibleSphere(contact,2580) {
                airVector(damageSlot(735+passengerEffects),contact,ageMs,1000);
                passengerEffects=passengerEffects+1;
            }
            if phase==DEPLOYED || (phase==THROWN && game_y(a)<1650) {
                x0=game_min(x0,game_x(a));x1=game_max(x1,game_x(a));
                z0=game_min(z0,game_z(a));z1=game_max(z1,game_z(a));
            }
            let show=((phase!=ON_DECK && phase!=FALLEN) || gate || inside || breachCount(i)) && visibleSphere(pieceAt(a,0),1660);
            if full && !show {
                let k=1;
                while k<kitParts && !show {show=visibleSphere(pieceAt(a,k),700);k=k+1;}
            }
            if show {
                let idx=664+nearTeams;
                if distance(viewOrigin,a)<15600 {nearTeams=nearTeams+1;}
                else {idx=719-farTeams;farTeams=farTeams+1;}
                render_float(damageSlot(idx),id,1);
                writeSuit(passengerBuffer+id*kitParts*32,a);
            }
            j=j+1;
        }
        let bounds=damageSlot(728+i);
        render_float(bounds,x0-1420,1000);render_float(bounds+4,z0-1420,1000);
        render_float(bounds+8,x1+1420,1000);render_float(bounds+12,z1+1420,1000);
        i=i+1;
    }
    render_float(damageSlot(727),nearest,1);
    render_float(damageSlot(727)+4,passengerEffects,1);
}
