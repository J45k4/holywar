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

function dimensions(scale=1) {
  const ratio=Math.min(devicePixelRatio,1920/innerWidth,1200/innerHeight)*scale
  return [BigInt(Math.max(1,Math.round(innerWidth*ratio))),BigInt(Math.max(1,Math.round(innerHeight*ratio)))]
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
  function start(event,drill=false,ridge=drill && event?.shiftKey) {
    if(mode===1)return
    if(mode!==2) {
      discardAudio()
      game.seedWreck(BigInt(Math.floor(Math.random()*4294967296)))
    }
    // Keep the Shift used to start the ridge drill if the player
    // goes straight into a run. Discard inputs from the previous life.
    for (const code of held)if(!ridge || keys.get(code)!==32)held.delete(code)
    buttons=0
    canvas.style.cursor=""
    mode=Number(ridge?game.beginRidge():drill?game.beginVanguard():game.beginPlay())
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
    if(code==="KeyK" && mode!==1 && mode!==2)start(null,true,event.shiftKey)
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
    if(mode!==1 && keys.get(code)===32)held.add(code)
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
  const copy=bytes=>{
    const ptr=game.__flex_alloc(BigInt(bytes.length))
    new Uint8Array(game.memory.buffer,Number(ptr),bytes.length).set(bytes)
    return ptr
  }
  const encoder=new TextEncoder()
  for (const [name,bytes] of Object.entries(assets)) {
    if (!/\.(?:mesh|rgba|r8|json)$/.test(name)) continue
    const path=encoder.encode("assets/"+name+"\0")
    if (!game.registerAsset(copy(path),copy(bytes),BigInt(bytes.length))) throw Error("Invalid "+name)
    delete assets[name]
  }
  const scene=game.createBattle(...dimensions())
  if (!scene) throw Error("The battle scene failed validation")
  for(const [name,init] of [["ballistics.wav",game.initSound],["spire.wav",game.initMachine],["transport.wav",game.initTransport],
                            ["helmet.wav",game.initHelmet],["blades.wav",game.initBlades]]) {
    const bank=assets[name], size=BigInt(bank.length)
    const samples=game.__flex_alloc(size)
    new Uint8Array(game.memory.buffer,Number(samples),bank.length).set(bank)
    if (!init(samples,size)) throw Error("Invalid "+name)
  }
  const host=await connectEngine(canvas,instance,scene,{
    adaptiveResolution:false,
    onFallback:error=>console.info("Flexscript changing graphics device",error.message)
  })
  function draw(scale) {
    if (!game.updateScene(...dimensions(scale)) || !host.render()) throw Error("Battle frame failed")
    canvas.dataset.renderer=host.backend
  }
  for(const key of Object.keys(assets))delete assets[key]
  play(game,draw)
}
main().catch(fail)
