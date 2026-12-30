const canvas = document.querySelector("canvas")
const message = document.querySelector('[role="status"]')
function fail(err) {
  console.error(err)
  message.textContent = "Rain Spire could not start.\n" + err.message
}

async function unpack(text) {
  const blob = new Blob([Uint8Array.from(atob(text), x => x.charCodeAt(0))])
  return new Uint8Array(await new Response(blob.stream().pipeThrough(new DecompressionStream("gzip"))).arrayBuffer())
}

// The host only uploads GPU resources, forwards input and queues audio.
// Gameplay, camera transforms, HUD composition and PCM synthesis run in WASM.
function renderer(g, assets) {
  const gl = canvas.getContext("webgl2", {alpha:false, antialias:false, depth:false, powerPreference:"high-performance"})
  if (!gl) throw Error("Enable WebGL 2 or run the native build with ./run.sh")
  const preamble = "#version 300 es\nprecision highp float;\nprecision highp int;\nprecision highp sampler2D;\n"
  function program(vertex, fragment) {
    const p = gl.createProgram()
    for (const [type,name] of [[gl.VERTEX_SHADER,vertex],[gl.FRAGMENT_SHADER,fragment]]) {
      const shader = gl.createShader(type)
      gl.shaderSource(shader,preamble+shaders["common.glsl"]+"\n"+shaders[name])
      gl.compileShader(shader)
      if (!gl.getShaderParameter(shader,gl.COMPILE_STATUS)) throw Error(name+" "+gl.getShaderInfoLog(shader))
      gl.attachShader(p,shader)
      gl.deleteShader(shader)
    }
    gl.linkProgram(p)
    if (!gl.getProgramParameter(p,gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(p))
    gl.useProgram(p)
    const block=gl.getUniformBlockIndex(p,"Frame")
    if (block!==gl.INVALID_INDEX) gl.uniformBlockBinding(p,block,0)
    const bones=gl.getUniformBlockIndex(p,"Bones")
    if (bones!==gl.INVALID_INDEX) gl.uniformBlockBinding(p,bones,7)
    const line=gl.getUniformBlockIndex(p,"Line")
    if (line!==gl.INVALID_INDEX) gl.uniformBlockBinding(p,line,6)
    const soil=gl.getUniformBlockIndex(p,"Mud")
    if (soil!==gl.INVALID_INDEX) gl.uniformBlockBinding(p,soil,1)
    const air=gl.getUniformBlockIndex(p,"Air")
    if (air!==gl.INVALID_INDEX) gl.uniformBlockBinding(p,air,2)
    const damage=gl.getUniformBlockIndex(p,"Damage")
    if (damage!==gl.INVALID_INDEX) gl.uniformBlockBinding(p,damage,3)
    for (const [i,name] of ["RidersA","RidersB"].entries()) {
      const block=gl.getUniformBlockIndex(p,name)
      if(block!==gl.INVALID_INDEX) gl.uniformBlockBinding(p,block,4+i)
    }
    for (const [i,key] of ["storm","mud","passColor","font","heights","tremors","portraits"].entries()) {
      gl.uniform1i(gl.getUniformLocation(p,key),i)
    }
    return p
  }
  function texture(slot,key,w,h,format,wrap=true) {
    gl.activeTexture(gl.TEXTURE0+slot)
    gl.bindTexture(gl.TEXTURE_2D,gl.createTexture())
    gl.texImage2D(gl.TEXTURE_2D,0,format==gl.RED?gl.R8:gl.RGBA8,w,h,0,format,gl.UNSIGNED_BYTE,assets[key])
    for(const axis of [gl.TEXTURE_WRAP_S,gl.TEXTURE_WRAP_T]) {
      gl.texParameteri(gl.TEXTURE_2D,axis,wrap?gl.REPEAT:gl.CLAMP_TO_EDGE)
    }
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR_MIPMAP_LINEAR)
    gl.generateMipmap(gl.TEXTURE_2D)
  }
  function attribute(loc,n,type,norm,stride,offset) {
    gl.enableVertexAttribArray(loc)
    gl.vertexAttribPointer(loc,n,type,norm,stride,offset)
  }
  function modelAttributes() {
    attribute(0,3,gl.FLOAT,false,32,0)
    attribute(1,3,gl.FLOAT,false,32,12)
    attribute(2,4,gl.UNSIGNED_BYTE,true,32,24)
    attribute(3,1,gl.FLOAT,false,32,28)
  }
  function mesh(key,pipe=meshes) {
    const bytes=assets[key]
    const header=new DataView(bytes.buffer)
    const size=header.getUint32(4,true)*32
    const count=header.getUint32(8,true)
    if(header.getUint32(0,true)!==0x4853454d || bytes.length!==256+size+count*4) throw Error("Invalid mesh "+key)
    const vao=gl.createVertexArray()
    gl.bindVertexArray(vao)
    gl.bindBuffer(gl.ARRAY_BUFFER,gl.createBuffer())
    gl.bufferData(gl.ARRAY_BUFFER,bytes.subarray(256,256+size),gl.STATIC_DRAW)
    gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,gl.createBuffer())
    gl.bufferData(gl.ELEMENT_ARRAY_BUFFER,bytes.subarray(256+size),gl.STATIC_DRAW)
    modelAttributes()
    const slot=gl.getUniformLocation(pipe,"model")
    return function draw(kind,instances) {
      gl.useProgram(pipe)
      gl.uniform1i(slot,kind)
      gl.bindVertexArray(vao)
      gl.drawElementsInstanced(gl.TRIANGLES,count,gl.UNSIGNED_INT,0,instances)
    }
  }
  const clouds=program("screen.vert","storm.frag")
  const flame=program("screen.vert","blast.frag")
  const land=program("terrain.vert","terrain.frag")
  const earth=program("earth.vert","earth.frag")
  const debris=program("debris.vert","earth.frag")
  const spray=program("spray.vert","spray.frag")
  const splashes=program("splash.vert","splash.frag")
  const meshes=program("mesh.vert","mesh.frag")
  const swords=program("guard.vert","guard.frag")
  const glances=program("glance.vert","glance.frag")
  const interior=program("transport.vert","transport.frag")
  const dust=program("cabin_fx.vert","fire.frag")
  const airframe=program("airframe.vert","airframe.frag")
  const airFX=program("air_fx.vert","air_fx.frag")
  const vents=program("breach_fx.vert","air_fx.frag")
  const curtain=program("field.vert","field.frag")
  const fire=program("fire.vert","fire.frag")
  const rain=program("rain.vert","rain.frag")
  const grading=program("screen.vert","post.frag")
  const hud=program("hud.vert","hud.frag")
  const model=gl.getUniformLocation(meshes,"model")
  texture(0,"storm.rgba",512,512,gl.RGBA)
  texture(1,"mud.rgba",1024,1024,gl.RGBA)
  texture(3,"type.r8",1024,512,gl.RED,false)
  texture(6,"fremen.rgba",1254,1254,gl.RGBA,false)
  const spire=mesh("spire.mesh"), squad=mesh("squad.mesh"), weapon=mesh("rifle.mesh"), charge=mesh("charge.mesh")
  const bay=mesh("bay.mesh",interior),wall=mesh("bulkhead.mesh",interior),crew=mesh("crew.mesh",interior)
  const warden=mesh("warden.mesh",swords),rank=mesh("rank.mesh",swords)
  const knife=mesh("knife.mesh",swords),glove=mesh("gauntlet.mesh",swords)
  const lander=mesh("lander.mesh",airframe),missile=mesh("missile.mesh",airframe)
  const smallBay=mesh("bay-far.mesh",interior),smallWall=mesh("bulkhead-far.mesh",interior),smallCrew=mesh("crew-far.mesh",interior)
  function drawTeams(far,frames,doors,suits) {
    const people=Number(g.drawnTroops(far)),ships=Number(g.drawnCabins(far)),kind=far?6:3
    if(people)suits(kind+1,people)
    if(ships) {
      doors(kind+2,ships*2)
      frames(kind,ships*6)
    }
  }
  const wreck=gl.createVertexArray(), wreckBuffer=gl.createBuffer()
  let uploaded=0n, wreckSize=0
  function drawWreck() {
    const revision=g.wreckRevision()
    if (!revision) return
    gl.bindVertexArray(wreck)
    if (uploaded!==revision) {
      const start=Number(g.wreckMesh())
      wreckSize=Number(g.wreckMeshCount())
      gl.bindBuffer(gl.ARRAY_BUFFER,wreckBuffer)
      gl.bufferData(gl.ARRAY_BUFFER,new Uint8Array(g.memory.buffer,start,wreckSize*32),gl.STATIC_DRAW)
      modelAttributes()
      uploaded=revision
    }
    gl.useProgram(meshes)
    gl.uniform1i(model,4)
    gl.drawArrays(gl.TRIANGLES,0,wreckSize)
  }
  const ground=gl.createVertexArray(),tiles=gl.createBuffer()
  gl.bindVertexArray(ground)
  gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,gl.createBuffer())
  const indices=Number(g.terrainElements())
  gl.bufferData(gl.ELEMENT_ARRAY_BUFFER,new Uint16Array(g.memory.buffer,indices,6144),gl.STATIC_DRAW)
  gl.bindBuffer(gl.ARRAY_BUFFER,tiles)
  gl.vertexAttribDivisor(0,1)
  gl.activeTexture(gl.TEXTURE4)
  gl.bindTexture(gl.TEXTURE_2D,gl.createTexture())
  gl.texStorage2D(gl.TEXTURE_2D,1,gl.RGBA8,1025,1025)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.NEAREST)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.NEAREST)
  let drawnWave=-1n
  gl.activeTexture(gl.TEXTURE5)
  gl.bindTexture(gl.TEXTURE_2D,gl.createTexture())
  gl.texStorage2D(gl.TEXTURE_2D,1,gl.RGBA8,129,129)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.NEAREST)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.NEAREST)
  function drawTerrain() {
    gl.useProgram(land)
    gl.bindVertexArray(ground)
    gl.bindBuffer(gl.ARRAY_BUFFER,tiles)
    const revision=g.waveVersion()
    if(drawnWave!==revision){
      gl.activeTexture(gl.TEXTURE5)
      const field=new Uint8Array(g.memory.buffer,Number(g.waveData()),129*129*4)
      gl.texSubImage2D(gl.TEXTURE_2D,0,0,0,129,129,gl.RGBA,gl.UNSIGNED_BYTE,field)
      gl.activeTexture(gl.TEXTURE2)
      drawnWave=revision
    }
    const rows=Number(g.terrainRows())
    if(rows) {
      gl.activeTexture(gl.TEXTURE4)
      const changed=new Uint8Array(g.memory.buffer,Number(g.terrainData()),rows*4100)
      gl.texSubImage2D(gl.TEXTURE_2D,0,0,Number(g.terrainStart()),1025,rows,gl.RGBA,gl.UNSIGNED_BYTE,changed)
      gl.activeTexture(gl.TEXTURE2)
      g.terrainUploaded()
    }
    const count=Number(g.visibleDetail()),flat=Number(g.visibleFlat())
    gl.bufferData(gl.ARRAY_BUFFER,new Uint8Array(g.memory.buffer,Number(g.visibleTiles()),(count+flat)*3),gl.DYNAMIC_DRAW)
    if(count) {
      attribute(0,3,gl.UNSIGNED_BYTE,false,3,0)
      gl.drawElementsInstanced(gl.TRIANGLES,6144,gl.UNSIGNED_SHORT,0,count)
    }
    if(flat) {
      attribute(0,3,gl.UNSIGNED_BYTE,false,3,count*3)
      gl.drawElementsInstanced(gl.TRIANGLES,g.waveOn()?96:6,gl.UNSIGNED_SHORT,0,flat)
    }
  }
  const empty=gl.createVertexArray(), overlay=gl.createVertexArray()
  const uiBuffer=gl.createBuffer(), frame=gl.createBuffer()
  gl.bindVertexArray(overlay)
  gl.bindBuffer(gl.ARRAY_BUFFER,uiBuffer)
  attribute(0,2,gl.SHORT,false,12,0)
  attribute(1,2,gl.SHORT,false,12,4)
  attribute(2,4,gl.UNSIGNED_BYTE,true,12,8)
  const target=gl.createFramebuffer(),depth=gl.createRenderbuffer(),layer=gl.createTexture()
  gl.activeTexture(gl.TEXTURE2)
  gl.bindTexture(gl.TEXTURE_2D,layer)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE)
  const boneFrame=gl.createBuffer()
  gl.bindBufferBase(gl.UNIFORM_BUFFER,7,boneFrame)
  const lineFrame=gl.createBuffer()
  gl.bindBufferBase(gl.UNIFORM_BUFFER,6,lineFrame)
  const mudFrame=gl.createBuffer()
  const airFrame=gl.createBuffer(),damageFrame=gl.createBuffer()
  gl.bindBufferBase(gl.UNIFORM_BUFFER,2,airFrame)
  gl.bindBufferBase(gl.UNIFORM_BUFFER,3,damageFrame)
  const riders=[gl.createBuffer(),gl.createBuffer()]
  riders.forEach((v,i)=>gl.bindBufferBase(gl.UNIFORM_BUFFER,4+i,v))
  gl.bindBufferBase(gl.UNIFORM_BUFFER,1,mudFrame)
  gl.bindBufferBase(gl.UNIFORM_BUFFER,0,frame)
  gl.depthFunc(gl.LEQUAL)
  function pass(p,n,instances=1) {
    gl.useProgram(p)
    gl.bindVertexArray(empty)
    gl.drawArrays(gl.TRIANGLES,0,n*instances)
  }

  let width=0,height=0
  return function draw(scale=1) {
    const pixelRatio=Math.min(devicePixelRatio,1920/innerWidth,1200/innerHeight)*scale
    const w=Math.max(1,Math.round(innerWidth*pixelRatio)),h=Math.max(1,Math.round(innerHeight*pixelRatio))
    gl.bindFramebuffer(gl.FRAMEBUFFER,target)
    if (width!==w || height!==h) {
      canvas.width=width=w
      canvas.height=height=h
      gl.viewport(0,0,w,h)
      gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA8,w,h,0,gl.RGBA,gl.UNSIGNED_BYTE,null)
      gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,gl.TEXTURE_2D,layer,0)
      gl.bindRenderbuffer(gl.RENDERBUFFER,depth)
      gl.renderbufferStorage(gl.RENDERBUFFER,gl.DEPTH_COMPONENT24,w,h)
      gl.framebufferRenderbuffer(gl.FRAMEBUFFER,gl.DEPTH_ATTACHMENT,gl.RENDERBUFFER,depth)
      if (gl.checkFramebufferStatus(gl.FRAMEBUFFER)!==gl.FRAMEBUFFER_COMPLETE) throw Error("Framebuffer setup failed")
    }
    const ptr=Number(g.drawFrame(BigInt(w),BigInt(h)))
    for(const [i,bank] of riders.entries()) {
      const group=BigInt(i)
      gl.bindBuffer(gl.UNIFORM_BUFFER,bank)
      gl.bufferData(gl.UNIFORM_BUFFER,new Uint8Array(g.memory.buffer,Number(g.riderPacket(group)),Number(g.riderBytes(group))),gl.DYNAMIC_DRAW)
    }
    if(g.frontCount() || g.rearCount() || g.handBlade()) {
      gl.bindBuffer(gl.UNIFORM_BUFFER,boneFrame)
      gl.bufferData(gl.UNIFORM_BUFFER,new Uint8Array(g.memory.buffer,Number(g.bonePacket()),Number(g.boneBytes())),gl.DYNAMIC_DRAW)
    }
    gl.bindBuffer(gl.UNIFORM_BUFFER,lineFrame)
    gl.bufferData(gl.UNIFORM_BUFFER,new Uint8Array(g.memory.buffer,Number(g.linePacket()),Number(g.lineBytes())),gl.DYNAMIC_DRAW)
    gl.bindBuffer(gl.UNIFORM_BUFFER,damageFrame)
    gl.bufferData(gl.UNIFORM_BUFFER,new Uint8Array(g.memory.buffer,Number(g.damagePacket()),Number(g.damageBytes())),gl.DYNAMIC_DRAW)
    gl.bindBuffer(gl.UNIFORM_BUFFER,airFrame)
    gl.bufferData(gl.UNIFORM_BUFFER,new Uint8Array(g.memory.buffer,Number(g.airPacket()),Number(g.airBytes())),gl.DYNAMIC_DRAW)
    gl.bindBuffer(gl.UNIFORM_BUFFER,mudFrame)
    gl.bufferData(gl.UNIFORM_BUFFER,new Uint8Array(g.memory.buffer,Number(g.mudPacket()),Number(g.mudBytes())),gl.DYNAMIC_DRAW)
    gl.bindBuffer(gl.UNIFORM_BUFFER,frame)
    gl.bufferData(gl.UNIFORM_BUFFER,new Uint8Array(g.memory.buffer,ptr,Number(g.frameBytes())),gl.DYNAMIC_DRAW)
    gl.enable(gl.DEPTH_TEST)
    gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT)
    const aboard=g.inTransport()
    if(g.exteriorVisible()) {
      pass(clouds,3)
      drawTerrain()
      pass(earth,18,152*152)
      pass(debris,Number(g.clodVertices()))
      if(!g.inDrill())spire(0,1)
      if(g.wreckBodyCount())drawWreck()
      squad(1,12)
      const count=Number(g.fleetSize())
      if(count) {
        gl.enable(gl.CULL_FACE)
        lander(0,count)
        if(g.airRounds())missile(1,Number(g.airRounds()))
        drawTeams(0n,bay,wall,crew)
        drawTeams(1n,smallBay,smallWall,smallCrew)
        gl.disable(gl.CULL_FACE)
      }
      const front=Number(g.frontCount()),rear=Number(g.rearCount()),files=Number(g.knifeFiles())
      if(front)warden(0,front)
      if(rear)rank(1,rear)
      if(files)knife(2,files)
      if (g.showCharge()) charge(3,1)
      gl.enable(gl.BLEND)
      gl.depthMask(false)
      gl.blendFunc(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA)
      const wreckCount=Number(g.wreckBodyCount())
      if(g.showBlast()) pass(flame,3)
      pass(spray,6,128+5*80+12*14+4*wreckCount)
      pass(splashes,Number(g.splashVertices()))
      if(count) {
        gl.blendFunc(gl.ONE,gl.ONE_MINUS_SRC_ALPHA)
        pass(airFX,6*Number(g.airQuads()))
      }
      // Mark only visible field fragments in alpha. The weapon writes
      // opaque pixels afterwards so the exterior lens cannot warp it.
      gl.blendFuncSeparate(gl.ONE,gl.ONE,gl.ZERO,gl.ONE_MINUS_SRC_ALPHA)
      pass(curtain,Number(g.fieldVertices()))
      gl.blendFunc(gl.ONE,gl.ONE)
      pass(fire,6,Number(g.lightQuads()))
      const flashes=Number(g.glanceQuads())
      if(flashes) pass(glances,6,flashes)
      pass(rain,6,86500)
      gl.disable(gl.BLEND)
      gl.depthMask(true)
    }
    if(aboard) {
      gl.enable(gl.CULL_FACE)
      crew(1,8)
      bay(0,6)
      wall(2,2)
      gl.disable(gl.CULL_FACE)
      gl.enable(gl.BLEND)
      gl.depthMask(false)
      gl.blendFunc(gl.ONE,gl.ONE)
      pass(dust,6,384)
      gl.disable(gl.BLEND)
      gl.depthMask(true)
    }
    if(g.ventQuads()) {
      gl.enable(gl.BLEND)
      gl.depthMask(false)
      gl.blendFunc(gl.ONE,gl.ONE_MINUS_SRC_ALPHA)
      pass(vents,6*Number(g.ventQuads()))
      gl.disable(gl.BLEND)
      gl.depthMask(true)
    }
    if(g.showWeapon()) {
      gl.clear(gl.DEPTH_BUFFER_BIT)
      if (g.handBlade()) {knife(3,1);glove(3,1)}
      else weapon(2,1)
    }
    gl.disable(gl.DEPTH_TEST)
    gl.bindFramebuffer(gl.FRAMEBUFFER,null)
    pass(grading,3)
    const ui=Number(g.drawHud(BigInt(w),BigInt(h)))
    const count=Number(g.displayCount())
    if (count) {
      gl.useProgram(hud)
      gl.bindVertexArray(overlay)
      // ARRAY_BUFFER is global state. The terrain pass left its tile list
      // bound, and selecting a VAO alone does not change the upload target.
      gl.bindBuffer(gl.ARRAY_BUFFER,uiBuffer)
      gl.bufferData(gl.ARRAY_BUFFER,new Uint8Array(g.memory.buffer,ui,count*12),gl.STREAM_DRAW)
      gl.enable(gl.BLEND)
      gl.blendFunc(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA)
      gl.drawArrays(gl.TRIANGLES,0,count)
      gl.disable(gl.BLEND)
    }
  }
}
function play(game,draw) {
  const keys = new Map(Object.entries({
    KeyW:1, KeyS:2, KeyA:4, KeyD:8, Space:16, ShiftLeft:32, ShiftRight:32,
    ControlLeft:64, ControlRight:64, AltLeft:128, AltRight:128, KeyR:256,
    ArrowLeft:512, ArrowRight:1024, ArrowUp:2048, ArrowDown:4096, KeyE:8192
  }))
  const held=new Set()
  let buttons=0,mode=0,locked=false,audio,playAt=0
  let muted=location.hash==="#mute"
  if(muted)game.toggleAudio()
  function input() {
    let mask=buttons
    for (const code of held) mask|=keys.get(code)
    game.setInput(BigInt(mask))
  }
  function queueAudio() {
    if (!audio || muted || audio.state!=="running" || mode===2) return
    // At 24 kHz, one 60 Hz tick is 400 samples. Spread the overlapping
    // crashes across frames instead of mixing several ticks in one go.
    const frames=mode>=3 ? 400 : 1024
    playAt=Math.max(audio.currentTime+.004,playAt)
    while(playAt<audio.currentTime+.065) {
      const start=Number(game.soundBlock(BigInt(frames)))
      const block=new Int16Array(game.memory.buffer,start,2*frames)
      const pcm=audio.createBuffer(2,frames,24000)
      for (let ear=0; ear<2; ++ear) {
        const channel=pcm.getChannelData(ear)
        for(let i=0;i<frames;i++) channel[i]=block[i*2+ear]/32768
      }
      const source=audio.createBufferSource()
      source.buffer=pcm
      source.connect(audio.destination)
      source.start(playAt)
      playAt+=frames/24000
    }
  }
  // Embedded viewers may block pointer lock, omit the API or never answer
  // a request. Use canvas coordinates until the browser confirms capture.
  let pointer=null,edgeX=0,edgeY=0
  function resetPointer(event=null) {
    pointer=event
    edgeX=edgeY=0
  }
  function edgeSpeed(coord,size) {
    const band=Math.min(36,size*.06)
    if(!band)return 0
    const depth=1-Math.max(0,Math.min(coord,size-coord))/band
    return depth>0 ? Math.sign(coord-size/2)*depth*depth : 0
  }
  function freeLook() {
    if(mode===1 && !locked)canvas.classList.add("free-look")
  }
  function overDrill(event) {
    return Boolean(game.drillHit(BigInt(Math.floor(event.offsetX)),BigInt(Math.floor(event.offsetY)),
                                 BigInt(canvas.clientWidth),BigInt(canvas.clientHeight)))
  }
  function start(event,drill=false) {
    if(mode===1)return
    if(mode!==2) {
      discardAudio()
      game.seedWreck(BigInt(Math.floor(Math.random()*4294967296)))
    }
    held.clear()
    buttons=0
    canvas.style.cursor=""
    mode=Number(drill?game.beginVanguard():game.beginPlay())
    resetPointer(event)
    canvas.focus()
    try {
      if(canvas.requestPointerLock)canvas.requestPointerLock()?.catch(freeLook)
      else freeLook()
    } catch {freeLook()}
    resumeAudio()
  }
  function discardAudio() {
    // Drop blocks already scheduled with Web Audio on mute or redeploy.
    // Pausing instead suspends the same clock, including sounds in flight.
    audio?.close().catch(()=>{})
    audio=undefined
    playAt=0
  }
  function resumeAudio() {
    if(!muted && window.AudioContext) {
      try {
        audio??=new AudioContext()
        audio.resume().catch(()=>{})
      } catch {}
    }
  }
  function pause() {
    if(mode!==1)return
    held.clear()
    buttons=0
    resetPointer()
    canvas.classList.remove("free-look")
    mode=Number(game.togglePause())
    audio?.suspend().catch(()=>{})
    if(document.pointerLockElement)document.exitPointerLock()
  }
  document.addEventListener("pointerlockchange",()=>{
    const wasLocked=locked
    locked=document.pointerLockElement===canvas
    resetPointer()
    canvas.classList.remove("free-look")
    if(wasLocked && !locked)pause()
    if(locked && mode!==1)document.exitPointerLock()
  })
  document.addEventListener("pointerlockerror",freeLook)
  document.addEventListener("visibilitychange",()=>{if(document.hidden)pause()})
  addEventListener("blur",pause)
  canvas.addEventListener("blur",pause)
  addEventListener("resize",()=>resetPointer())
  canvas.addEventListener("contextmenu",event=>event.preventDefault())
  canvas.addEventListener("mousedown",event=>{
    event.preventDefault()
    if(mode!==1) {
      if(event.button===0)start(event,overDrill(event))
      return
    }
    if(!locked)canvas.focus()
    if(event.button===0)buttons|=64
    if(event.button===2)buttons|=128
    input()
  })
  addEventListener("mouseup",event=>{
    if(event.button===0)buttons&=~64
    if(event.button===2)buttons&=~128
    input()
  })
  canvas.addEventListener("mouseenter",event=>resetPointer(event))
  canvas.addEventListener("mouseleave",()=>{
    resetPointer()
    if(!locked && buttons) {
      buttons=0
      input()
    }
  })
  canvas.addEventListener("mousemove",event=>{
    if(mode!==1) {
      canvas.style.cursor=overDrill(event)?"pointer":""
      return
    }
    let dx=event.movementX,dy=event.movementY
    if(!locked) {
      if(document.activeElement!==canvas)return
      if(!canvas.classList.contains("free-look"))freeLook()
      if(pointer) {
        dx=event.clientX-pointer.clientX
        dy=event.clientY-pointer.clientY
      }
      pointer=event
      if(!dx && !dy)return
      edgeX=edgeSpeed(event.clientX,innerWidth)
      edgeY=edgeSpeed(event.clientY,innerHeight)
    }
    if(dx || dy)game.look(BigInt(Math.round(dx)),BigInt(Math.round(dy)))
  })
  addEventListener("keydown",event=>{
    const code=event.code
    if(event.metaKey || (event.ctrlKey && !keys.has(code)))return
    if(keys.has(code))event.preventDefault()
    if(event.repeat)return
    if(code==="Enter") {
      if(mode===1)game.leaveTransport()
      else start()
    }
    if(code==="KeyK" && mode!==1 && mode!==2)start(null,true)
    if(code==="Escape")pause()
    if(code==="KeyH")game.toggleHud()
    if(code==="KeyV")game.toggleCraterView()
    if(code==="KeyM") {
      muted=Boolean(game.toggleAudio())
      if(muted)discardAudio()
      else if(mode===1)resumeAudio()
    }
    if(code==="KeyF") {
      if(document.fullscreenElement)document.exitFullscreen()
      else canvas.requestFullscreen?.().catch(()=>{})
    }
    if(mode===1 && keys.has(code)) {
      held.add(code)
      input()
    }
  })
  addEventListener("keyup",event=>{
    held.delete(event.code)
    input()
  })
  let last=0,scale=1,frames=0,stamp=0
  function frame(now) {
    try {
      // The cursor cannot be recentered without pointer lock. Keep turning
      // near an edge, at a rate independent of the display refresh rate.
      if(mode===1 && !locked && (edgeX || edgeY)) {
        const dt=Math.max(0,Math.min(80,now-last))
        game.look(BigInt(Math.round(edgeX*dt*1.6)),BigInt(Math.round(edgeY*dt)))
      }
      const ticks=game.advance(BigInt(Math.round(now*1000)))
      const state=Number(game.playMode())
      if(mode===1 && state!==1) {
        resetPointer()
        canvas.classList.remove("free-look")
        if(locked)document.exitPointerLock()
      }
      mode=state
      // The end camera only moves on simulation ticks. On high refresh
      // displays, avoid resubmitting identical wreckage and terrain.
      if(mode<2 || (mode!==2 && ticks) || now-last>70) {
        draw(scale)
        last=now
      }
      // Reduce render resolution on slower devices, retaining the 60 Hz simulation.
      if(mode===1 && ++frames===55) {
        if(stamp>0 && now-stamp>1620 && scale>.65) scale-=.15
        stamp=now
        frames=0
      }
      if(mode!==1)stamp=0
      if(audio)queueAudio()
      requestAnimationFrame(frame)
    } catch (error) {fail(error)}
  }
  message.textContent=""
  canvas.addEventListener("webglcontextlost",event=>{
    event.preventDefault()
    pause()
    message.textContent="The graphics device was reset. Reload to restart."
  })
  requestAnimationFrame(frame)
}

async function main() {
  const assets={}
  await Promise.all(Object.keys(data).map(async key=>{
    assets[key]=await unpack(data[key])
    delete data[key]
  }))
  // The shared physics library includes optional host calls. The simulation
  // uses its portable solver only. Fail explicitly on any host dependency.
  const {instance} = await WebAssembly.instantiate(assets["game.wasm"],{
    flex:{syscall(){ throw Error("Unavailable host call in the offline game") }}
  })
  const game=instance.exports
  const ptr=Number(game.spireHeader())
  new Uint8Array(game.memory.buffer,ptr,256).set(assets["spire.mesh"].subarray(0,256))
  new Uint8Array(game.memory.buffer,Number(game.squadHeader()),256).set(assets["squad.mesh"].subarray(0,256))
  new Uint8Array(game.memory.buffer,Number(game.landerHeader()),256).set(assets["lander.mesh"].subarray(0,256))
  if (!game.startEngine()) throw Error("The spire assembly failed validation")
  for(const [name,init] of [["ballistics.wav",game.initSound],["spire.wav",game.initMachine],["transport.wav",game.initTransport],
                            ["helmet.wav",game.initHelmet],["blades.wav",game.initBlades]]) {
    const bank=assets[name], size=BigInt(bank.length)
    const samples=game.__flex_alloc(size)
    new Uint8Array(game.memory.buffer,Number(samples),bank.length).set(bank)
    if (!init(samples,size)) throw Error("Invalid "+name)
  }
  const draw=renderer(game,assets)
  for(const key of Object.keys(assets))delete assets[key]
  play(game,draw)
}
main().catch(fail)
