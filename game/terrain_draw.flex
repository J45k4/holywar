// Shared grid for the retained terrain. Visit 4x4 patches in order so
// the first 6, 96 or 6144 indices draw a 1x1, 4x4 or 32x32 tile. Adjacent
// triangles can reuse their vertex and its height/normal texture reads.
global gridIndices=0;
global soilGroup=0;
global hillGroup=0;
global soilNodes=0;
global fineGrid=0;
global rippleGrid=0;
global flatGrid=0;
global gridRevision= -1;
global gridWave= -1;
global gridOutside= -1;
global drawnHills= -1;
global drawnWave= -1;

fn terrainElements(){
    if gridIndices {return gridIndices;}
    gridIndices=alloc(6144*2);
    let i=0;
    while i<1024 {
        let x=i%4+(i/16)%8*4;let z=(i/4)%4+(i/128)*4;
        let base=x+z*33;let p=gridIndices+i*12;
        game_short(p,base);game_short(p+2,base+1);game_short(p+4,base+33);
        game_short(p+6,base+33);game_short(p+8,base+1);game_short(p+10,base+34);
        i=i+1;
    }
    return gridIndices;
}

fn makeGrid(elements,radius){
    return engine_geometry(battleScene,ENGINE_GENERATED,0,1089,terrainElements(),elements,2,radius);
}
fn terrainNode(parent,shader,mesh,i,step,x,y,z){
    let id=engine_drawable(battleScene,parent,shader,mesh,2,ENGINE_TEST|ENGINE_WRITE,0);
    if !id || !engine_position(battleScene,id,x,y,z) ||
       !engine_instance(battleScene,id,ENGINE_TILE4,(i%32)|((i/32)<<8)|(step<<16),0) {return 0;}
    return id;
}
fn makeTerrain(shader){
    let e=battleScene;
    if !engine_image(e,4,terrain,1025,1025,4,0) || !engine_image(e,5,waveData(),129,129,4,0) ||
       !engine_image(e,7,hillData(),1025,1025,4,0) {return 0;}
    soilGroup=engine_group(e,exteriorGroup);hillGroup=engine_group(e,exteriorGroup);
    if !soilGroup || !hillGroup {return 0;}
    soilNodes=alloc(1024*8);
    fineGrid=makeGrid(6144,6700);let hillsMesh=makeGrid(6144,44500);
    rippleGrid=makeGrid(96,5200);flatGrid=makeGrid(6,5200);
    if !fineGrid || !hillsMesh || !rippleGrid || !flatGrid {return 0;}
    // Group by row so the engine can reject entire strips of distant hills.
    // The central 4 by 4 hole is occupied by the deformable battlefield.
    let j=0;
    while j<32 {
        let row=engine_group(e,hillGroup);if !row {return 0;}
        let i=0;
        while i<32 {
            let at=j*32+i;
            let near=terrainNode(soilGroup,shader,flatGrid,at,32,i*6400-99200,-850,j*6400-89200);
            if !near {return 0;}store64(soilNodes+at*8,near);
            if i<14 || i>=18 || j<14 || j>=18 {
                let far=terrainNode(row,shader,hillsMesh,at,64,i*51200-793600,9500,j*51200-783600);
                if !far || !engine_draw_distance(e,far,282000,0,0,0) {return 0;}
            }
            i=i+1;
        }
        j=j+1;
    }
    return 1;
}
fn updateTerrain(){
    let e=battleScene;
    if drawnWave!=waveVersion() {
        if !engine_image_rows(e,5,0,129) {return 0;}
        drawnWave=waveVersion();
    }
    if drawnHills!=hillVersion() {
        if !engine_image_rows(e,7,0,1025) {return 0;}
        drawnHills=hillVersion();
    }
    if terrainRows() {
        if !engine_image_rows(e,4,terrainStart(),terrainRows()) {return 0;}
        terrainUploaded();
    }
    let outside=lineFront && !craterView;
    engine_flags(e,hillGroup,(!outside)*ENGINE_HIDDEN);
    let far=outside && (game_abs(game_x(viewOrigin))>399000 || game_abs(game_z(viewOrigin)-10000)>399000);
    engine_flags(e,soilGroup,far*ENGINE_HIDDEN);
    let revision=destruction_tile_version(battlefield);
    if gridRevision==revision && gridWave==waveOn() && gridOutside==outside {return 1;}
    let i=0;
    while i<1024 {
        let node=load64(soilNodes+i*8);let mesh=flatGrid;let step=32;
        if load8(touched+i) {mesh=fineGrid;step=1;}
        else if waveOn() {mesh=rippleGrid;}
        if !engine_set_mesh(e,node,mesh) ||
           !engine_instance(e,node,ENGINE_TILE4,(i%32)|((i/32)<<8)|(step<<16),0) {return 0;}
        // The procedural perimeter stretches from the last cell to the fog plane.
        if !(i%32) || i%32==31 || i<32 || i>=992 {
            engine_flags(e,node,(!outside)*ENGINE_NO_CULL);
        }
        i=i+1;
    }
    gridRevision=revision;gridWave=waveOn();gridOutside=outside;return 1;
}
