// GPU resources remain owned by the Flexscript render device. The native
// adapter and the WebGL adapter consume the same files and frame packets.
import "../flexscript/libs/game/native.flex";
import "frame.flex";
global device=0;
global screenVao=0;
global globalsBuffer=0;
global mudUniforms=0;
global airUniforms=0;
global damageUniforms=0;
global riderA=0;
global riderB=0;
global lineBuffer=0;
global boneBuffer=0;
global swords=0;
global swordModel=0;
global wardenMesh=0;
global rankMesh=0;
global knifeMesh=0;
global gloveMesh=0;
global glances=0;
global airframe=0;
global airModel=0;
global airFX=0;
global vents=0;
global carrierMesh=0;
global missileMesh=0;
global waveTex=0;
global drawnWave= -1;
global spireVao=0;
global wreckVao=0;
global wreckBuffer=0;
global wreckUpload=0;
global rifleVao=0;
global chargeVao=0;
global squadVao=0;
global bayVao=0;
global wallVao=0;
global crewVao=0;
global smallBay=0;
global smallWall=0;
global smallCrew=0;
global interior=0;
global cabinModel=0;
global dust=0;
global clouds=0;
global flame=0;
global meshes=0;
global curtain=0;
global effects=0;
global rainSheets=0;
global clods=0;
global chunks=0;
global spray=0;
global splashes=0;
global terrainPipe=0;
global landVA=0;
global landBuffer=0;
global heightTex=0;
global heightUpload=0;
global updateArgs=0;
global grading=0;
global targetBuffer=0;
global modelUniform=0;
global uiPipe=0;
global uiVA=0;
global uiBuffer=0;
global commonSource=0;
global fileSize=0;

fn chars(p) {let i=0;while p && load8(p+i) {i=i+1;}return i;}
fn note(p) {syscall(1,2,p,chars(p),0,0,0);return 0;}
fn failWith(reason) {
    note(reason);
    if gui_error {note("  ");note(gui_error);}
    note("\n");return 0;
}
fn asset(path) {
    let fd=syscall(2,path,0,0,0,0,0);
    if fd<0 {return failWith(path);}
    let n=syscall(8,fd,0,2,0,0,0);
    syscall(8,fd,0,0,0,0,0);
    if n<=0 || n>33554432 {syscall(3,fd,0,0,0,0,0);return failWith(path);}
    let p=alloc(n+1);let k=0;
    while k<n {
        let read=syscall(0,fd,p+k,n-k,0,0,0);
        if read<=0 {syscall(3,fd,0,0,0,0,0);return failWith(path);}
        k=k+read;
    }
    syscall(3,fd,0,0,0,0,0);
    store8(p+n,0);fileSize=n;return p;
}
fn nativeSound() {
    let samples=asset("assets/ballistics.wav");
    if !samples || !initSound(samples,fileSize) {return failWith("Invalid ballistics.wav");}
    let machine=asset("assets/spire.wav");
    if !machine || !initMachine(machine,fileSize) {return failWith("Invalid spire.wav");}
    let comms=asset("assets/helmet.wav");
    if !comms || !initHelmet(comms,fileSize) {return failWith("Invalid helmet.wav");}
    let blades=asset("assets/blades.wav");
    if !blades || !initBlades(blades,fileSize) {return failWith("Invalid blades.wav");}
    let ship=asset("assets/transport.wav");
    if !ship || !initTransport(ship,fileSize) {return failWith("Invalid transport.wav");}
    return 1;
}
fn joinText(a,b) {
    let n=chars(a);let m=chars(b);let p=alloc(n+m+2);
    gr_copy(p,a,n);store8(p+n,10);gr_copy(p+n+1,b,m+1);return p;
}
fn uniformUnit(program,key,unit) {
    let loc=render_gl(device,"glGetUniformLocation",program,key,0,0,0,0);
    render_gl(device,"glUniform1i",loc,unit,0,0,0,0);
}
fn use(program) {render_gl(device,"glUseProgram",program,0,0,0,0,0);}
fn pipe(vs,fs) {
    let v=asset(joinPath(vs));let f=asset(joinPath(fs));
    if !v || !f {return 0;}
    let p=render_program(device,joinText(commonSource,v),joinText(commonSource,f));
    if !p {return failWith(fs);}
    use(p);
    let slot=render_gl(device,"glGetUniformBlockIndex",p,"Frame",0,0,0,0);
    if (slot&4294967295)!=4294967295 {render_gl(device,"glUniformBlockBinding",p,slot,0,0,0,0);}
    slot=render_gl(device,"glGetUniformBlockIndex",p,"Mud",0,0,0,0);
    if (slot&4294967295)!=4294967295 {render_gl(device,"glUniformBlockBinding",p,slot,1,0,0,0);}
    slot=render_gl(device,"glGetUniformBlockIndex",p,"Air",0,0,0,0);
    if (slot&4294967295)!=4294967295 {render_gl(device,"glUniformBlockBinding",p,slot,2,0,0,0);}
    slot=render_gl(device,"glGetUniformBlockIndex",p,"Damage",0,0,0,0);
    if (slot&4294967295)!=4294967295 {render_gl(device,"glUniformBlockBinding",p,slot,3,0,0,0);}
    slot=render_gl(device,"glGetUniformBlockIndex",p,"RidersA",0,0,0,0);
    if (slot&4294967295)!=4294967295 {render_gl(device,"glUniformBlockBinding",p,slot,4,0,0,0);}
    slot=render_gl(device,"glGetUniformBlockIndex",p,"RidersB",0,0,0,0);
    if (slot&4294967295)!=4294967295 {render_gl(device,"glUniformBlockBinding",p,slot,5,0,0,0);}
    slot=render_gl(device,"glGetUniformBlockIndex",p,"Line",0,0,0,0);
    if (slot&4294967295)!=4294967295 {render_gl(device,"glUniformBlockBinding",p,slot,6,0,0,0);}
    slot=render_gl(device,"glGetUniformBlockIndex",p,"Bones",0,0,0,0);
    if (slot&4294967295)!=4294967295 {render_gl(device,"glUniformBlockBinding",p,slot,7,0,0,0);}
    uniformUnit(p,"storm",0);uniformUnit(p,"mud",1);uniformUnit(p,"passColor",2);uniformUnit(p,"font",3);
    uniformUnit(p,"heights",4);uniformUnit(p,"tremors",5);uniformUnit(p,"portraits",6);
    return p;
}
fn joinPath(name) {
    let prefix="game/shaders/";let n=chars(prefix);let p=alloc(n+chars(name)+1);
    gr_copy(p,prefix,n);gr_copy(p+n,name,chars(name)+1);return p;
}
fn bindImage(unit,tex) {
    render_gl(device,"glActiveTexture",0x84c0+unit,0,0,0,0,0);
    render_gl(device,"glBindTexture",0x0de1,tex,0,0,0,0);
}
fn loadTexture(path,w,h,channels,unit,tiling) {
    let pixels=asset(path);
    if !pixels || fileSize!=w*h*channels {return failWith(path);}
    let tex=render_texture_2d(device,w,h,channels,pixels,fileSize,1,1,tiling);
    syscall(11,pixels,fileSize+1,0,0,0,0);
    if !tex {return failWith(path);}
    bindImage(unit,tex);return tex;
}
fn attrib(index,width,ty,normalized,strideBytes,offset) {
    render_gl(device,"glEnableVertexAttribArray",index,0,0,0,0,0);
    render_gl(device,"glVertexAttribPointer",index,width,ty,normalized,strideBytes,offset);
}
fn modelAttributes(){
    attrib(0,3,0x1406,0,32,0);attrib(1,3,0x1406,0,32,12);
    attrib(2,4,0x1401,1,32,24);attrib(3,1,0x1406,0,32,28);
}
fn loadModel(path,spire) {
    let data=asset(path);
    if !data || fileSize<256 || sa_u32(data)!=0x4853454d || sa_u32(data+12)!=32 {return failWith(path);}
    let bytes=sa_u32(data+4)*32;let count=sa_u32(data+8);
    if fileSize!=256+bytes+4*count || count%3 {return failWith(path);}
    if spire {gr_copy(spireHeader(),data,256);}
    if wl_equal(path,"assets/squad.mesh") {gr_copy(squadHeader(),data,256);}
    if wl_equal(path,"assets/lander.mesh") {gr_copy(landerHeader(),data,256);}
    let m=alloc(16);let vao=render_array(device);
    store64(m,vao);store64(m+8,count);
    render_gl(device,"glBindVertexArray",vao,0,0,0,0,0);
    render_upload(device,render_buffer(device),0x8892,bytes,data+256,0x88e4);
    render_upload(device,render_buffer(device),0x8893,count*4,data+256+bytes,0x88e4);
    modelAttributes();
    syscall(11,data,fileSize+1,0,0,0,0);return m;
}
fn drawInstances(m,kind,instances,program,uniform) {
    use(program);
    render_gl(device,"glUniform1i",uniform,kind,0,0,0,0);
    render_gl(device,"glBindVertexArray",load64(m),0,0,0,0,0);
    render_gl(device,"glDrawElementsInstanced",4,load64(m+8),0x1405,0,instances,0);
}
fn drawModel(m,kind,instances) {
    drawInstances(m,kind,instances,meshes,modelUniform);
}
fn drawTeams(far,bay,wall,suits){
    let people=drawnTroops(far);let ships=drawnCabins(far);
    let kind=3+3*far;
    if people {drawInstances(suits,kind+1,people,interior,cabinModel);}
    if ships {
        drawInstances(wall,kind+2,ships*2,interior,cabinModel);
        drawInstances(bay,kind,ships*6,interior,cabinModel);
    }
}
fn drawCabinModels(){
    render_gl(device,"glEnable",0x0b44,0,0,0,0,0);
    drawInstances(crewVao,1,crewCount,interior,cabinModel);
    drawInstances(bayVao,0,6,interior,cabinModel);
    drawInstances(wallVao,2,2,interior,cabinModel);
    render_gl(device,"glDisable",0x0b44,0,0,0,0,0);
    render_gl(device,"glEnable",0x0be2,0,0,0,0,0);
    render_gl(device,"glDepthMask",0,0,0,0,0,0);
    render_gl(device,"glBlendFunc",1,1,0,0,0,0);
    pass(dust,6*384);
    render_gl(device,"glDisable",0x0be2,0,0,0,0,0);
    render_gl(device,"glDepthMask",1,0,0,0,0,0);
}
fn drawWreck(){
    if wreckUpload!=wreckVersion {
        if !wreckVao {wreckVao=render_array(device);wreckBuffer=render_buffer(device);}
        let vertices=wreckMesh();
        render_gl(device,"glBindVertexArray",wreckVao,0,0,0,0,0);
        render_upload(device,wreckBuffer,0x8892,wreckMeshCount()*32,vertices,0x88e4);
        modelAttributes();wreckUpload=wreckVersion;
    }
    use(meshes);
    render_gl(device,"glUniform1i",modelUniform,4,0,0,0,0);
    render_draw(device,wreckVao,4,0,wreckMeshCount());
}
fn pass(program,n) {
    use(program);render_draw(device,screenVao,4,0,n);
}
fn initLandscape(d) {
    terrainPipe=pipe("terrain.vert","terrain.frag");
    if !terrainPipe {return 0;}
    landVA=render_array(d);landBuffer=render_buffer(d);
    render_gl(d,"glBindVertexArray",landVA,0,0,0,0,0);
    render_upload(d,render_buffer(d),0x8893,12288,terrainElements(),0x88e4);
    render_gl(d,"glBindBuffer",0x8892,landBuffer,0,0,0,0);
    attrib(0,3,0x1401,0,3,0);
    render_gl(d,"glVertexAttribDivisor",0,1,0,0,0,0);
    heightTex=render_texture_2d(d,1025,1025,4,terrain,1025*4100,0,0,0);
    if !heightTex {return failWith("Terrain texture creation failed");}
    waveTex=render_texture_2d(d,129,129,4,waveData(),129*129*4,0,0,0);
    if !waveTex {return failWith("Ground motion texture creation failed");}
    bindImage(4,heightTex);bindImage(5,waveTex);
    heightUpload=gui_gl_cached_proc(render_window(d),"glTexSubImage2D");
    updateArgs=gr_zero(alloc(88),88);
    store64(updateArgs,0x0de1);store64(updateArgs+32,1025);
    store64(updateArgs+48,0x1908);store64(updateArgs+56,0x1401);
    return heightUpload!=0;
}
fn drawLandscape(d) {
    use(terrainPipe);
    render_gl(d,"glBindVertexArray",landVA,0,0,0,0,0);
    if drawnWave!=waveVersion() {
        store64(updateArgs+24,0);store64(updateArgs+32,129);store64(updateArgs+40,129);
        store64(updateArgs+64,waveData());
        bindImage(5,waveTex);ffi_call_words(heightUpload,updateArgs);
        drawnWave=waveVersion();
    }
    if terrainRows() {
        store64(updateArgs+32,1025);
        store64(updateArgs+24,terrainStart());store64(updateArgs+40,terrainRows());
        store64(updateArgs+64,terrainData());
        bindImage(4,heightTex);
        ffi_call_words(heightUpload,updateArgs);
        terrainUploaded();
    }
    render_upload(d,landBuffer,0x8892,(groundFine+groundCoarse)*3,visibleTiles(),0x88e0);
    if groundFine {render_gl(d,"glDrawElementsInstancedBaseInstance",4,6144,0x1403,0,groundFine,0);}
    if groundCoarse {render_gl(d,"glDrawElementsInstancedBaseInstance",4,6+90*waveOn(),0x1403,0,groundCoarse,groundFine);}
}
fn initGL(d) {
    device=d;
    let common=asset("game/shaders/common.glsl");if !common {return 0;}
    commonSource=joinText("#version 450 core",common);
    clouds=pipe("screen.vert","storm.frag");
    flame=pipe("screen.vert","blast.frag");
    if !flame {return 0;}
    meshes=pipe("mesh.vert","mesh.frag");
    swords=pipe("guard.vert","guard.frag");
    glances=pipe("glance.vert","glance.frag");
    if !swords || !glances {return 0;}
    swordModel=render_gl(d,"glGetUniformLocation",swords,"model",0,0,0,0);
    interior=pipe("transport.vert","transport.frag");
    dust=pipe("cabin_fx.vert","fire.frag");
    airframe=pipe("airframe.vert","airframe.frag");
    airFX=pipe("air_fx.vert","air_fx.frag");
    vents=pipe("breach_fx.vert","air_fx.frag");
    if !airframe || !airFX || !vents {return 0;}
    airModel=render_gl(d,"glGetUniformLocation",airframe,"model",0,0,0,0);
    if !interior || !dust {return 0;}
    cabinModel=render_gl(d,"glGetUniformLocation",interior,"model",0,0,0,0);
    curtain=pipe("field.vert","field.frag");
    effects=pipe("fire.vert","fire.frag");
    rainSheets=pipe("rain.vert","rain.frag");
    clods=pipe("earth.vert","earth.frag");
    chunks=pipe("debris.vert","earth.frag");
    spray=pipe("spray.vert","spray.frag");
    splashes=pipe("splash.vert","splash.frag");
    if !splashes {return 0;}
    grading=pipe("screen.vert","post.frag");
    uiPipe=pipe("hud.vert","hud.frag");
    if !uiPipe || !loadTexture("assets/type.r8",1024,512,1,3,0) {return 0;}
    uiVA=render_array(d);uiBuffer=render_buffer(d);
    render_gl(d,"glBindVertexArray",uiVA,0,0,0,0,0);
    render_gl(d,"glBindBuffer",0x8892,uiBuffer,0,0,0,0);
    attrib(0,2,0x1402,0,12,0);attrib(1,2,0x1402,0,12,4);attrib(2,4,0x1401,1,12,8);
    if !clouds || !meshes || !curtain || !effects || !rainSheets || !clods || !chunks || !spray || !grading {return 0;}
    modelUniform=render_gl(d,"glGetUniformLocation",meshes,"model",0,0,0,0);
    if !loadTexture("assets/storm.rgba",512,512,4,0,1) || !loadTexture("assets/mud.rgba",1024,1024,4,1,1) {return 0;}
    if !loadTexture("assets/fremen.rgba",1254,1254,4,6,0) {return 0;}
    spireVao=loadModel("assets/spire.mesh",1);if !spireVao {return 0;}
    rifleVao=loadModel("assets/rifle.mesh",0);if !rifleVao {return 0;}
    squadVao=loadModel("assets/squad.mesh",0);if !squadVao {return 0;}
    bayVao=loadModel("assets/bay.mesh",0);if !bayVao {return 0;}
    wallVao=loadModel("assets/bulkhead.mesh",0);if !wallVao {return 0;}
    crewVao=loadModel("assets/crew.mesh",0);if !crewVao {return 0;}
    smallBay=loadModel("assets/bay-far.mesh",0);if !smallBay {return 0;}
    smallWall=loadModel("assets/bulkhead-far.mesh",0);if !smallWall {return 0;}
    smallCrew=loadModel("assets/crew-far.mesh",0);if !smallCrew {return 0;}
    carrierMesh=loadModel("assets/lander.mesh",0);if !carrierMesh {return 0;}
    missileMesh=loadModel("assets/missile.mesh",0);if !missileMesh {return 0;}
    chargeVao=loadModel("assets/charge.mesh",0);if !chargeVao {return 0;}
    screenVao=render_array(d);globalsBuffer=render_buffer(d);mudUniforms=render_buffer(d);
    airUniforms=render_buffer(d);damageUniforms=render_buffer(d);
    riderA=render_buffer(d);riderB=render_buffer(d);lineBuffer=render_buffer(d);boneBuffer=render_buffer(d);
    wardenMesh=loadModel("assets/warden.mesh",0);rankMesh=loadModel("assets/rank.mesh",0);
    knifeMesh=loadModel("assets/knife.mesh",0);gloveMesh=loadModel("assets/gauntlet.mesh",0);
    if !wardenMesh || !rankMesh || !knifeMesh || !gloveMesh {return 0;}
    render_gl(d,"glDepthFunc",0x0203,0,0,0,0,0);
    return startEngine() && initLandscape(d);
}
fn paint(w,h) {
    let d=device;
    if w<1 || h<1 {return 1;}
    if !targetBuffer || w!=load64(targetBuffer+24) || h!=load64(targetBuffer+32) {
        if targetBuffer {render_color_target_close(targetBuffer);syscall(11,targetBuffer,56,0,0,0,0);}
        targetBuffer=render_color_target(d,w,h);if !targetBuffer {return failWith("Framebuffer allocation failed");}
    }
    render_upload(d,globalsBuffer,0x8a11,frameBytes(),drawFrame(w,h),0x88e0);
    render_gl(d,"glBindBufferBase",0x8a11,0,globalsBuffer,0,0,0);
    render_upload(d,mudUniforms,0x8a11,mudBytes(),mudPacket(),0x88e0);
    render_gl(d,"glBindBufferBase",0x8a11,1,mudUniforms,0,0,0);
    render_upload(d,airUniforms,0x8a11,airBytes(),airPacket(),0x88e0);
    render_gl(d,"glBindBufferBase",0x8a11,2,airUniforms,0,0,0);
    render_upload(d,damageUniforms,0x8a11,damageBytes(),damagePacket(),0x88e0);
    render_gl(d,"glBindBufferBase",0x8a11,3,damageUniforms,0,0,0);
    render_upload(d,riderA,0x8a11,riderBytes(0),riderPacket(0),0x88e0);
    render_gl(d,"glBindBufferBase",0x8a11,4,riderA,0,0,0);
    render_upload(d,riderB,0x8a11,riderBytes(1),riderPacket(1),0x88e0);
    render_gl(d,"glBindBufferBase",0x8a11,5,riderB,0,0,0);
    render_upload(d,lineBuffer,0x8a11,lineBytes(),linePacket(),0x88e0);
    render_gl(d,"glBindBufferBase",0x8a11,6,lineBuffer,0,0,0);
    if frontCount() || rearCount() || handBlade() {
        render_upload(d,boneBuffer,0x8a11,boneBytes(),bonePacket(),0x88e0);
        render_gl(d,"glBindBufferBase",0x8a11,7,boneBuffer,0,0,0);
    }
    render_begin(d,targetBuffer,w,h);
    render_gl(d,"glEnable",0x0b71,0,0,0,0,0);
    if exteriorVisible() {
        pass(clouds,3);
        drawLandscape(d);
        pass(clods,18*(152*152));
        pass(chunks,clodVertices());
        if !inDrill() {drawModel(spireVao,0,1);}
        if collapsed && wreckCount {drawWreck();}
        drawModel(squadVao,1,12);
        if airActive {
            render_gl(d,"glEnable",0x0b44,0,0,0,0,0);
            drawInstances(carrierMesh,0,fleetSize(),airframe,airModel);
            if visibleMissiles {drawInstances(missileMesh,1,visibleMissiles,airframe,airModel);}
            drawTeams(0,bayVao,wallVao,crewVao);
            drawTeams(1,smallBay,smallWall,smallCrew);
            render_gl(d,"glDisable",0x0b44,0,0,0,0,0);
        }
        if frontCount() {drawInstances(wardenMesh,0,frontCount(),swords,swordModel);}
        if rearCount() {drawInstances(rankMesh,1,rearCount(),swords,swordModel);}
        if knifeFiles() {drawInstances(knifeMesh,2,knifeFiles(),swords,swordModel);}
        if showCharge() {drawModel(chargeVao,3,1);}
        render_gl(d,"glEnable",0x0be2,0,0,0,0,0);
        render_gl(d,"glDepthMask",0,0,0,0,0,0);
        render_gl(d,"glBlendFunc",0x0302,0x0303,0,0,0,0);
        if showBlast() {pass(flame,3);}
        pass(spray,6*(128+5*80+unitCount*kitParts+4*wreckCount));
        pass(splashes,splashVertices());
        if airActive {
            render_gl(d,"glBlendFunc",1,0x0303,0,0,0,0);
            pass(airFX,6*airQuads());
        }
        // Preserve the visible-through-field mask in the colour target.
        render_gl(d,"glBlendFuncSeparate",1,1,0,0x0303,0,0);
        pass(curtain,fieldVertices());
        render_gl(d,"glBlendFunc",1,1,0,0,0,0);
        pass(effects,6*lightQuads());
        if glanceQuads() {pass(glances,6*glanceQuads());}
        pass(rainSheets,6*(86500));
        render_gl(d,"glDisable",0x0be2,0,0,0,0,0);
        render_gl(d,"glDepthMask",1,0,0,0,0,0);
    }
    if aboard {drawCabinModels();}
    if ventQuads() {
        render_gl(d,"glEnable",0x0be2,0,0,0,0,0);
        render_gl(d,"glDepthMask",0,0,0,0,0,0);
        render_gl(d,"glBlendFunc",1,0x0303,0,0,0,0);
        pass(vents,6*ventQuads());
        render_gl(d,"glDisable",0x0be2,0,0,0,0,0);
        render_gl(d,"glDepthMask",1,0,0,0,0,0);
    }
    if showWeapon() {
        render_gl(d,"glClear",0x0100,0,0,0,0,0);
        if handBlade() {
            drawInstances(knifeMesh,3,1,swords,swordModel);
            drawInstances(gloveMesh,3,1,swords,swordModel);
        }else {drawModel(rifleVao,2,1);}
    }
    render_gl(d,"glDisable",0x0b71,0,0,0,0,0);
    render_begin(d,0,w,h);
    bindImage(2,render_target_texture(targetBuffer));
    pass(grading,3);
    let ui=drawHud(w,h);
    if hudCount {
        use(uiPipe);render_upload(d,uiBuffer,0x8892,hudCount*12,ui,0x88e0);
        render_gl(d,"glEnable",0x0be2,0,0,0,0,0);
        render_gl(d,"glBlendFunc",0x0302,0x0303,0,0,0,0);
        render_draw(d,uiVA,4,0,hudCount);
        render_gl(d,"glDisable",0x0be2,0,0,0,0,0);
    }
    if render_gl(d,"glGetError",0,0,0,0,0,0) {return failWith("OpenGL draw failed");}
    return 1;
}
