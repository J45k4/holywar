// The two 16 KiB uniform blocks carry articulated fighters only.
// Stream the other guards as static stances at two mesh resolutions.
// A change of detail never changes the soldier's world ID or position.
global poseSlots=160;
global packedArmy= -1;
global lineUniforms=0;
global skeletons=0;
global shieldsDrawn=0;
global litActors=0;
global nearGuards=0;
global farGuards=0;
global visibleFiles=0;
global armyGroup=0;
global guardNodes=0;
fn linePacket(){return lineUniforms;}
fn lineBytes(){return 997*16;}
fn boneBytes(){return poseSlots*80;}
fn bonePacket(){return skeletons;}
fn glanceQuads(){return shieldsDrawn;}
fn frontCount(){return nearGuards;}
fn rearCount(){return farGuards;}
fn knifeFiles(){return visibleFiles;}
fn lineSlot(i){return lineUniforms+i*16;}
fn line4(i,x,y,z,w,scale){
    let dst=lineSlot(i);
    render_float(dst,x,scale);render_float(dst+4,y,scale);
    render_float(dst+8,z,scale);render_float(dst+12,w,scale);
}
// One shell per illuminated fighter, even during simultaneous hits.
// All impacts on that fighter are shaded together on the same surface.
fn illuminate(id,mode,amount){
    let i=0;
    while i<shieldsDrawn {
        if load64(litActors+i*8)==id {return 0;}
        i=i+1;
    }
    if i>=hitSlots {return 0;}
    store64(litActors+i*8,id);shieldsDrawn=i+1;
    let wearer=guardAt(id);
    airVector(lineSlot(345+i),wearer,load64(wearer+40),1000);
    line4(877+i,id*1000,mode*1000,amount,0,1000);
    fitField(id);
    let b=517+i*volumeCount*2;
    let j=0;
    while j<volumeCount {
        let v=fieldPart(j);
        airVector(lineSlot(b),v,load64(v+24),1000);
        airVector(lineSlot(b+1),v+32,load64(v+56),1000);
        b=b+2;j=j+1;
    }
    j=0;
    while j<hitSlots {
        let m=guardHit(j);
        if load64(m+56)==id && tick-load64(m+24)<=36 {
            airVector(lineSlot(456+j),ripplePoint(m,id),load64(m+96)*1000,1000);
        }
        j=j+1;
    }
}
fn drawBoots(j,g,fallen){
    let k=953+j*2;
    airVector(lineSlot(975+j*2),g+128,battleMillis(load64(g+152)),1000);
    airVector(lineSlot(976+j*2),g+376,battleMillis(load64(g+400)),1000);
    let side= -1;
    while side<=1 {
        let p=boot(g,side);
        airVector(lineSlot(k),p,1000*fallen,1000);
        k=k+1;side=side+2;
    }
}
// The standard bearers and their banners share the same roots.
fn packCompanies(){
    let i=0;
    while i<companies {
        line4(328+i,companyX(i),companyZ(i),0,0,1000);
        let bearer=guardAt(companyStart(i)+frontStandard());
        airVector(lineSlot(357+i),bearer,load64(bearer+40),1000);
        i=i+1;
    }
    line4(343,companyPitch,filePitch,rowPitch,rankAisle,1000);
    line4(344,companies,companyFiles,companyRows,vanguard,1);
    i=vanguard;
    while i<guardCount {
        let a=guardAt(i);
        placeRank(load64(guardNodes+16*i),a,i);
        let flag=load64(guardNodes+16*i+8);
        if flag {placeRank(flag,a,i);}
        i=i+1;
    }
    packedArmy=hillVersion();
}
fn drawFighter(j,slot,show){
    let a=guardAt(j);let pose=poseGuard(j);let k=0;
    while k<5 {
        let at=pose+32*k;
        airVector(skeletons+slot*80+k*16,at,load64(at+24),1000000);
        if j<vanguard {
            let rig=fighterPose(j)+32*k;
            airVector(lineSlot(890+5*j+k),rig,load64(rig+24),1000000);
        }
        k=k+1;
    }
    if j<vanguard {
        drawBoots(j,guardWalk(j),load64(a+56)!=0);
        k=0;
        while k<6 {
            let q=fighterPose(j)+160+32*k;
            airVector(lineSlot(923+6*j+k),q,load64(q+24),1000000);
            k=k+1;
        }
    }
    let yaw=load64(pose+168);let drop=0;
    if load64(a+56) {drop=easeFlight(tick-load64(a+56),66);}
    line4(9+2*slot,fixed3_sin(yaw),fixed3_cos(yaw),drop*1000,j*1000000,1000000);
    if show {
        let d=distance(viewOrigin,a);
        let index=nearGuards;
        if d<6650 || (j<vanguard && d<13500) {nearGuards=nearGuards+1;}
        else {index=poseSlots-1-farGuards;farGuards=farGuards+1;}
        render_float(lineSlot(468)+index*4,slot,1);
    }
}
fn stormBreak(){
    if blastTicks && trackCollapse==1 && !caught && !craterView && (state==LIVE || marchAge || state==PAUSE) {
        return easeFlight(age-turnBegin,marchStart-turnBegin);
    }
    return 0;
}
fn drawLine(){
    if !lineUniforms {
        lineUniforms=gr_zero(alloc(lineBytes()),lineBytes());
        skeletons=alloc(boneBytes());litActors=alloc(hitSlots*8);
    }
    shieldsDrawn=0;
    nearGuards=0;farGuards=0;visibleFiles=0;
    let calm=stormBreak();
    line4(0,calm,fogLift,engagement*1000/60,approachTicks*1000/60,1000);
    line4(2,(lineFront && !craterView)*1000,0,0,bladeBounce*1000/54,1000);
    if !calm {line4(5,0,0,0,0,1);return 0;}
    line4(1,roadCos,roadSin,roadSin,-roadCos,1000000);
    line4(3,knifeDraw(),bladeTravel*1000/thrustTicks,extension*1000/reachTicks,raised,1000);
    line4(4,counter,breachIndex,breached,bladeTarget,1);
    line4(5,guardCount*(lineFront>0),escortCount,guardHitsCount(),marchAge,1);
    line4(6,easeFlight(drawTime(),unsheatheAt),easeFlight(age-turnBegin,134),blockHeight(),0,1000);
    airVector(lineSlot(7),clash,battleMillis(clashTime),1000);
    airVector(lineSlot(889),knifePoint,load64(knifeMark+96)*1000,1000);
    let j=0;
    while j<escortCount {
        let f=escort(j);let a=escortSuit(j);
        let b=396+4*j;
        airVector(lineSlot(b),a,load64(a+24)*3142/180000,1000);
        drawBoots(j+vanguard,suitWalk(a),down(a));
        airVector(lineSlot(b+1),f+32,load64(f+88)*(!down(a)),1000);
        airVector(lineSlot(b+2),f+56,load64(f+80),1000000);
        j=j+1;
    }
    if !lineFront {engine_flags(battleScene,armyGroup,ENGINE_HIDDEN);return 0;}
    if handBlade() {visibleFiles=escortCount;}
    if packedArmy!=hillVersion() {packCompanies();}
    // Always publish the front roots, even when the terrain hides
    // them. Slots 0..4 are also used by the close-range effects.
    j=0;
    while j<vanguard {
        let a=guardAt(j);
        airVector(lineSlot(8+j*2),a,load64(a+40),1000);
        j=j+1;
    }
    let along=alongRoad(viewOrigin)-lineFront;
    if along< -248000 {engine_flags(battleScene,armyGroup,ENGINE_HIDDEN);return 0;}
    engine_flags(battleScene,armyGroup,0);
    let used=vanguard;
    j=0;
    while j<guardCount {
        let a=guardAt(j);
        let r2=dist2(game_x(a)-game_x(viewOrigin),0,game_z(a)-game_z(viewOrigin));
        // Hand off only the closest fighters to the articulated rig.
        // The scene handles frustum tests, range and LOD for the reserves.
        let close=j<vanguard || ((r2<8900*8900 || j==breachIndex) && used<poseSlots && visibleSphere(a,2350));
        if j>=vanguard {
            let at=guardNodes+j*16;
            engine_flags(battleScene,load64(at),close*ENGINE_HIDDEN);
            if load64(at+8) {engine_flags(battleScene,load64(at+8),(load64(a+56)!=0)*ENGINE_HIDDEN);}
        }
        if close {
            let slot=j;
            if j>=vanguard {
                slot=used;used=used+1;
                airVector(lineSlot(8+2*slot),a,load64(a+40),1000);
            }
            drawFighter(j,slot,r2<246000*246000 && visibleSphere(a,2350));
        }
        j=j+1;
    }
    if breached {
        j=0;
        while j<3 {
            let joint=fallRig+32*j;
            airVector(lineSlot(915+j),joint,load64(joint+24),1000000);
            j=j+1;
        }
        airVector(lineSlot(918),steelEnd(0),steelLength,1000);
        airVector(lineSlot(919),steelEnd(1),0,1000);
        airVector(lineSlot(920),fallenSteel+144,load64(fallenSteel+168),1000000);
        airVector(lineSlot(921),fallenSteel+184,battleMillis(steelImpact),1000);
        airVector(lineSlot(922),fallenSteel+224,battleMillis(shoulderImpact),1000);
    }
    if breached && breached<50 {illuminate(breachIndex,2,breached*1000/60);}
    else if bladeTravel {illuminate(bladeTarget,1,bladeTravel*1000/thrustTicks);}
    j=0;
    while j<hitSlots {
        let m=guardHit(j);let b=420+j*3;
        let t=battleMillis(load64(m+24));
        if t<590 {illuminate(load64(m+56),0,0);}
        airVector(lineSlot(b),m,t,1000);
        airVector(lineSlot(b+1),m+32,load64(m+56)*1000,1000);
        airVector(lineSlot(b+2),m+64,load64(m+88)*1000000,1000000);
        j=j+1;
    }
}

fn placeRank(node,a,id){
    engine_position(battleScene,node,game_x(a),game_y(a),game_z(a));
    engine_rotation(battleScene,node,0,rankHeading(id),0);
    engine_scale(battleScene,node,load64(a+40));
}
fn makeArmy(shader,rank,distant,banner){
    let e=battleScene;
    armyGroup=engine_group(e,exteriorGroup);if !armyGroup || guardCount<=vanguard {return 0;}
    guardNodes=gr_zero(alloc(guardCount*16),guardCount*16);
    let i=vanguard;let company=0;
    while i<guardCount {
        let offset=(i-vanguard)%companySize();
        if !offset {company=engine_group(e,armyGroup);if !company {return 0;}}
        let id=engine_drawable(e,company,shader,rank,20,ENGINE_TEST|ENGINE_WRITE,0);
        if !id || !engine_instance(e,id,ENGINE_UPRIGHT,i,offset) ||
           !engine_draw_distance(e,id,246000,47500,distant,1) {return 0;}
        store64(guardNodes+i*16,id);
        if standardBearer(i) {
            let flag=engine_drawable(e,company,shader,banner,21,ENGINE_TEST|ENGINE_WRITE,2);
            if !flag || !engine_instance(e,flag,ENGINE_UPRIGHT,i,offset) ||
               !engine_draw_distance(e,flag,246000,0,0,0) {return 0;}
            store64(guardNodes+i*16+8,flag);
        }
        i=i+1;
    }
    return engine_flags(e,armyGroup,ENGINE_HIDDEN);
}
