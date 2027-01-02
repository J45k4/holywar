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
const hardware=process.argv.includes("--gpu")
const webgpu=process.argv.includes("--webgpu")
const gpu=webgpu?["--enable-unsafe-webgpu","--disable-vulkan-surface","--enable-features=Vulkan,WebGPUService",
  ...(hardware?["--use-angle=vulkan","--use-vulkan=native","--ignore-gpu-blocklist","--enable-webgpu-developer-features"]:
    ["--use-angle=swiftshader","--use-vulkan=swiftshader","--enable-unsafe-swiftshader"])]:hardware?["--enable-gpu","--use-angle=gl"]:
  ["--use-angle=swiftshader","--enable-unsafe-swiftshader"]
const chrome=spawn(process.env.CHROMIUM || "chromium",[
  "--headless=new","--mute-audio","--disable-audio-output","--no-first-run","--disable-default-apps","--disable-background-networking",
  "--disable-extensions",...gpu,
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
    if(packet.method==="Runtime.exceptionThrown") {
      const details=packet.params.exceptionDetails
      errors.push((details.exception?.description??details.text).slice(0,1000))
    }
    if(packet.method==="Runtime.consoleAPICalled" && packet.params.type==="error")
      errors.push(packet.params.args.map(x=>x.value??x.description).join(" "))
  }
})
function command(method,params={},target=sessionId) {
  return new Promise((resolve,reject)=>{
    const id=++seq
    // At a hull breach the CPU renderer must finish drawing both the
    // cabin and the battlefield before Chromium can read back the frame.
    const readback=!hardware && method==="Page.captureScreenshot"
    const timer=setTimeout(()=>reject(new Error("Timed out in "+method)),readback?240000:90000)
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
    // Keep each DevTools request within its timeout even when SwiftShader
    // draws a full transport. The number of rendered frames stays the same.
    const count=Math.min(n,hardware?12:3)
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
    const frame=window.testBlock(0,1023)
    const traffic=window.testBlock(2,958)
    const hulls=window.testBlock(3,1022)
    const line=window.testBlock(6,997)
    const [lost,cannonHits,shardHits,airDents]=hulls
    const [deck,thrown,offboard,riderHits]=hulls.subarray(607*4,608*4)
    const bores=Array.from({length:7},(_,i)=>{
      const start=(791+17*i)*4
      return Array.from({length:hulls[start]},(_,j)=>Array.from(hulls.subarray(start+4+j*8,start+12+j*8)))
    })
    const deckHoles=Array.from({length:bores[6].length},(_,i)=>{
      const k=(966+6*8+i)*4
      return Array.from(hulls.subarray(k,k+4))
    })
    const losses=Array.from({length:8},(_,j)=>frame[4*(956+j)+3]).filter(phase=>phase===4).length
    const [ships,flights,deflections,strikes]=traffic
    const aircraft=Array.from({length:ships},(_,i)=>{
      const offset=4*(12+84*i)
      const [damage,joint,elapsed,cause]=hulls.subarray(offset+4,offset+8)
      const parts=damage<1 ? [] : Array.from({length:11},(_,j)=>
        Array.from(hulls.subarray(offset+8+12*j,offset+11+12*j)))
      const [gate,onboard]=hulls.subarray(4*(600+i),4*(601+i))
      const team=Array.from({length:8},(_,j)=>{
        const k=4*(608+8*i+j)
        return Array.from(hulls.subarray(k,k+4))
      })
      return {damage,joint,elapsed,cause,parts,gate,onboard,team}
    })
    const missiles=[]
    for(let i=0;i<flights;i++){
      const m=4*(16+39*i)
      missiles.push({phase:traffic[m+3],age:traffic[m+7],bounce:traffic[m+11],impact:traffic[m+15],source:traffic[m+147],
                     speed:60*Math.hypot(...traffic.subarray(m+4,m+7)),fall:-60*traffic[m+5],
                     roll:traffic[m+151],thrust:traffic[m+155]})
    }
    // Sample the same tracer endpoints and mud contacts the GPU draws.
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
    // Absolute dot product of the two pose quaternions. A rifle still
    // fixed to its carrier cannot turn independently through this angle.
    const alignment=Math.abs([4,5,6,7].reduce((sum,k)=>sum+frame[torso+k]*frame[rifle+k],0))
    const [plates,bodies,peak,landed]=frame.subarray(360*4,361*4)
    const [wave,pitch,roll,dents]=frame.subarray(367*4,368*4)
    const [plumes,impacts,foot,neck]=frame.subarray(368*4,369*4)
    const [transit,front,speed,lifted]=frame.subarray(369*4,370*4)
    const [tip,radius,floor,overhead]=frame.subarray(370*4,371*4)
    const [aboard,hatch,runOut,altitude]=frame.subarray(371*4,372*4)
    const [hit,side]=frame.subarray(965*4,966*4)
    const poses=[]
    for(let i=0;i<bodies;i++){
      const start=4*(732+3*i)
      poses.push(Array.from(frame.subarray(start,start+8)))
    }
    return {locked:document.pointerLockElement===document.querySelector("canvas"), tick:Math.round(frame[3]*60), aimX:frame[12], aimY:frame[13],
            aimZ:frame[14], calm:line[0],visibility:line[1],engagement:line[2],approachTicks:Math.round(line[3]*60),
            knife:line[12],thrust:line[13],reach:line[14],rebound:line[11],parry:line[15],counter:line[16],
            clash:line[31],touch:Array.from(line.subarray(889*4,890*4)),
            flankHits:Array.from({length:12},(_,i)=>line[(422+i*3)*4+3]).filter(k=>k===3).length,
            pierced:line[18],guards:line[20],squad:line[21],contacts:line[22],
            leader:Array.from(line.subarray(32,35)),limbs:Array.from(line.subarray(517*4,547*4)),
            drawn:Array.from({length:6},(_,j)=>line[4*(397+4*j)+3]).filter(t=>t===1).length,
            files:Array.from({length:2},(_,j)=>Array.from(line.subarray(1584+16*j,1587+16*j))),
            // The first standard is carried by an actual reserve soldier.
            rank:Array.from(line.subarray(357*4,357*4+3)),
            steps:Array.from({length:4},(_,j)=>Array.from(line.subarray((985+j)*4,(986+j)*4))),
            legs:Array.from({length:6},(_,j)=>Array.from(line.subarray((923+j)*4,(924+j)*4))),
            plates,bodies,peak,landed,poses,age:frame[22],eye:frame[1],
            aboard,hatch,runOut,altitude,hit,side,ships,missiles,deflections,strikes,
            breakers:[952,955].map(row=>Array.from(traffic.subarray(row*4,row*4+10))),
            lost,cannonHits,shardHits,airDents,aircraft,deck,thrown,offboard,riderHits,bores,losses,deckHoles,
            launches:traffic[60],rockets:traffic[61],blocks:frame[38],shot:frame[39],
            spire:Array.from(frame.subarray(996*4,996*4+3)),
            fieldGap:frame[996*4+3],fieldHalfWidth:frame[1001*4+3],
            battleTime:frame[1002*4],immersion:frame[1002*4+1],inside:frame[1002*4+2],
            heldBreath:frame[1003*4+1],transits:frame[1003*4+3],
            gun:Array.from(frame.subarray(12*4,12*4+3)),
            armed:[0,1,2,3,4].filter(i=>frame[(10+i)*4+3]===1).length,
            tip,radius,floor,overhead,roof:frame[32]+frame[33],
            hullHeight:frame[33],hullRadius:frame[34],fieldRadius:frame[35],
            wave,pitch,roll,dents,plumes,impacts,foot,neck,transit,front,speed,lifted,
            pressure:frame[126], tilt:frame[124], broken:frame[4*372+3]<0, spread, alignment,
            state:frame[21], hp:frame[26], x:frame[0], z:frame[2], ads:frame[15], alive:frame[31],
            planting:frame[130], fuse:frame[159], sweep:frame[36], dodged:frame[37], heads, splashes}
  })()`)
}
const key=(code,down,modifiers=0)=>command("Input.dispatchKeyEvent",{type:down?"keyDown":"keyUp",code,key:code,modifiers})
const mouse=(type,button,buttons,x=220,y=280)=>command("Input.dispatchMouseEvent",{type,button,buttons,x,y,clickCount:1})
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
  while(!await evaluate(`document.querySelector('canvas')?.width===${width} && !!document.querySelector('canvas')?.dataset.renderer`)) {
    if(errors.length||Date.now()>timeout)throw Error(errors.join("\n")||"Canvas not rendered")
    await frames(1)
  }
}
// Exercise the real Web Audio queue with no route to a sound device.
async function offlineAudio(samples) {
  await evaluate(`(()=>{
    const graph=window.testSound=new OfflineAudioContext(2,${samples},24000)
    class Speakerless {
      start=window.testNow
      destination=graph.destination
      get currentTime(){return (window.testNow-this.start)/1000}
      async resume(){this.state="running"}
      async suspend(){this.state="suspended"}
      async close(){this.state="closed"}
      createBuffer(...args){return graph.createBuffer(...args)}
      createBufferSource(){return graph.createBufferSource()}
    }
    Object.defineProperty(window,"AudioContext",{value:Speakerless,configurable:true})
  })()`)
}
async function audioLevels(windows) {
  return evaluate(`(async()=>{
    const pcm=await testSound.startRendering()
    return [0,1].map(ear=>${JSON.stringify(windows)}.map(([from,to])=>{
      const channel=pcm.getChannelData(ear).subarray(from,to)
      return Math.sqrt(channel.reduce((a,b)=>a+b*b,0)/channel.length)
    }))
  })()`)
}
// Run the unmodified offline game inside the file viewer's sandbox. Input
// goes to the outer page. Read the actual camera from the child renderer.
async function openEmbedded(clock) {
  // Release the previous game before resizing. Resizing a live
  // software-rendered canvas can stall the next iframe's attachment.
  await command("Page.navigate",{url:"about:blank"})
  embedded=undefined
  const host=resolve(profile,"embedded.html")
  await writeFile(host,`<!doctype html><style>body{margin:0}iframe{display:block;width:100vw;height:100vh;border:0}</style>
    <iframe sandbox="allow-scripts allow-forms allow-popups allow-downloads" src="../Rain-Spire.html#mute"></iframe>`)
  await command("Emulation.setDeviceMetricsOverride",{width:520,height:340,deviceScaleFactor:1,mobile:false})
  await command("Target.setAutoAttach",{autoAttach:true,waitForDebuggerOnStart:true,flatten:true})
  await command("Page.navigate",{url:pathToFileURL(host).href})
  const timeout=Date.now()+(hardware?10000:60000)
  while(!embedded && Date.now()<timeout)await new Promise(r=>setTimeout(r,25))
  assert.ok(embedded,"The sandboxed game frame did not load")
  await command("Page.enable",{},embedded)
  await command("Page.addScriptToEvaluateOnNewDocument",{...clock,runImmediately:true},embedded)
  await command("Runtime.runIfWaitingForDebugger",{},embedded)
  await waitForCanvas(520)
  assert.equal(await evaluate("window.testNow"),1000)
}
async function checkEmbeddedLook(clock) {
  await openEmbedded(clock)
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
  // Unmute 264 ms into the flight. The first strike is on the left,
  // 1.036 s later, with another short delay for propagation and buffering.
  await offlineAudio(36000)
  await key("KeyM",true);await key("KeyM",false)
  await frames(45,1000/30)
  await key("KeyM",true);await key("KeyM",false)
  const cabin=await audioLevels([[2400,16800],[27960,34080]])
  assert.ok(cabin[0][0]>.02 && cabin[1][0]>.02 && cabin[0][1]>cabin[0][0]*2 &&
            cabin[0][1]>cabin[1][1]*1.2,JSON.stringify(cabin))
  console.log("The embedded transport unmuted and rendered its engine and first impact on the left")
  await frames(44,133.334)
  await offlineAudio(57600)
  await key("KeyM",true);await key("KeyM",false)
  await frames(72,1000/30)
  await key("KeyM",true);await key("KeyM",false)
  // Correlate with the rising horn through real mixing, scheduling and
  // limiting. Look for its four onsets and silence after the green light.
  const calls=await evaluate(`(async()=>{
    const pcm=await testSound.startRendering()
    const n=3600, x=pcm.getChannelData(0)
    const phase=Array.from({length:n},(_,i)=>2*Math.PI*i*(587+i/28)/24000)
    const c=phase.map(Math.cos), s=phase.map(Math.sin)
    function strength(at){
      let re=0, im=0
      for(let i=0;i<n;i++){re+=x[at+i]*c[i];im+=x[at+i]*s[i]}
      return Math.hypot(re,im)*2/n
    }
    let peak=0
    for(let i=4800;i<12000;i+=16)if(strength(i)>strength(peak))peak=i
    return [0,6400,19200,25600,44800].map(dt=>strength(peak+dt))
  })()`)
  assert.ok(calls.slice(0,4).every(v=>v>.032) && calls[4]<.018,JSON.stringify(calls))
  console.log("Web Audio rendered two pairs of rising alarm calls and stopped at hatch release")
  await key("Escape",true)
  await key("Escape",false)
  await frames(2,100)
  assert.equal((await rendered()).state,2)
  await key("Enter",true)
  await key("Enter",false)
  await frames(2)
  assert.equal((await rendered()).aboard,1,"Resume skipped the descent")
  await key("Enter",true)
  await key("Enter",false)
  await frames(2)
  assert.equal((await rendered()).aboard,0,"Could not skip the descent in an embedded frame")
  await key("KeyS",true)
  await frames(8,133.334)
  await key("KeyS",false)
  const inside=await rendered()
  assert.ok(inside.deck===7 && inside.z>63 && inside.eye>1.4 && inside.aircraft[6].gate===1)
  assert.equal(inside.bores[6].length,5)
  assert.equal(inside.aircraft[6].team.filter(p=>p[3]===4).length,2)
  await snapshot("reboard")
  console.log("Backed up the ramp onto the raised deck after skipping the descent")
  console.log("Sandboxed mouse look, edge turning and pause passed without pointer lock")
}
async function checkEmbeddedDrill(clock) {
  await openEmbedded(clock)
  // The iframe has no keyboard focus until the player clicks. Start
  // with the actual button, then leave the mouse still for the duel.
  const press=(type,button,buttons)=>mouse(type,button,buttons,149,205)
  async function clickDrill() {
    await move(149,205)
    await frames(2)
    assert.equal(await evaluate('document.querySelector("canvas").style.cursor'),"pointer")
    await press("mousePressed","left",1)
    await press("mouseReleased","left",0)
    await frames(2)
    const drill=await rendered()
    assert.ok(drill.state===1 && !drill.locked && !drill.aboard && drill.calm===1 && drill.squad===6 && drill.hp===100)
  }
  await clickDrill()
  const rally=await rendered()
  assert.ok(Math.abs(rally.z-rally.leader[2]-520)<.1)
  await key("KeyW",true);await key("ShiftLeft",true)
  await frames(688,133.334)
  await key("ShiftLeft",false)
  const wind=await rendered()
  assert.ok(wind.counter>0 && wind.counter<44 && wind.hp===100)
  await press("mousePressed","right",2)
  // Leave the block up for a second after the spark, then press through.
  await frames(12,133.334)
  const block=await rendered()
  assert.ok(block.parry===1 && block.clash>.9 && block.clash<1.1 && block.hp===100,
            `Parry after ${wind.counter}, clash ${block.clash}, health ${block.hp}`)
  await press("mouseReleased","right",0)
  await press("mousePressed","left",1)
  await frames(13,133.334)
  await press("mouseReleased","left",0)
  await frames(19,133.334)
  await key("KeyW",false)
  const won=await rendered()
  assert.ok(won.state===3 && won.hp===100 && !won.locked)
  await key("ShiftLeft",true,8)
  await key("KeyK",true,8);await key("KeyK",false,8)
  await frames(2)
  const climb=await rendered()
  assert.ok(climb.state===1 && !climb.locked && Math.abs(climb.z-climb.leader[2]-171)<.1,
            "Shift+K should start 171 m from the line, got "+(climb.z-climb.leader[2]))
  assert.deepEqual(rally.leader,climb.leader)
  await key("KeyW",true,8);await frames(10,100)
  await key("ShiftLeft",false);await key("KeyW",false)
  const uphill=await rendered()
  assert.ok(climb.z-uphill.z>5.5 && climb.z-uphill.z<6.4,"Lost sprint after Shift+K")
  console.log("Blade Drill, full route, parry, victory and Shift+K ridge restart passed without pointer lock")
}
// Observe the exact bytes submitted to the driver. This runs only in the
// test document. The game and its renderer need no debug exports.
function observeWebGPU() {
  const values=new WeakMap(), bindings=[]
  const write=GPUQueue.prototype.writeBuffer
  GPUQueue.prototype.writeBuffer=function(target,offset,data,...range) {
    if ((target.usage&GPUBufferUsage.UNIFORM) ||
        ((target.usage&GPUBufferUsage.VERTEX) && target.size<=2*1024*1024)) {
      if(!values.has(target))values.set(target,new Uint8Array(target.size))
      const bytes=new Uint8Array(data.buffer??data,data.byteOffset??0,data.byteLength)
      const stride=data.BYTES_PER_ELEMENT??1, start=(range[0]??0)*stride
      const end=range[1]===undefined?bytes.length:start+range[1]*stride
      values.get(target).set(bytes.subarray(start,end),offset)
    }
    return write.call(this,target,offset,data,...range)
  }
  const bind=GPUDevice.prototype.createBindGroup
  GPUDevice.prototype.createBindGroup=function(desc) {
    for(const entry of desc.entries) {
      if(entry.resource.buffer && entry.binding<8)bindings[entry.binding]=entry.resource.buffer
    }
    return bind.call(this,desc)
  }
  window.testBlock=(index,size)=>new Float32Array(values.get(bindings[index]).buffer,0,size*4)
  const proto=GPURenderPassEncoder.prototype
  const set=proto.setVertexBuffer,draw=proto.drawIndexed
  let ranks
  proto.setVertexBuffer=function(slot,buffer,offset=0,...rest) {
    ranks=slot===1 && window.formation ? new Float32Array(values.get(buffer).buffer,offset) : null
    return set.call(this,slot,buffer,offset,...rest)
  }
  proto.drawIndexed=function(count,n,...rest) {
    if(window.formation && ranks)window.formation.push(Array.from({length:n},(_,i)=>ranks[8*i+6]))
    return draw.call(this,count,n,...rest)
  }
}
function observeWebGL() {
  Object.defineProperty(navigator,'gpu',{value:undefined})
  for (const proto of [globalThis.OffscreenCanvas?.prototype,HTMLCanvasElement.prototype]) {
    if (!proto) continue
    const get=proto.getContext
    proto.getContext=function(...args) {
      const ctx=get.apply(this,args)
      if (args[0]==="webgl2" && ctx)window.testGL=ctx
      return ctx
    }
  }
  window.testBlock=(index,size)=>{
    const gl=window.testGL, values=new Float32Array(size*4)
    const old=gl.getParameter(gl.UNIFORM_BUFFER_BINDING)
    gl.bindBuffer(gl.UNIFORM_BUFFER,gl.getIndexedParameter(gl.UNIFORM_BUFFER_BINDING,index))
    gl.getBufferSubData(gl.UNIFORM_BUFFER,0,values)
    gl.bindBuffer(gl.UNIFORM_BUFFER,old)
    return values
  }
}
const backend=webgpu?"webgpu":"webgl2"
async function checkDevice() {
  const actual=await evaluate("document.querySelector('canvas').dataset.renderer")
  assert.equal(actual,backend,JSON.stringify(await evaluate("window.fallbacks")))
  if(!webgpu)assert.equal(await evaluate('window.testGL.getError()'),0)
  assert.deepEqual(errors,[])
}
async function snapshot(name) {
  const {data}=await command("Page.captureScreenshot",{format:"png"})
  await writeFile((webgpu?"build/webgpu-":hardware?"build/gpu-":"build/web-")+name+".png",Buffer.from(data,"base64"))
  console.log("Captured",name)
}
try {
  const {targetId}=await command("Target.createTarget",{url:"about:blank"})
  ;({sessionId}=await command("Target.attachToTarget",{targetId,flatten:true}))
  await command("Page.enable")
  await command("Runtime.enable")
  if(process.argv.includes("--workshop")){
    const {checkWorkshop}=await import("./workshop.mjs")
    await checkWorkshop({command,evaluate,mouse,waitForCanvas,profile,errors})
  }
  // Play a full mission without any audio device. The next deployment will
  // render its scheduled buffers through an offline Web Audio graph.
  const clock={
    source:`
      Object.defineProperty(window,'AudioContext',{value:undefined,configurable:true})
      // Match the native mission take for the pixel tests. The standalone
      // simulation exercises the other fracture patterns separately.
      Math.random=()=>360746/4294967296
      // Keep the public presentation canvas available for pointer lock.
      // Inspect the SDK's real private context only in this test document.
      window.fallbacks=[]
      const report=console.info
      console.info=(...args)=>{window.fallbacks.push(args.join(" ")); report(...args)}
      // Chromium also injects this script in transitional about:blank
      // documents, where secure-context GPU APIs may be absent.
      if (${webgpu} && globalThis.GPUQueue) (${observeWebGPU})()
      else (${observeWebGL})()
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
  await checkDevice()
  assert.equal((await rendered()).state,0)
  assert.equal(await evaluate("typeof AudioContext"),"undefined")
  await checkLook(true)
  const orbit=await rendered()
  assert.ok(orbit.aboard && orbit.altitude>200000 && !orbit.hatch && !orbit.heads.length)
  assert.equal(orbit.ships,0)
  await frames(6,133.334)
  await snapshot("cabin")
  await frames(4,133.334)
  const jolt=await rendered()
  assert.ok(jolt.hit>.47 && jolt.side===-1 && jolt.altitude<orbit.altitude && jolt.aboard)
  await frames(2,133.334)
  await snapshot("strike")
  await frames(46,133.334)
  const beforeBurst=await rendered()
  assert.ok(!beforeBurst.bores[6].length && !beforeBurst.losses && beforeBurst.altitude>15)
  await frames(2,133.334)
  const breach=await rendered()
  assert.ok(breach.bores[6].length===4 && breach.losses===1 && !breach.hatch)
  await snapshot("pierce")
  await frames(2,133.334)
  await snapshot("breach")
  const descent=await rendered()
  assert.ok(descent.altitude>0 && descent.aboard && !descent.hatch && descent.launches>=2 &&
            descent.tick< -216 && descent.splashes.length,JSON.stringify(descent))
  assert.ok(descent.cannonHits===5 && descent.bores[6].length===5 && descent.losses===2)
  assert.ok(descent.deckHoles.every(([x,y,z,age],i)=>
    Math.abs(x)<1.1 && Math.abs(y-.18)<.001 && z>2.4 && z<3.1 && age>0 && age<descent.bores[6][i][3]))
  assert.ok(descent.bores[6].every(([x,y,z,age,dx,dy,dz,part])=>
    Math.abs(x)<1 && y>1.6 && z>4.2 && age>=0 && dy<-.75 && dz<-.55 && part===2))
  await frames(4,133.334)
  await snapshot("smoke")
  const touchdown=await rendered()
  assert.ok(!touchdown.altitude && !touchdown.hatch && touchdown.aboard && touchdown.hp===100)
  assert.ok(touchdown.launches>descent.launches && touchdown.deflections>0)
  await frames(10,133.334)
  const opening=await rendered()
  assert.ok(opening.hatch>.3 && opening.hatch<.7 && !opening.altitude)
  assert.ok(opening.rockets && opening.strikes && opening.deflections>touchdown.deflections && opening.plumes)
  await frames(4,133.334)
  await snapshot("hatch")
  const ramp=await rendered()
  assert.ok(ramp.hatch===1 && ramp.runOut>0 && ramp.z<orbit.z && ramp.aboard)
  assert.equal(ramp.ships,6)
  assert.ok(ramp.aircraft.every(ship=>ship.onboard===8 && !ship.gate &&
    ship.team.every(person=>person[3]===0)))
  await frames(11,133.334)
  const departing=await rendered()
  assert.ok(departing.aboard && departing.tick===-16 && departing.heads.length>=7 && departing.hp===100)
  assert.ok(departing.missiles.some(m=>m.source>=8 && m.phase===1) && departing.strikes>opening.strikes)
  await frames(2,133.334)
  const deployed=await rendered()
  assert.ok(!deployed.aboard && deployed.locked && deployed.z===59 && deployed.hp===100 && deployed.tick===0)
  assert.equal(deployed.hullHeight,104)
  assert.ok(Math.abs(deployed.hullRadius-8.2)<.003 && Math.abs(deployed.fieldRadius-deployed.hullRadius-5)<.001)
  assert.ok(deployed.launches>=departing.launches && deployed.deflections>=departing.deflections && deployed.strikes>=departing.strikes)
  assert.ok(deployed.missiles.some(m=>m.age>.5 && m.source>=8))
  assert.ok(!departing.lost && deployed.lost===1 && deployed.cannonHits===8 &&
            deployed.aircraft[1].damage===1 && deployed.aircraft[1].cause===1)
  assert.equal(deployed.thrown,8)
  assert.ok(deployed.aircraft[1].team.every(person=>person[3]===2 && person[1]>14))
  assert.ok(deployed.aircraft[6].onboard===6 && deployed.aircraft[6].gate===1)
  assert.equal(deployed.bores[1].length,3)
  assert.deepEqual(deployed.bores[6].map(b=>b.slice(0,3)),descent.bores[6].map(b=>b.slice(0,3)))
  assert.deepEqual(deployed.aircraft[6].team.map(person=>person[3]),[4,4,0,0,0,0,0,0])
  // Turn back without advancing time. The world model now contains the
  // same two files of soldiers that stood beside the player in transit.
  await move(1968,468)
  await frames(2)
  await snapshot("manifest")
  await move(220,280)
  await frames(2)
  assert.equal((await rendered()).aimX,deployed.aimX)
  console.log("Five live rounds pierced the descending transport and two soldiers fell before touchdown")
  await key("ShiftLeft",true)
  await key("KeyW",true)
  await frames(2,133.334)
  await snapshot("play")
  const approach=await rendered()
  assert.equal(approach.state,1)
  assert.equal(approach.ships,7)
  // Both shield breakers are active as the squad steps off the ramp.
  for(const [x,y,z,charge,u,v,w,elapsed,power,strain] of approach.breakers) {
    assert.ok(charge>0 && power>0 && strain>0 && elapsed>0)
    assert.ok(z-w>30 && v>y && Math.abs(x)>2)
    const [cx,,cz]=approach.spire
    assert.ok(Math.abs(Math.hypot(u-cx,w-cz)-approach.fieldRadius)<.003)
  }
  assert.ok(approach.missiles.some(m=>m.source===0 && m.phase===2 && m.bounce===0))
  assert.ok(approach.missiles.filter(m=>m.phase===2 && m.bounce<m.age).length>=2)
  assert.ok(approach.missiles.every(m=>m.source!==1 || m.age>approach.aircraft[1].elapsed))
  assert.ok(approach.aircraft[1].parts.every((p,i)=>
    Math.hypot(...p.map((x,k)=>x-deployed.aircraft[1].parts[i][k]))>.25))
  assert.ok(approach.strikes>deployed.strikes && approach.armed===5)
  await frames(4,133.334)
  const shield=await rendered()
  assert.ok(shield.deflections>deployed.deflections && shield.strikes>approach.strikes)
  assert.ok(shield.missiles.some(m=>m.source===0 && m.phase===2 && m.bounce<m.age))
  const inbound=shield.missiles.find(m=>m.source===9 && m.phase===1 && m.age<.4)
  assert.ok(inbound && inbound.speed>75)
  assert.equal(shield.rockets,deployed.rockets+1)
  await frames(2,133.334)
  await snapshot("shield")
  const turn=await rendered()
  const rocket=turn.missiles.find(m=>m.source===9 && m.phase===2)
  assert.ok(rocket && rocket.age<.7 && rocket.bounce<.2 && rocket.thrust>0 && rocket.roll!==0)
  assert.ok(rocket.speed>inbound.speed*.7)
  assert.ok(turn.deflections>=shield.deflections+2)
  await frames(2,133.334)
  const tumbling=(await rendered()).missiles.find(m=>m.source===9 && m.phase===2)
  assert.ok(tumbling && tumbling.roll!==rocket.roll && tumbling.thrust!==rocket.thrust)
  await frames(3,133.334)
  const hits=await rendered()
  assert.ok(hits.offboard===4 && hits.losses===2 && hits.aircraft[6].onboard===2)
  assert.ok(hits.aircraft[6].team.slice(0,2).every(person=>person[3]===4 && person[1]<.9))
  assert.ok(hits.aircraft[6].team.slice(2,6).every(person=>person[2]<59.2 && person[3]===1))
  assert.ok(hits.aircraft[6].team.slice(6).every(person=>person[2]>66 && person[3]===0))
  assert.ok(hits.strikes>shield.strikes && hits.alive && hits.hp===100)
  const diver=hits.missiles.find(m=>m.source===9 && m.phase===3)
  assert.ok(diver && diver.impact<diver.bounce && diver.bounce-diver.impact<.8 &&
            diver.speed>50 && diver.fall>40)
  assert.ok(hits.missiles.some(m=>m.phase===3 && m.bounce>m.age))
  await frames(7,133.334)
  const reflected=await rendered()
  assert.ok(reflected.strikes>=hits.strikes+2 && reflected.alive && reflected.plumes>=4)
  assert.ok(reflected.missiles.some(m=>m.phase===3 && m.impact<m.bounce && m.bounce<m.age))
  assert.ok(reflected.missiles.some(m=>m.source>=8 && m.bounce<m.age))
  assert.ok(reflected.spire[0]>.9 && reflected.spire[1]>10.5 && reflected.spire[2]>.25)
  for(let i=0;i<3;i++)
    assert.ok(Math.abs((reflected.gun[i]-deployed.gun[i])-(reflected.spire[i]-deployed.spire[i]))<.002)
  console.log("The spire and mounts drifted together while ship and infantry rounds bounced off its shield")
  await frames(19,133.334)
  const entering=await rendered()
  assert.equal(entering.fieldHalfWidth,1)
  assert.ok(entering.fieldGap>.75 && entering.fieldGap<entering.fieldHalfWidth)
  await frames(9,133.334)
  const crossing=await rendered()
  assert.ok(crossing.fieldGap<.1 && crossing.tick-entering.tick===72)
  assert.ok(Math.abs((entering.z-crossing.z)-.864)<.002,"Sprint bypassed shield drag")
  assert.ok(crossing.heldBreath && crossing.immersion===1)
  assert.ok(crossing.battleTime-entering.battleTime<.69 && crossing.battleTime>entering.battleTime)
  assert.ok(crossing.transits>entering.transits && entering.transits>deployed.transits)
  await snapshot("crossing")
  await frames(10,133.334)
  const leaving=await rendered()
  assert.ok(leaving.fieldGap>.75 && leaving.fieldGap<leaving.fieldHalfWidth)
  assert.ok(Math.abs((crossing.z-leaving.z)-.960)<.002,"Drag ended before the inner edge")
  await frames(11,133.334)
  await key("KeyW",false)
  await key("ShiftLeft",false)
  const atBase=await rendered()
  assert.ok(Math.abs(atBase.z)<3 && atBase.hp>0 && atBase.hp<100, JSON.stringify(atBase))
  assert.ok(!atBase.heldBreath && !atBase.immersion && atBase.inside===1)
  assert.ok(atBase.cannonHits>=11 && atBase.lost>=2 && atBase.airDents>0)
  assert.equal(atBase.thrown,16)
  assert.ok(atBase.aircraft[2].onboard===2 && atBase.aircraft[3].onboard===2 && atBase.offboard>=16)
  console.log("All seven ships carried troops. Two broke up in flight and the survivors deployed from three ramps")
  console.log("Tracers broke two moving ships apart and the wreckage dug into the mud")
  await move(220,280)
  await key("KeyE",true)
  await frames(6,133.334)
  const placing=await rendered()
  assert.ok(placing.planting>.4 && placing.planting<.7 && !placing.fuse, JSON.stringify(placing))
  await snapshot("plant")
  // Finish the 90-tick plant on the exact arming frame.
  await frames(5,133.334)
  await frames(1,2*1000/60+.001)
  await key("KeyE",false)
  const armedCharge=await rendered()
  assert.equal(armedCharge.fuse,7)
  await snapshot("armed")
  await frames(1,100)
  await key("ShiftLeft",true)
  await key("KeyW",true)
  await frames(16,133.334)
  const returning=await rendered()
  assert.ok(returning.fieldGap<returning.fieldHalfWidth && returning.fuse>4 && returning.heldBreath)
  await frames(20,133.334)
  const escaped=await rendered()
  assert.ok(escaped.z< -15 && escaped.fuse>2 && escaped.alive,JSON.stringify(escaped))
  assert.ok(!escaped.heldBreath && !escaped.immersion && !escaped.inside)
  await snapshot("escape")
  // Open the distance by another 7 m to see the plume vent above
  // the roof. Turn back and sample the flash before the hull ruptures.
  await frames(6,133.334)
  await key("KeyW",false)
  await key("ShiftLeft",false)
  await move(1968,280)
  await frames(9,133.334)
  const toFlash=Math.round((await rendered()).fuse*60)+2
  assert.ok(toFlash>0 && toFlash<=8)
  await frames(1,toFlash*1000/60+.001)
  const flash=await rendered()
  assert.equal(flash.tick-armedCharge.tick,7*60+2)
  await snapshot("ignition")
  assert.ok(flash.transit>flash.age && flash.front>1 && flash.front<10 && flash.alive && !flash.bodies)
  await frames(1,133.334)
  const rising=await rendered()
  assert.ok(rising.front>10 && rising.lifted>0 && rising.lifted<rising.bodies)
  assert.ok(rising.floor<flash.floor && rising.tip<rising.roof && rising.impacts===rising.airDents)
  await frames(1,133.334)
  const finished=await rendered()
  assert.ok(finished.state===1 && !finished.alive && !finished.fuse,JSON.stringify(finished))
  assert.ok(finished.plates>=56 && finished.plates<=74 && finished.bodies===finished.plates+5)
  await frames(6,133.334)
  const crown=await rendered()
  await snapshot("crown")
  assert.ok(crown.tip>crown.roof+24 && crown.front>=crown.tip-.51 && crown.overhead===0)
  await frames(2,133.334)
  const flying=await rendered()
  await snapshot("wreck")
  assert.ok(flying.peak>104 && flying.age>1 && flying.age<2)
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
  // The spinning upper sections can stay above the field for over 8 s.
  await frames(31,133.334)
  const landed=await rendered()
  assert.ok(landed.landed>landed.bodies*.8 && landed.peak<flying.peak,"Missing wreckage contacts "+landed.landed+"/"+landed.bodies)
  assert.ok(landed.dents>=landing.dents && landed.impacts===landed.dents)
  await key("KeyV",true);await key("KeyV",false)
  await frames(1,17)
  assert.equal((await rendered()).overhead,1)
  console.log("Crossed the field, planted with E, escaped and watched",flying.bodies,"bodies fall")
  await key("KeyV",true);await key("KeyV",false)
  await frames(20,133.334)
  const quiet=await rendered()
  assert.equal(quiet.state,1)
  const rangeToLeader=p=>Math.hypot(p.leader[0]-p.x,p.leader[2]-p.z)
  assert.ok(quiet.calm===1 && quiet.squad===6 && quiet.guards===3125 && !quiet.engagement)
  assert.ok(Math.abs(rangeToLeader(quiet)-520)<.1 && quiet.visibility>.3 && !quiet.contacts)
  assert.ok(quiet.knife===1 && quiet.drawn===quiet.squad && !quiet.ads, "Arrived with rifles out")
  await snapshot("rally")
  await frames(26,133.334)
  const stand=await rendered()
  assert.ok(!stand.engagement && !stand.contacts,"The encounter advanced while we were standing still")
  assert.deepEqual(stand.leader,quiet.leader)
  assert.deepEqual(stand.rank,quiet.rank)
  const lane=(pose,j)=>{
    const [x,,z]=pose.files[j],dx=x-stand.x,dz=z-stand.z
    return [dx*stand.aimX+dz*stand.aimZ,dz*stand.aimX-dx*stand.aimZ]
  }
  assert.ok(lane(stand,0)[0]>2 && lane(stand,1)[0]>1.8 && lane(stand,0)[1]<-1 && lane(stand,1)[1]>1,
            "The two guides should already be ahead on opposite sides")
  await key("KeyW",true)
  await frames(18,133.334)
  const advance=await rendered()
  assert.equal(advance.guards,quiet.guards)
  assert.deepEqual(advance.leader,quiet.leader)
  assert.ok(!advance.engagement && advance.visibility>stand.visibility)
  for(const j of [0,1]){
    const [from,side]=lane(stand,j),[to,end]=lane(advance,j)
    assert.ok(to-from>3 && Math.abs(end-side)<.12,"A guide cut sideways instead of walking up the lane")
    const [x,,z,age]=advance.steps[2*j],[px,,pz,previous]=advance.steps[2*j+1]
    const stride=(x-px)*stand.aimX+(z-pz)*stand.aimZ
    assert.ok(age>=0 && age<.55 && previous-age>.2 && stride>.35 && stride<.93,
              "The guide's last two footfalls should mark distinct steps in the water")
  }
  // The whole route is played with ordinary input on the real browser
  // host. Sample the old terrain boundary, dips, crest and reverse slope.
  const runToRange=async (target,maxFrames)=>{
    let at=await rendered()
    while(rangeToLeader(at)>target && maxFrames>0) {
      const n=Math.min(maxFrames,Math.max(1,Math.floor((rangeToLeader(at)-target)/.835)))
      await frames(n,133.334)
      maxFrames-=n
      at=await rendered()
      assert.deepEqual(at.leader,quiet.leader,"Commander left his station")
      assert.deepEqual(at.rank,quiet.rank,"Waiting ranks moved")
      assert.equal(at.shot,quiet.shot)
    }
    assert.ok(Math.abs(rangeToLeader(at)-target)<1,
              "Stopped at "+rangeToLeader(at)+" m instead of "+target+" m")
    return at
  }
  await key("ShiftLeft",true)
  const rise=await runToRange(390,190)
  const dip=await runToRange(280,160)
  assert.ok(rise.eye>dip.eye+2 && dip.eye>1.5 && !dip.engagement)
  const climb=await runToRange(148,185)
  assert.ok(climb.eye>12 && !climb.engagement)
  await snapshot("climb")
  const shapes=await runToRange(126,40)
  assert.ok(shapes.eye>12 && !shapes.engagement && shapes.visibility>advance.visibility && !shapes.contacts)
  await snapshot("ridge")
  // The wings of the 330 m line extend beyond the camera frustum. Sweep
  // both flanks, checking real GPU submissions and unique IDs per view.
  if (!webgpu) await evaluate(`(()=>{
    const gl=window.testGL
    const draw=gl.drawElementsInstanced
    window.formation=[]
    gl.drawElementsInstanced=function(mode,count,type,offset,n){
      if(this.getVertexAttrib(5,this.VERTEX_ATTRIB_ARRAY_DIVISOR)===1){
        const buffer=this.getVertexAttrib(5,this.VERTEX_ATTRIB_ARRAY_BUFFER_BINDING)
        const old=this.getParameter(this.ARRAY_BUFFER_BINDING)
        this.bindBuffer(this.ARRAY_BUFFER,buffer)
        const data=new Float32Array(8*n)
        const start=this.getVertexAttribOffset(5,this.VERTEX_ATTRIB_ARRAY_POINTER)-16
        this.getBufferSubData(this.ARRAY_BUFFER,start,data)
        this.bindBuffer(this.ARRAY_BUFFER,old)
        window.formation.push(Array.from({length:n},(_,i)=>data[8*i+6]))
      }
      return draw.call(this,mode,count,type,offset,n)
    }
  })()`)
  await key("ShiftLeft",false);await key("KeyW",false)
  const seen=new Set(),standards=new Set()
  for (const dx of [0,-210,210,0]) {
    await move(1968+dx,280)
    await evaluate("window.formation=[]")
    await frames(1,16.667)
    const [battalions,banners]=await evaluate("window.formation.slice(0,2)")
    assert.equal(new Set(battalions).size,battalions.length,"Repeated world IDs in the ranks")
    assert.equal(new Set(banners).size,banners.length,"Repeated standards")
    if (!dx) assert.ok(battalions.length>2500 && battalions.length<3120,"Expected wings outside the view")
    for (const id of battalions) seen.add(id)
    for (const id of banners) standards.add(id)
  }
  await evaluate("delete window.testGL?.drawElementsInstanced; delete window.formation")
  assert.equal(seen.size,3120,"Some companies are missing at the crest")
  assert.ok(standards.size===30 && [...standards].every(id=>seen.has(id)),"Missing field standards or bearers")
  console.log(backend,"submitted",seen.size,"distinct rank soldiers and",standards.size,"standards across the crest")
  await frames(80,133.334)
  const wait=await rendered()
  assert.ok(!wait.contacts && !wait.engagement && !wait.approachTicks && !wait.counter)
  assert.deepEqual(wait.leader,quiet.leader)
  assert.deepEqual(wait.rank,quiet.rank)
  console.log("Crossed the undulating 520 m route and watched the stationary army from the ridge")
  await key("KeyW",true)
  // Block and ready a thrust at range. Neither action should aim or
  // shoot the stowed rifle. Keep advancing without a scripted pause.
  await key("AltLeft",true)
  await frames(2,133.334)
  const earlyBlock=await rendered()
  assert.ok(earlyBlock.parry===1 && !earlyBlock.ads && !earlyBlock.contacts)
  await key("AltLeft",false)
  await frames(2,133.334)
  await key("ControlLeft",true)
  await frames(2,133.334)
  await key("ControlLeft",false)
  const reach=await rendered()
  assert.ok(reach.reach===.5 && !reach.contacts && !reach.thrust && reach.shot===quiet.shot)
  await key("ShiftLeft",true)
  const plain=await runToRange(70,92)
  assert.ok(plain.eye<2.5 && shapes.eye-plain.eye>11 && !plain.engagement)
  await snapshot("plain")
  const line=await runToRange(31,70)
  assert.ok(Math.abs(line.eye-plain.eye)<.55 && !line.engagement)
  await snapshot("mist")
  const atMark=await runToRange(16.3,58)
  await key("ShiftLeft",false)
  assert.ok(!atMark.contacts && atMark.drawn===6 && atMark.approachTicks>0 && atMark.approachTicks<55)
  await frames(19,133.334)
  const figures=await rendered()
  assert.deepEqual(figures.rank,quiet.rank,"A waiting rank moved with the fog")
  assert.deepEqual(figures.leader,shapes.leader,"The commander advanced down the hill")
  for(const q of figures.legs)assert.ok(Math.abs(Math.hypot(...q)-1)<.001,"Invalid leg rotation in WebGL")
  assert.notDeepEqual(figures.legs[0],figures.legs[1],"The guard's knee stayed locked")
  await frames(19,133.334)
  const knives=await rendered()
  assert.ok(knives.knife===1 && knives.approachTicks>300 && !knives.pierced)
  await snapshot("knife")
  // Keep walking. Terrain can change which step brings the sword into reach.
  let close=knives
  for(let i=0;i<60 && close.counter<16;i++){
    await frames(1,133.334)
    close=await rendered()
  }
  await key("KeyW",false)
  assert.deepEqual(close.leader,quiet.leader)
  assert.notDeepEqual(close.legs,shapes.legs,"The guard never took a fighting stance")
  assert.ok(close.counter>0 && close.counter<40,`No wind-up at ${close.approachTicks}, counter ${close.counter}`)
  await key("ControlLeft",true)
  await frames(1,100)
  const windup=await rendered()
  assert.ok(windup.reach>.4 && windup.reach<1 && !windup.thrust && !windup.rebound)
  await key("ControlLeft",false)
  await frames(1,100)
  const fast=await rendered()
  assert.ok(fast.rebound>.6 && !fast.thrust && !fast.pierced,`Missed the quick blade at ${fast.counter}`)
  assert.ok(fast.shot===quiet.shot && fast.contacts && fast.limbs[3]>.1 && fast.limbs[15]<0)
  await snapshot("personal")
  await key("AltLeft",true)
  await frames(6,133.334)
  const defended=await rendered()
  assert.ok(defended.clash<.8 && defended.parry===1 && defended.hp===quiet.hp,
    `Block after ${fast.counter}, clash ${defended.clash}, health ${defended.hp}`)
  await key("AltLeft",false)
  await frames(2,100)
  await key("ControlLeft",true)
  await frames(6,133.334)
  const slow=await rendered()
  assert.ok(slow.thrust>.5 && slow.thrust<1 && slow.state===1 && slow.reach===1 && slow.touch[3]>=0)
  await snapshot("thrust")
  await frames(4,133.334)
  await key("ControlLeft",false)
  await frames(19,133.334)
  const victory=await rendered()
  assert.ok(victory.pierced>=141 && victory.state===3 && victory.hp===quiet.hp)
  assert.ok(victory.flankHits>=2,"The squad never reached the flanking shields")
  console.log("Walked out after the collapse, saw",victory.guards,"guards, drew blades, deflected a quick cut, parried and broke the line alongside the squad")
  await offlineAudio(80400)
  await key("Enter",true)
  await key("Enter",false)
  // Redeploy resets the fixed-step clock. Feed it a zero-time frame before
  // advancing, even if both key events arrived between animation callbacks.
  await frames(2)
  const redeployed=await rendered()
  assert.equal(redeployed.tick,0)
  assert.equal(redeployed.bodies,0)
  assert.equal(redeployed.alive,1)
  for(const field of ["dents","wave","pitch","roll","foot","neck","plumes","transit","front","lifted","overhead",
                      "tip","floor","launches","rockets","deflections","strikes","armed","blocks","shot"])
    assert.equal(redeployed[field],deployed[field],field+" differed after redeployment")
  assert.deepEqual(redeployed.missiles,deployed.missiles)
  assert.deepEqual(redeployed.aircraft,deployed.aircraft)
  // Sample the aircraft and two ground impacts from the same stationary
  // position as native, before the second impact moves out of view.
  await frames(6,1000/30)
  await snapshot("salvo")
  await frames(44,1000/30)
  await snapshot("missiles")
  await frames(9,1000/30)
  // Wait for the first visible contacts. Step right across the incoming
  // stream and watch the same rounds continue down the abandoned route.
  const incoming=await rendered()
  assert.equal(incoming.tick,118)
  assert.ok(!incoming.broken && incoming.spread<.55 && incoming.alignment>.97 && !incoming.pressure,JSON.stringify(incoming))
  assert.ok(incoming.sweep===2 && incoming.hp===100 && incoming.heads.length>=14 &&
            incoming.heads.every(s=>Math.abs(s)===1) && incoming.splashes.length>=1,JSON.stringify(incoming))
  await key("KeyD",true)
  await key("ArrowDown",true)
  // The runner's pose at impact affects when the loose rifle turns
  // through 120 degrees relative to the chest. Sample both the flight
  // and the landing, while the two pieces are still well separated.
  await frames(9,1000/30)
  const tumble=await rendered()
  assert.ok(tumble.broken && tumble.spread>2*incoming.spread && tumble.alignment<incoming.alignment,JSON.stringify(tumble))
  await frames(3,1000/30)
  await key("ArrowDown",false)
  const splash=await rendered()
  assert.equal(splash.tick,142)
  const path=splash.splashes.map(v=>v[1])
  assert.ok(splash.broken && splash.spread>.85 && splash.pressure>.1,JSON.stringify(splash))
  assert.ok(Math.min(tumble.alignment,splash.alignment)<.5,"The detached rifle did not tumble independently")
  assert.ok(splash.sweep===2 && splash.hp===100 && splash.x>1.5 && splash.heads.length>=14 &&
            path.length>=10 && Math.max(...path)-Math.min(...path)>4 &&
            splash.splashes.every(v=>Math.abs(v[0])<.45),JSON.stringify(splash))
  await snapshot("splash")
  await frames(3,1000/30)
  const bounce=await rendered()
  await frames(6,1000/30)
  const shock=await rendered()
  assert.ok(shock.pressure>.7 && shock.hp===100 && shock.tilt<0,JSON.stringify(shock))
  // Distances close as the torso follows the rifle into the trench.
  // Their relative rotation must keep changing after the first bounce.
  assert.ok(bounce.broken && bounce.spread>2*incoming.spread && bounce.spread<splash.spread,JSON.stringify(bounce))
  assert.ok(shock.broken && shock.spread>incoming.spread && shock.spread<bounce.spread &&
            splash.alignment<.7 && Math.abs(shock.alignment-splash.alignment)>.16,JSON.stringify(shock))
  console.log("The tracer broke the suit apart and the nearby burst kicked the view without damage")
  await key("KeyD",false)
  await key("ArrowUp",true)
  await frames(18,1000/30)
  await key("ArrowUp",false)
  const safe=await rendered()
  assert.ok(safe.hp===100 && safe.dodged===1 && safe.x>3 && safe.splashes.some(v=>Math.abs(v[1]-59)<.5),
            JSON.stringify(safe))
  console.log("Stepped clear of the incoming burst at full health while tracers crossed the original position")
  await frames(4,1000/30)
  await key("KeyM",true)
  await key("KeyM",false)
  // At 343 m/s the opening reports already overlap the rain by 0.2 s.
  // Compare 20–100 ms of rain with the first 250–550 ms of the battle.
  const sound=await audioLevels([[480,2400],[6000,13200],[57000,68400],[67920,73080]])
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
  const firing=await rendered()
  assert.equal(firing.ads,1)
  assert.ok(firing.shot===2 && firing.blocks===4 && firing.armed===5 && firing.alive && !firing.fuse,JSON.stringify(firing))
  console.log("Aimed rifle fire stopped at the field and all five cannons stayed online")
  await snapshot("aim")
  await mouse("mouseReleased","left",2)
  await mouse("mouseReleased","right",0)
  await key("Escape",true)
  await key("Escape",false)
  await frames(2,100)
  assert.equal((await rendered()).state,2)
  await snapshot("pause")
  await checkDevice()
  // Start the blade drill from a fresh title screen with real input.
  // Listen to the draw command and footfalls with a silent output
  // device, even though no spire was loaded in the drill.
  await command("Page.navigate",{url:"about:blank"})
  await command("Page.navigate",{url})
  await waitForCanvas(960)
  await frames(2)
  await offlineAudio(360000)
  await key("KeyK",true);await key("KeyK",false)
  await frames(2)
  const drill=await rendered()
  assert.ok(drill.state===1 && !drill.aboard && drill.guards===3125 && !drill.bodies &&
            drill.calm===1 && drill.squad===6 && drill.hp===100)
  assert.ok(Math.abs(rangeToLeader(drill)-520)<.1 && !drill.contacts && drill.knife===1 && drill.drawn===6)
  await snapshot("line")
  await key("KeyW",true)
  await frames(145,1000/30)
  await key("KeyW",false)
  await frames(283,1000/30)
  const ready=await rendered()
  assert.ok(!ready.engagement && !ready.approachTicks && ready.knife===1 && !ready.contacts && !ready.shot)
  assert.ok(rangeToLeader(ready)>500 && rangeToLeader(ready)<510)
  assert.deepEqual(ready.leader,drill.leader,"The guard advanced while the patrol waited at range")
  await key("KeyM",true);await key("KeyM",false)
  const marchMix=await audioLevels([[4000,18800],[48600,100800],[122400,164400],[259200,329000]])
  for(const [command,warning,walk,rest] of marchMix){
    assert.ok(walk>.0004 && command>walk && warning>walk && walk>rest,JSON.stringify(marchMix))
  }
  console.log("K started with blades drawn. Heard both radio cues and footsteps, then a quiet halt")
  await checkEmbeddedLook(clock)
  await checkEmbeddedDrill(clock)
  assert.deepEqual(errors,[])
  console.log("Offline mission passed on",backend)
} finally {
  for (const item of pending.values())clearTimeout(item.timer)
  chrome.kill("SIGTERM")
  const force=setTimeout(()=>chrome.kill("SIGKILL"),4000)
  await closed
  clearTimeout(force)
  // A GPU or network helper can finish a profile write after Chromium exits.
  await rm(profile,{recursive:true,force:true,maxRetries:5,retryDelay:100})
}
