// The same retained scene runs in the native window, in captures and in
// Wasm. Only file access, audio output, input and presentation vary by host.
import "frame.flex";
import "shaders/shaders.flex";
import "fibres.flex";

global battleScene=0;
global battleLens=0;
global battleEyes=0;
global battleHead=0;
global sceneCapacity=6000;
global exteriorGroup=0;
global deckGroup=0;
global weaponGroup=0;
global sceneLayers=0;
global sceneValid=0;
global wreckGeometry=0;
global wreckUpload= -1;
global hudGeometry=0;
global lastHud=0;
global lastHudCount=0;
global hudRevision=0;

// The mesh header is also the source of the simulation's collision anchors.
fn modelAsset(path,header,radius){
    let data=asset(path);
    if !data || fileSize<256 || sa_u32(data)!=0x4853454d || sa_u32(data+12)!=32 {return 0;}
    let vertices=sa_u32(data+4);let count=sa_u32(data+8);
    if !vertices || !count || fileSize!=256+32*vertices+4*count {return 0;}
    if header && header==squadProfile {
        if !loadHair(data+256,vertices) {return 0;}
        fibreModel=fibreGeometry(battleScene,data+256,vertices);
        if !fibreModel {return 0;}
    }
    if header {gr_copy(header,data,256);}
    return engine_geometry(battleScene,ENGINE_XYZ_NORMAL_RGBA_TAG,data+256,vertices,
                           data+256+32*vertices,count,4,radius);
}
fn sceneImage(slot,path,w,h,channels,wrap){
    let data=asset(path);if !data || fileSize!=w*h*channels {return 0;}
    return engine_image(battleScene,slot,data,w,h,channels,ENGINE_LINEAR|ENGINE_MIPMAPS|wrap);
}
fn layer(id){return load64(sceneLayers+id*8);}
fn addLayerAt(parent,id,order,shader,mesh,flags,variant){
    let node=engine_drawable(battleScene,parent,shader,mesh,order,flags,variant);
    if !node {sceneValid=0;return 0;}
    // These are screen passes or batched simulation draws. Individually
    // positioned geometry (terrain and companies) uses the engine frustum.
    engine_flags(battleScene,node,ENGINE_NO_CULL);
    store64(sceneLayers+id*8,node);return node;
}
fn addLayer(parent,id,shader,mesh,flags,variant){
    return addLayerAt(parent,id,id,shader,mesh,flags,variant);
}
fn procedural(parent,id,shader,count,flags){
    let mesh=engine_geometry(battleScene,ENGINE_GENERATED,0,count,0,0,0,0);
    return addLayer(parent,id,shader,mesh,flags,0);
}
fn setRange(id,count,instances){
    if !engine_draw_range(battleScene,layer(id),count,instances) {sceneValid=0;}
}
fn setInstances(id,n){setRange(id,0,n);}
fn setVertices(id,n){setRange(id,n,n>0);}
fn makeDeck(parent,shader,first,far,bay,wall,suits,rifle){
    let kind=3+3*far;
    let flags=ENGINE_TEST|ENGINE_WRITE|ENGINE_CULL_BACK;
    addLayer(parent,first,shader,suits,flags,kind+1);
    addLayerAt(parent,61+far,first,shader,rifle,flags,kind+1);
    addLayer(parent,first+1,shader,wall,flags,kind+2);
    addLayer(parent,first+2,shader,bay,flags,kind);
}
fn setDeck(first,far){
    let ships=drawnCabins(far);
    let seats=drawnTroops(far);
    setInstances(first,seats);setInstances(61+far,seats);
    setInstances(first+1,ships*2);setInstances(first+2,ships*6);
}
fn initScene(e){
    if !e || !engine_passes(e) {return 0;}
    battleScene=e;sceneValid=1;
    battleLens=engine_fps_create(e);battleHead=engine_group(e,0);battleEyes=engine_group(e,battleHead);
    if !battleHead || !battleEyes || !battleLens || !engine_fps_attach(battleLens,battleEyes,0) {return 0;}
    sceneLayers=gr_zero(alloc(66*8),66*8);
    exteriorGroup=engine_group(e,0);deckGroup=engine_group(e,0);weaponGroup=engine_group(e,0);
    if !exteriorGroup || !deckGroup || !weaponGroup {return 0;}
    let clouds=asset("assets/storm.rgba");
    if !clouds || fileSize!=512*512*4 || !stormLighting(e,clouds) ||
       !engine_image(e,0,clouds,512,512,4,ENGINE_LINEAR|ENGINE_MIPMAPS|ENGINE_TILED) ||
       !sceneImage(1,"assets/mud.rgba",1024,1024,4,ENGINE_TILED) ||
       !sceneImage(3,"assets/type.r8",1024,512,1,0) ||
       !sceneImage(6,"assets/fremen.rgba",1536,1024,4,0) || !engine_scene_image(e,2) {return 0;}

    let roster=asset("assets/roster.json");
    if !loadPortraits(roster,fileSize) {return 0;}
    let tower=modelAsset("assets/spire.mesh",spireHeader(),120000);
    let squad=modelAsset("assets/squad.mesh",squadHeader(),2300);
    let projector=modelAsset("assets/breaker.mesh",breakerHeader(),1000);
    let carrier=modelAsset("assets/lander.mesh",landerHeader(),15000);
    if !tower || !squad || !projector || !carrier || !startEngine() {return 0;}
    let bay=modelAsset("assets/bay.mesh",0,12000);
    let wall=modelAsset("assets/bulkhead.mesh",0,12000);
    let crew=modelAsset("assets/crew.mesh",0,2300);
    let guard=modelAsset("assets/warden.mesh",0,2350);
    let rank=modelAsset("assets/rank.mesh",0,2350);
    let knife=modelAsset("assets/knife.mesh",0,1000);
    // One vertex/index buffer. Every exterior draw uses the suit's instance
    // order and joint 12, including after it separates from the soldier.
    let rifle=modelAsset("assets/rifle.mesh",0,1000);

    let solid=ENGINE_TEST|ENGINE_WRITE;let culled=solid|ENGINE_CULL_BACK;
    let glass=ENGINE_TEST|ENGINE_BLEND;let light=ENGINE_TEST|ENGINE_ADDITIVE;
    let smoke=ENGINE_TEST|ENGINE_PREMULTIPLIED;
    let world=exteriorGroup;
    let mesh=engine_pipeline(e,meshVertex,meshFragment);
    let transport=engine_pipeline(e,transportVertex,transportFragment);
    let air=engine_pipeline(e,airframeVertex,airframeFragment);
    let fighters=engine_pipeline(e,guardVertex,guardFragment);

    // From the cloud ceiling to the foreground. Depth is shared across
    // exterior and cabin, so incoming rounds remain visible through holes.
    procedural(world,1,engine_pipeline(e,screenVertex,stormFragment),3,solid);
    if !makeTerrain(engine_pipeline(e,terrainVertex,terrainFragment)) {return 0;}
    procedural(world,3,engine_pipeline(e,earthVertex,earthFragment),18*152*152,solid);
    procedural(world,4,engine_pipeline(e,debrisVertex,earthFragment),24*65536,solid);
    addLayer(world,5,mesh,tower,solid,0);
    let empty=gr_zero(alloc(96),96);
    wreckGeometry=engine_geometry(e,ENGINE_XYZ_NORMAL_RGBA_TAG,empty,3,0,0,0,120000);
    addLayer(world,6,mesh,wreckGeometry,solid,4);
    addLayer(world,7,mesh,squad,solid,1);setInstances(7,unitCount);
    addLayerAt(world,60,7,mesh,rifle,culled,1);setInstances(60,firstBreaker);
    addLayerAt(world,65,7,mesh,projector,culled,5);setInstances(65,firstGunner-firstBreaker);
    addLayer(world,8,air,carrier,culled,0);
    addLayer(world,9,air,modelAsset("assets/missile.mesh",0,2800),culled,1);
    makeDeck(world,transport,10,0,bay,wall,crew,rifle);
    makeDeck(world,transport,13,1,modelAsset("assets/bay-far.mesh",0,12000),
             modelAsset("assets/bulkhead-far.mesh",0,12000),modelAsset("assets/crew-far.mesh",0,2300),rifle);
    addLayer(world,16,fighters,guard,solid,0);addLayer(world,17,fighters,rank,solid,1);
    if !makeArmy(engine_pipeline(e,ranksVertex,ranksFragment),rank,
                 modelAsset("assets/host.mesh",0,2350),modelAsset("assets/standard.mesh",0,7100)) {return 0;}
    addLayer(world,22,fighters,knife,solid,2);
    addLayer(world,23,mesh,modelAsset("assets/charge.mesh",0,800),solid,3);

    // The local light volume follows the player. Keep distant impostors,
    // particles and first-person arms out of the caster list.
    let kitDepth=engine_pipeline(e,kitShadow,engine_shadow_depth);
    let guardDepth=engine_pipeline(e,guardShadow,engine_shadow_depth);
    let deckDepth=engine_pipeline(e,troopShadow,engine_shadow_depth);
    if !engine_shadow_shader(e,layer(5),kitDepth) || !engine_shadow_shader(e,layer(6),kitDepth) ||
       !engine_shadow_shader(e,layer(7),kitDepth) || !engine_shadow_shader(e,layer(23),kitDepth) ||
       !engine_shadow_shader(e,layer(16),guardDepth) || !engine_shadow_shader(e,layer(17),guardDepth) ||
       !engine_shadow_shader(e,layer(8),engine_pipeline(e,shipShadow,engine_shadow_depth)) ||
       !engine_shadow_shader(e,layer(60),kitDepth) || !engine_shadow_shader(e,layer(10),deckDepth) ||
       !engine_shadow_shader(e,layer(61),deckDepth) || !engine_shadow_shader(e,layer(65),kitDepth) {return 0;}

    procedural(world,24,engine_pipeline(e,screenVertex,blastFragment),3,glass);
    procedural(world,25,engine_pipeline(e,sprayVertex,sprayFragment),6*8192,glass);
    procedural(world,26,engine_pipeline(e,splashVertex,splashFragment),6*131072,glass);
    procedural(world,27,engine_pipeline(e,airFxVertex,airFxFragment),6*288*32,smoke);
    procedural(world,28,engine_pipeline(e,fieldVertex,fieldFragment),144*27*6,ENGINE_TEST|ENGINE_ADD_MASK);
    procedural(world,29,engine_pipeline(e,fireVertex,fireFragment),6*16384,light);
    procedural(world,30,engine_pipeline(e,glanceVertex,glanceFragment),6*128,light);
    procedural(world,31,engine_pipeline(e,rainVertex,rainFragment),6*86500,light);

    addLayer(deckGroup,32,transport,crew,culled,1);setInstances(32,crewCount);
    addLayerAt(deckGroup,63,32,transport,rifle,culled,1);setInstances(63,crewCount);
    let i=0;
    while i<6 {
        if hairRig(i) {addFibres(world,mesh,7,1,i,42+i);}
        if hairRig(6+i) {
            addFibres(deckGroup,transport,32,1,6+i,48+i);
            addFibres(world,transport,10,4,6+i,54+i);
        }
        i=i+1;
    }
    addLayer(deckGroup,33,transport,bay,culled,0);setInstances(33,6);
    addLayer(deckGroup,34,transport,wall,culled,2);setInstances(34,2);
    procedural(deckGroup,35,engine_pipeline(e,cabinFxVertex,fireFragment),6*384,light);
    procedural(0,36,engine_pipeline(e,breachFxVertex,airFxFragment),6*32768,smoke);

    addLayer(weaponGroup,37,mesh,rifle,culled|ENGINE_CLEAR_DEPTH,2);
    addLayerAt(weaponGroup,64,38,mesh,modelAsset("assets/sleeve.mesh",0,1000),solid,2);
    addLayer(weaponGroup,38,fighters,knife,solid|ENGINE_CLEAR_DEPTH,3);
    addLayer(weaponGroup,39,fighters,modelAsset("assets/gauntlet.mesh",0,1000),solid,3);
    procedural(0,40,engine_pipeline(e,postVertex,postFragment),3,ENGINE_OUTPUT);
    hudGeometry=engine_geometry(e,ENGINE_XY_UV_RGBA,empty,3,0,0,0,0);lastHud=alloc(12288*12);
    addLayer(0,41,engine_pipeline(e,hudVertex,hudFragment),hudGeometry,ENGINE_OUTPUT|ENGINE_BLEND,0);
    return sceneValid;
}
fn updateScene(w,h){
    let e=battleScene;
    if !engine_resize(e,w,h) || !drawFrame(w,h) {return 0;}
    if !engine_block(e,0,frame,frameBytes()) || !engine_block(e,1,mudPacket(),mudBytes()) ||
       !engine_block(e,2,airPacket(),airBytes()) || !engine_block(e,3,damagePacket(),damageBytes()) ||
       !engine_block(e,4,riderPacket(0),riderBytes(0)) || !engine_block(e,5,riderPacket(1),riderBytes(1)) ||
       !engine_block(e,6,linePacket(),lineBytes()) || !engine_block(e,7,bonePacket(),boneBytes()) {return 0;}

    let outside=exteriorVisible();
    engine_flags(e,exteriorGroup,(!outside)*ENGINE_HIDDEN);
    engine_flags(e,deckGroup,(!aboard)*ENGINE_HIDDEN);
    engine_flags(e,weaponGroup,(!showWeapon())*ENGINE_HIDDEN);
    if outside {
        if !updateTerrain() {return 0;}
        engine_position(e,layer(5),spireX,altitude,spireZ);
        engine_position(e,layer(23),game_x(charge),game_y(charge),game_z(charge));
        setVertices(4,clodVertices());setInstances(5,!inDrill());
        if collapsed && wreckCount && wreckUpload!=wreckVersion {
            let vertices=wreckMesh();
            if !engine_stream(e,wreckGeometry,vertices,wreckMeshCount(),wreckVersion) {return 0;}
            wreckUpload=wreckVersion;
        }
        setInstances(6,collapsed && wreckCount);
        setInstances(8,airActive*fleetSize());setInstances(9,airActive*visibleMissiles);
        setDeck(10,0);setDeck(13,1);
        setInstances(16,frontCount());setInstances(17,rearCount());
        setInstances(22,knifeFiles());setInstances(23,showCharge()!=0);
        setInstances(24,showBlast());
        setVertices(25,6*(128+5*80+unitCount*kitParts+4*wreckCount));
        setVertices(26,splashVertices());setVertices(27,6*airActive*airQuads());
        setVertices(28,fieldVertices());setVertices(29,6*lightQuads());setVertices(30,6*glanceQuads());
    }
    drawFibres();
    setVertices(36,6*ventQuads());
    let blade=handBlade()!=0;
    setInstances(37,!blade);setInstances(64,!blade);setInstances(38,blade);setInstances(39,blade);
    let ui=drawHud(w,h);
    if hudCount && (hudCount!=lastHudCount || !en_equal(lastHud,ui,hudCount*12)) {
        gr_copy(lastHud,ui,hudCount*12);lastHudCount=hudCount;hudRevision=hudRevision+1;
        if !engine_stream(e,hudGeometry,lastHud,hudCount,hudRevision) {return 0;}
    }
    setInstances(41,hudCount>0);
    return sceneValid;
}
