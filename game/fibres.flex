// The two suits share one small instanced mesh for the finest hairs.
// Extract it once from the indexed soldier. Each tuft is a sequence of
// sixteen left/right edge pairs, with the original joint-local positions.
global fibreModel=0;
fn isTuftPoint(p) {
    let r=load8(p+24);
    return load8(p+27)==81 && r>=64 && r<192;
}
fn fibreGeometry(e,src,count) {
    let p=src;let end=p+32*count;let n=0;
    while p<end {
        if isTuftPoint(p) {n=n+1;}
        p=p+32;
    }
    if !n || n%32 || n>65535 {return 0;}
    let data=alloc(32*n);let indices=alloc(180*(n/32));
    let i=0;let face=indices;p=src;
    while p<end {
        if isTuftPoint(p) {
            if p+64>end || !isTuftPoint(p+32) || load8(p+56)!=64+load8(p+24) ||
               (load8(p+25)&15)!=((i/2)%16) || load8(p+25)!=load8(p+57) {return 0;}
            let dst=data+32*i;gr_copy(dst,p,64);
            let d2=0;let k=0;
            while k<12 {
                let width=render_load_f32(p+k,1000000)-render_load_f32(p+32+k,1000000);
                if game_abs(width)>32000 {return 0;}
                d2=d2+width*width;k=k+4;
            }
            // Same eighth-millimetre half-width and stable lock seed as
            // the editor. The head joint is implicit on this extra draw.
            let code=(i/32%127)*128+game_min(127,(fixed3_root(d2)+125)/250);
            render_float(dst+28,code,1);render_float(dst+60,code,1);
            if i%32<30 {
                store64(face,i|((i+1)<<16)|((i+2)<<32)|((i+1)<<48));
                gui__put32(face+8,(i+3)|((i+2)<<16));
                face=face+12;
            }
            i=i+2;p=p+64;
        }else {p=p+32;}
    }
    return engine_geometry(e,ENGINE_XYZ_NORMAL_RGBA_TAG,data,n,indices,(face-indices)/2,2,250);
}

// Keep the low bits of the existing suit variant. The quotient selects
// the head so the instance index is free to select a fibre inside a tuft.
fn addFibres(parent,shader,order,variant,slot,handle) {
    // Outside, widen subpixel flyaways and blend their fractional coverage.
    // Inside the player's cabin, alpha carries depth for contact shadows.
    let flags=ENGINE_TEST|ENGINE_BLEND;
    if order==32 {flags=ENGINE_TEST|ENGINE_WRITE;}
    let node=engine_drawable(battleScene,parent,shader,fibreModel,order,flags,
                             variant+12*(slot+1));
    if !node || !engine_draw_distance(battleScene,node,3000,0,0,0) {sceneValid=0;return 0;}
    store64(sceneLayers+handle*8,node);return 1;
}
fn fibreCount(d) {
    // At 2.8 m the fine filaments are subpixel even on a 4K monitor.
    // The full animated lock and all its lighting remain present.
    return game_clamp((3120-d)/320,0,7);
}
fn placeFibres(handle,slot,visible) {
    let copies=0;
    if visible {
        let p=pieceAt(hairActor(slot),1);
        engine_position(battleScene,layer(handle),game_x(p),game_y(p),game_z(p));
        copies=fibreCount(distance(viewOrigin,p));
    }
    setInstances(handle,copies);
}
fn drawFibres() {
    let i=0;
    while i<6 {
        if hairRig(i) {placeFibres(42+i,i,!aboard);}
        if hairRig(6+i) {
            placeFibres(48+i,6+i,aboard);
            placeFibres(54+i,6+i,!aboard && (closeSeats&(1<<i)));
        }
        i=i+1;
    }
}
