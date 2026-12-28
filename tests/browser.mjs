// Launch only the packed local build in a fresh headless Chromium profile.
// The test drives real input through the private DevTools pipe.
import {spawn} from "node:child_process"
import {once} from "node:events"
import {mkdtemp, rm, writeFile} from "node:fs/promises"
import {resolve} from "node:path"
import {pathToFileURL} from "node:url"
import assert from "node:assert/strict"

const profile=await mkdtemp(resolve("build/web-test-"))
const url=pathToFileURL(resolve("build/Rain-Spire.html")).href
const chrome=spawn(process.env.CHROMIUM || "chromium",[
  "--headless=new","--mute-audio","--disable-audio-output","--no-first-run","--disable-default-apps","--disable-background-networking",
  "--disable-extensions","--use-angle=swiftshader","--enable-unsafe-swiftshader",
  "--remote-debugging-pipe","--user-data-dir="+profile,"about:blank"
],{stdio:["ignore","ignore","ignore","pipe","pipe"],env:{...process.env,PULSE_SERVER:"unix:"+profile+"/no-audio"}})
const closed=once(chrome,"exit")
const pending=new Map(),errors=[]
closed.then(()=>{for(const p of pending.values())p.reject(Error("Test browser closed"))})
let partial="",seq=0,sessionId,embedded
chrome.stdio[4].setEncoding("utf8").on("data",chunk=>{
  const parts=(partial+chunk).split("\0")
  partial=parts.pop()
  for (const msg of parts) {
    const packet=JSON.parse(msg)
    if(packet.method==="Target.attachedToTarget" && packet.params.targetInfo.type==="iframe")
      embedded=packet.params.sessionId
    const p=pending.get(packet.id)
    if(p) {
      pending.delete(packet.id)
      clearTimeout(p.timer)
      if(packet.error)p.reject(new Error(packet.error.message))
      else p.resolve(packet.result)
    }
    if(packet.method==="Runtime.exceptionThrown")errors.push(packet.params.exceptionDetails.text)
    if(packet.method==="Runtime.consoleAPICalled" && packet.params.type==="error")
      errors.push(packet.params.args.map(x=>x.value??x.description).join(" "))
  }
})
function command(method,params={},target=sessionId) {
  return new Promise((resolve,reject)=>{
    const id=++seq
    const timer=setTimeout(()=>reject(new Error("Timed out in "+method)),90000)
    pending.set(id,{resolve,reject,timer})
    chrome.stdio[3].write(JSON.stringify({id,method,params,sessionId:target})+"\0")
  })
}
async function evaluate(expression) {
  const x=await command("Runtime.evaluate",{expression,returnByValue:true,awaitPromise:true},embedded??sessionId)
  if (x.exceptionDetails)throw Error(x.exceptionDetails.text)
  return x.result.value
}
// Control only elapsed time. The real browser still drives animation callbacks,
// events and WebGL. A slow software GPU cannot kill the player between inputs.
async function frames(n,step=0) {
  while(n>0) {
    const count=Math.min(n,12)
    await evaluate(`new Promise(resolve=>{
      let i=${count}
      function next() {
        window.testNow+=${step}
        requestAnimationFrame(()=>{if(--i)next();else resolve(true)})
      }
      next()
    })`)
    n-=count
  }
}
async function rendered() {
  return evaluate(`(()=>{
    const gl=document.querySelector("canvas").getContext("webgl2")
    const frame=new Float32Array(996*4)
    gl.getBufferSubData(gl.UNIFORM_BUFFER,0,frame)
    // Sample the same tracer endpoints and mud contacts WebGL draws.
    const mount=2, heads=[], splashes=[]
    for(let i=0;i<24;i++) {
      const a=4*(40+2*(mount*24+i))
      if(frame[a+3])heads.push(frame[a+3])
    }
    for(let i=0;i<16;i++) {
      const a=4*(280+16*mount+i)
      if(frame[a+3]<.6)splashes.push([frame[a],frame[a+2],frame[a+3]])
    }
    const torso=4*384, rifle=4*(384+2*12)
    const spread=Math.hypot(...[0,1,2].map(k=>frame[torso+k]-frame[rifle+k]))
    const [plates,bodies,peak,landed]=frame.subarray(360*4,361*4)
    const [wave,pitch,roll,dents]=frame.subarray(367*4,368*4)
    const [plumes,impacts,foot,neck]=frame.subarray(368*4,369*4)
    const [transit,front,speed,lifted]=frame.subarray(369*4,370*4)
    const [tip,radius,floor,overhead]=frame.subarray(370*4,371*4)
    const poses=[]
    for(let i=0;i<bodies;i++){
      const start=4*(732+3*i)
      poses.push(Array.from(frame.subarray(start,start+8)))
    }
    return {locked:document.pointerLockElement===gl.canvas, tick:Math.round(frame[3]*60), aimX:frame[12], aimY:frame[13],
            plates,bodies,peak,landed,poses,age:frame[22],eye:frame[1],
            tip,radius,floor,overhead,roof:frame[32]+frame[33],
            wave,pitch,roll,dents,plumes,impacts,foot,neck,transit,front,speed,lifted,
            pressure:frame[126], tilt:frame[124], broken:frame[4*372+3]<0, spread,
            state:frame[21], hp:frame[26], x:frame[0], z:frame[2], ads:frame[15], alive:frame[31],
            planting:frame[130], fuse:frame[159], sweep:frame[36], dodged:frame[37], heads, splashes}
  })()`)
}
const key=(code,down)=>command("Input.dispatchKeyEvent",{type:down?"keyDown":"keyUp",code,key:code})
const mouse=(type,button,buttons)=>command("Input.dispatchMouseEvent",{type,button,buttons,x:220,y:280,clickCount:1})
const move=(x,y)=>command("Input.dispatchMouseEvent",{type:"mouseMoved",x,y,button:"none",buttons:0})
async function checkLook(lock) {
  await mouse("mousePressed","left",1)
  await mouse("mouseReleased","left",0)
  await frames(2)
  const before=await rendered()
  assert.equal(before.locked,lock)
  await move(360,224)
  await frames(2)
  const after=await rendered()
  assert.ok(after.aimX>before.aimX+.15 && after.aimY>before.aimY+.05,JSON.stringify(after))
  await move(220,280)
  await frames(2)
  assert.equal((await rendered()).aimX,before.aimX)
}
async function waitForCanvas(width) {
  const timeout=Date.now()+25000
  while(!await evaluate(`document.querySelector('canvas')?.width===${width}`)) {
    if(errors.length||Date.now()>timeout)throw Error(errors.join("\n")||"Canvas not rendered")
    await frames(1)
  }
}
// Run the unmodified offline game inside the file viewer's sandbox. Input
// goes to the outer page. Read the actual camera from the child renderer.
async function checkEmbeddedLook(clock) {
  const host=resolve(profile,"embedded.html")
  await writeFile(host,`<!doctype html><style>body{margin:0}iframe{display:block;width:100vw;height:100vh;border:0}</style>
    <iframe sandbox="allow-scripts allow-forms allow-popups allow-downloads" src="../Rain-Spire.html#mute"></iframe>`)
  await command("Emulation.setDeviceMetricsOverride",{width:520,height:340,deviceScaleFactor:1,mobile:false})
  await command("Target.setAutoAttach",{autoAttach:true,waitForDebuggerOnStart:true,flatten:true})
  await command("Page.navigate",{url:pathToFileURL(host).href})
  const timeout=Date.now()+10000
  while(!embedded && Date.now()<timeout)await new Promise(r=>setTimeout(r,25))
  assert.ok(embedded,"The sandboxed game frame did not load")
  await command("Page.enable",{},embedded)
  await command("Page.addScriptToEvaluateOnNewDocument",{...clock,runImmediately:true},embedded)
  await command("Runtime.runIfWaitingForDebugger",{},embedded)
  await waitForCanvas(520)
  assert.equal(await evaluate("window.testNow"),1000)
  await checkLook(false)
  await move(518,170)
  await frames(2)
  const edge=await rendered()
  await frames(3,33)
  assert.ok((await rendered()).aimX>edge.aimX+.08,"No turning at the edge")
  await move(300,170)
  await frames(2,33)
  const stopped=await rendered()
  await frames(3,33)
  assert.equal((await rendered()).aimX,stopped.aimX)
  await key("Escape",true)
  await key("Escape",false)
  await frames(2,100)
  assert.equal((await rendered()).state,2)
  console.log("Sandboxed mouse look, edge turning and pause passed without pointer lock")
}
async function snapshot(name) {
  const {data}=await command("Page.captureScreenshot",{format:"png"})
  await writeFile("build/web-"+name+".png",Buffer.from(data,"base64"))
  console.log("Captured",name)
}
try {
  const {targetId}=await command("Target.createTarget",{url:"about:blank"})
  ;({sessionId}=await command("Target.attachToTarget",{targetId,flatten:true}))
  await command("Page.enable")
  await command("Runtime.enable")
  // Play a full mission without any audio device. The next deployment will
  // render its scheduled buffers through an offline Web Audio graph.
  const clock={
    source:`
      Object.defineProperty(window,'AudioContext',{value:undefined,configurable:true})
      window.testNow=1000
      const raf=window.requestAnimationFrame.bind(window)
      window.requestAnimationFrame=cb=>raf(()=>cb(window.testNow))
    `
  }
  await command("Page.addScriptToEvaluateOnNewDocument",clock)
  await command("Emulation.setDeviceMetricsOverride",{width:960,height:540,deviceScaleFactor:1,mobile:false})
  await command("Page.navigate",{url})
  await waitForCanvas(960)
  await frames(2,133.334)
  await snapshot("title")
  assert.equal((await rendered()).state,0)
  assert.equal(await evaluate("typeof AudioContext"),"undefined")
  await checkLook(true)
  await key("ShiftLeft",true)
  await key("KeyW",true)
  await frames(2,133.334)
  await snapshot("play")
  assert.equal((await rendered()).state,1)
  await frames(47,133.334)
  await key("KeyW",false)
  await key("ShiftLeft",false)
  const atBase=await rendered()
  assert.ok(Math.abs(atBase.z)<3 && atBase.hp>0 && atBase.hp<100, JSON.stringify(atBase))
  await move(220,280)
  await key("KeyE",true)
  await frames(6,133.334)
  const placing=await rendered()
  assert.ok(placing.planting>.4 && placing.planting<.7 && !placing.fuse, JSON.stringify(placing))
  await snapshot("plant")
  await frames(6,133.334)
  await key("KeyE",false)
  assert.ok((await rendered()).fuse>4)
  await key("ShiftLeft",true)
  await key("KeyW",true)
  await frames(20,133.334)
  await key("KeyW",false)
  await key("ShiftLeft",false)
  const escaped=await rendered()
  assert.ok(escaped.z< -15 && escaped.fuse>0 && escaped.alive,JSON.stringify(escaped))
  await snapshot("escape")
  // Turn back towards the case and sample the flash while the pressure
  // front is still in the air beneath the intact hull.
  await key("ArrowRight",true)
  await frames(16,133.334)
  await key("ArrowRight",false)
  const toFlash=Math.round((await rendered()).fuse*60)+2
  assert.ok(toFlash>0 && toFlash<=8)
  await frames(1,toFlash*1000/60+.001)
  const flash=await rendered()
  await snapshot("ignition")
  assert.ok(flash.transit>flash.age && flash.front>1 && flash.front<10 && flash.alive && !flash.bodies)
  await frames(1,133.334)
  const rising=await rendered()
  assert.ok(rising.front>10 && rising.lifted>0 && rising.lifted<rising.bodies)
  assert.ok(rising.floor<flash.floor && rising.tip<rising.roof && rising.impacts===0)
  await frames(1,133.334)
  const finished=await rendered()
  assert.ok(finished.state===3 && !finished.alive && !finished.fuse,JSON.stringify(finished))
  assert.ok(finished.plates>=56 && finished.plates<=74 && finished.bodies===finished.plates+5)
  await frames(3,133.334)
  const crown=await rendered()
  await snapshot("crown")
  assert.ok(crown.tip>crown.roof+24 && crown.front>=crown.tip-.51 && crown.overhead===0)
  await frames(5,133.334)
  const flying=await rendered()
  await snapshot("wreck")
  assert.ok(flying.peak>42 && flying.age>1 && flying.age<2)
  assert.equal(flying.bodies,finished.bodies)
  assert.equal(flying.lifted,flying.bodies)
  const spinning=flying.poses.filter((pose,i)=>{
    assert.ok(pose[3]>0 && Math.abs(Math.hypot(...pose.slice(4))-1)<.001)
    return Math.hypot(...pose.slice(4).map((q,k)=>q-finished.poses[i][4+k]))>.01
  })
  assert.ok(spinning.length>flying.bodies*.9,"Missing tumbling fragments")
  // Inspect the same deployed world from above. The limited time step is
  // unchanged and switching back restores the original first-person camera.
  await key("KeyV",true);await key("KeyV",false)
  await frames(4,133.334)
  const pit=await rendered()
  await snapshot("pit")
  assert.ok(pit.overhead===1 && pit.eye>8 && pit.aimY<-.8 && pit.radius>6)
  assert.ok(pit.floor< -4.4 && pit.floor> -5.3 && pit.bodies===flying.bodies)
  await key("KeyV",true);await key("KeyV",false)
  await frames(21,133.334)
  const landing=await rendered()
  await snapshot("landing")
  assert.ok(!landing.overhead && Math.abs(landing.x-flying.x)<.001 && Math.abs(landing.z-flying.z)<.001)
  assert.ok(landing.wave>0 && landing.plumes>0 && landing.impacts>6 && landing.dents===landing.impacts)
  await frames(21,133.334)
  const landed=await rendered()
  assert.ok(landed.landed>landed.bodies*.8 && landed.peak<flying.peak,"Missing wreckage contacts")
  assert.ok(landed.dents>=landing.dents && landed.impacts===landed.dents)
  await key("KeyV",true);await key("KeyV",false)
  await frames(1,17)
  assert.equal((await rendered()).overhead,1)
  console.log("Crossed the field, planted with E, escaped and watched",flying.bodies,"bodies fall")
  await evaluate(`(()=>{
    const graph=window.testSound=new OfflineAudioContext(2,80400,24000)
    class Speakerless {
      start=window.testNow
      destination=graph.destination
      get currentTime(){return (window.testNow-this.start)/1000}
      async resume(){this.state="running"}
      async close(){this.state="closed"}
      createBuffer(...args){return graph.createBuffer(...args)}
      createBufferSource(){return graph.createBufferSource()}
    }
    Object.defineProperty(window,"AudioContext",{value:Speakerless})
  })()`)
  await key("Enter",true)
  await key("Enter",false)
  // Redeploy resets the fixed-step clock. Feed it a zero-time frame before
  // advancing, even if both key events arrived between animation callbacks.
  await frames(2)
  const redeployed=await rendered()
  assert.equal(redeployed.tick,0)
  assert.equal(redeployed.bodies,0)
  assert.equal(redeployed.alive,1)
  for(const field of ["dents","wave","pitch","roll","foot","neck","plumes","transit","front","lifted","overhead","tip","floor"])
    assert.equal(redeployed[field],0,field+" persisted across deployments")
  await frames(59,1000/30)
  // Wait for the first visible contacts. Step right across the incoming
  // stream and watch the same rounds continue down the abandoned route.
  const incoming=await rendered()
  assert.equal(incoming.tick,118)
  assert.ok(!incoming.broken && incoming.spread<.55 && !incoming.pressure,JSON.stringify(incoming))
  assert.ok(incoming.sweep===2 && incoming.hp===100 && incoming.heads.length>=14 &&
            incoming.heads.every(s=>Math.abs(s)===1) && incoming.splashes.length>=1,JSON.stringify(incoming))
  await key("KeyD",true)
  await key("ArrowDown",true)
  await frames(12,1000/30)
  await key("ArrowDown",false)
  const splash=await rendered()
  assert.equal(splash.tick,142)
  const path=splash.splashes.map(v=>v[1])
  assert.ok(splash.broken && splash.spread>.85 && splash.pressure>.1,JSON.stringify(splash))
  assert.ok(splash.sweep===2 && splash.hp===100 && splash.x>1.5 && splash.heads.length>=14 &&
            path.length>=10 && Math.max(...path)-Math.min(...path)>4 &&
            splash.splashes.every(v=>Math.abs(v[0])<.45),JSON.stringify(splash))
  await snapshot("splash")
  await frames(9,1000/30)
  const shock=await rendered()
  assert.ok(shock.pressure>.7 && shock.hp===100 && shock.tilt<0 && shock.spread>1.5,JSON.stringify(shock))
  console.log("The tracer broke the suit apart and the nearby burst kicked the view without damage")
  await key("KeyD",false)
  await frames(18,1000/30)
  const safe=await rendered()
  assert.ok(safe.hp===100 && safe.dodged===1 && safe.x>3 && safe.splashes.some(v=>Math.abs(v[1]-59)<.5),
            JSON.stringify(safe))
  console.log("Stepped clear of the incoming burst at full health while tracers crossed the original position")
  await frames(4,1000/30)
  await key("KeyM",true)
  await key("KeyM",false)
  const sound=await evaluate(`(async()=>{
    const pcm=await testSound.startRendering()
    const rms=(ear,from,to)=>{
      const channel=pcm.getChannelData(ear).subarray(from,to)
      return Math.sqrt(channel.reduce((a,b)=>a+b*b,0)/channel.length)
    }
    // At 343 m/s the opening reports already overlap the rain by 0.2 s.
    // Compare 20–100 ms of rain with the first 250–550 ms of the battle.
    return [0,1].map(ear=>[rms(ear,480,2400),rms(ear,6000,13200),rms(ear,60000,71040),rms(ear,67920,73080)])
  })()`)
  for(const [rain,burst,impact] of sound)
    assert.ok(rain>.005 && burst>rain*2 && impact>rain*3 && impact>burst,JSON.stringify(sound))
  // Measure impact loudness across both channels. The far ear gets
  // progressively quieter as the stream sweeps to the player's left.
  const stereoRms=band=>Math.hypot(sound[0][band],sound[1][band])/Math.SQRT2
  assert.ok(stereoRms(2)>stereoRms(1)*1.6,JSON.stringify(sound))
  // The player sidestepped right. The tracer stream now passes to the left.
  assert.ok(sound[0][2]>sound[1][2]*1.5 && sound[0][2]>sound[0][0]*6,JSON.stringify(sound))
  assert.ok(sound[0][3]>sound[1][3]*2,JSON.stringify(sound))
  console.log("Offline Web Audio rendered rain, delayed cannon fire and the burst passing on the left")
  await mouse("mousePressed","right",2)
  await mouse("mousePressed","left",3)
  await frames(4,100)
  assert.equal((await rendered()).ads,1)
  await snapshot("aim")
  await mouse("mouseReleased","left",2)
  await mouse("mouseReleased","right",0)
  await key("Escape",true)
  await key("Escape",false)
  await frames(2,100)
  assert.equal((await rendered()).state,2)
  await snapshot("pause")
  assert.equal(await evaluate('document.querySelector("canvas").getContext("webgl2").getError()'),0)
  await checkEmbeddedLook(clock)
  assert.deepEqual(errors,[])
  console.log("Offline WebGL2 rendered with no WebGL or script errors")
} finally {
  for (const item of pending.values())clearTimeout(item.timer)
  chrome.kill("SIGTERM")
  const force=setTimeout(()=>chrome.kill("SIGKILL"),4000)
  await closed
  clearTimeout(force)
  // A GPU or network helper can finish a profile write after Chromium exits.
  await rm(profile,{recursive:true,force:true,maxRetries:5,retryDelay:100})
}
