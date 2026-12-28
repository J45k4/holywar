// The buried half of the charge's blast. Compute its footprint just once.
// Each 8-byte record contains grid X/Z, the net change in millimetres,
// the arrival tick of the radial front and the exposed soil fraction.
global pitRadius=6200;
global pitDepth=4800;
global pitTicks=20;
global pitNodes=0;
global pitEnd=0;
global pitRow=0;
global pitLast=0;

fn beginExcavation(x,z){
    let cx=x+102400;let cz=z+92400;
    let extent=pitRadius*14/10;
    let span=extent/100+3;
    if !pitNodes {pitNodes=alloc(span*span*8);}
    pitEnd=pitNodes;
    let x0=game_max(2,(cx-extent)/200);let x1=game_min(1022,(cx+extent)/200);
    pitRow=game_max(2,(cz-extent)/200);pitLast=game_min(1022,(cz+extent)/200);
    terrainChanged(x0,pitRow,x1,pitLast);
    let j=pitRow;
    while j<=pitLast {
        let i=x0;let dz=j*200-cz;
        while i<=x1 {
            let dx=i*200-cx;
            let r=fixed3_root(dx*dx+dz*dz)*1000/pitRadius;
            if r<1370 {
                let key=(i*3301+j*7349)*1103515245;
                let grit=(((key^(key>>13))>>7)&127)-64;
                r=r+r*grit/4000;
                // Rounded floor, steep cut through the bank, thrown-up lip.
                let wall=game_clamp((r-535)*1000/480,0,1000);
                let bowl=1000-wall*wall*(3000-2*wall)/1000000;
                let depth=pitDepth*(1000-r*r/1780)/1000+grit;
                let lip=game_max(0,305-game_abs(r-1060));
                let spoil=lip*lip*(550+grit*2)/93025;
                let old=sa_s16(address(i,j));
                let cut=game_max(0,old+depth)*bowl/1000;
                let delta=game_min(680-old,spoil-cut);
                game_short(pitEnd,i);game_short(pitEnd+2,j);
                game_short(pitEnd+4,delta);
                store8(pitEnd+6,game_min(10,r/113));
                store8(pitEnd+7,game_clamp((1370-r)*255/335,0,255));
                pitEnd=pitEnd+8;
            }
            i=i+1;
        }
        j=j+1;
    }
    // Apply the ignition tick even when a replay fires the charge directly.
    advanceExcavation(0);
}
// Apply differences of a ten-tick ease-out. Later tracer cuts and changes
// to the wave field survive while the rim is still moving outwards.
fn advanceExcavation(elapsed){
    if pitEnd==pitNodes {return 0;}
    let p=pitNodes;
    while p<pitEnd {
        let t=elapsed-load8(p+6);
        if t>=0 && t<10 {
            let node=address(sa_s16(p),sa_s16(p+2));
            let delta=sa_s16(p+4);
            let before=delta*t*(20-t)/100;
            let after=delta*(t+1)*(19-t)/100;
            let soil=0;
            if !t {soil=load8(p+7);}
            writeSoil(node,game_clamp(sa_s16(node)+after-before,-pitDepth-200,680),soil);
        }
        p=p+8;
    }
    dirtyLo=game_min(dirtyLo,pitRow);dirtyHi=game_max(dirtyHi,pitLast);
}
