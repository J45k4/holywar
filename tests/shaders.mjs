// Link the shader pairs produced by Flexscript for the actual battle. This
// checks stage interfaces as well as the game-to-engine resource bindings.
import assert from "node:assert/strict"
import {execFileSync} from "node:child_process"
import {mkdtempSync,readFileSync,readdirSync,rmSync,writeFileSync} from "node:fs"
import {resolve} from "node:path"

const source=readFileSync("flexscript/libs/engine/passes.js")
const {submitPasses}=await import("data:text/javascript;base64,"+source.toString("base64"))
const {instance}=await WebAssembly.instantiate(readFileSync(process.argv[2]),{
  flex:{syscall(){throw Error("Unexpected host call")}}
})
const game=instance.exports
function copy(data) {
  const ptr=game.__flex_alloc(BigInt(data.length))
  new Uint8Array(game.memory.buffer,Number(ptr),data.length).set(data)
  return ptr
}
for(const name of readdirSync("assets").filter(n=>/\.(mesh|rgba|r8|json)$/.test(n))) {
  const path="assets/"+name, bytes=readFileSync(path)
  assert(game.registerAsset(copy(Buffer.from(path+"\0")),copy(bytes),BigInt(bytes.length)))
}
const scene=game.createBattle(960n,540n)
assert(scene)
// Every primary lock has a stationary root and four independently moving
// samples. Verify the actual game mesh, solver and packed WebGL block together.
const guide=game.hairRig(10n)
assert(guide && guide!==game.hairRig(2n))
const sample=(i,k)=>game.stormHairValue(game.strand_particle(guide,BigInt(i),BigInt(k)))
const tips=()=>Array.from({length:52},(_,i)=>sample(i,4))
const rest=tips()
for (let i=0;i<24;i++) game.simulate()
const moved=tips()
assert.notDeepEqual(moved,rest)
for(let i=0;i<52;i++) assert.equal(sample(i,0),0x808080n)
assert(game.updateScene(960n,540n))
const rearPacket=()=>new Float32Array(game.memory.buffer,Number(game.riderPacket(1n)),1020*4)
const rear=rearPacket()
assert.equal(game.riderBytes(1n),BigInt(rear.byteLength))
assert(rear.byteLength<=16384)
const identities=[0,1,2,3,4,5,4,1,2,3,0,5]
const rigs=[]
const drapes=new Map()
identities.forEach((role,i)=>{
  assert.equal(rear[4*(996+i)+2],role)
  assert.equal(rear[4*(996+i)+3],0,'Drawn blade during descent')
  assert.equal(!!game.hairRig(BigInt(i)),role!==4)
  if(role!==4)rigs.push(BigInt(i))
  const drape=game.drapeRig(BigInt(i))
  assert.equal(!!drape,role===0 || role===5)
  if(drape)drapes.set(i,drape)
})
assert.equal(new Set(drapes.values()).size,4)
function activeSlots(){
  const data=rearPacket()
  for(const [slot,drape] of drapes)for(let k=0;k<4;k++){
    assert.equal(data[4*(1008+slot)+k],Number(game.drapeValue(drape,BigInt(k+1))))
  }
  const used=new Set()
  for(let i=0;i<identities.length;i++){
    const offset=data[4*(996+i)]
    if(!offset)continue
    assert(offset>=672 && offset<984 && (offset-672)%52===0 && !used.has(offset))
    used.add(offset)
    const source=game.hairRig(BigInt(i))
    assert(source)
    const tip=game.stormHairValue(game.strand_particle(source,51n,4n))
    assert.equal(data[4*(offset+51)+3],Number(tip))
  }
  return used.size
}
assert.equal(activeSlots(),5)
const leader=rear[4*1006]
assert(leader)
for(let i=0;i<52;i++) assert.equal(rear[4*(leader+i)+3],Number(moved[i]))
const roster=JSON.parse(readFileSync("assets/roster.json","utf8"))
assert.equal(roster.length,6)
roster.forEach(({jaw,cheeks,nose,spacing,brow,volume},i)=>{
  const p=4*(984+i)
  assert.deepEqual([...rear.subarray(p,p+4),rear[p+24]],
      [jaw,cheeks,nose,Math.fround(spacing-65.2),brow])
  assert(Math.abs(rear[p+26]-volume/100)<1e-6)
})
assert.equal(game.fibreCount(600n),7n)
assert.equal(game.fibreCount(2810n),0n)
assert.equal(game.fibreCount(500000n),0n)
// One passenger leaves the ramp before the other. Check the actual wetting
// transition, the pinned roots and the resistance to stretching during hits.
assert.equal(game.hairWetness(10n),0n)
assert(!game.hairRig(4n))
game.beginPlay()
let separated=false, peak=0, stretch=0
// Observe the retained draws too. A working solver can still leave the
// fine hairs attached to an empty seat when its occupant crosses the ramp.
let deckDetail=false, groundDetail=false
let drapePeak=0,drapeStretch=0
function copies(layer){
  const binding=game.ep_binding(scene,game.layer(BigInt(layer)))
  assert(binding)
  return Number(new DataView(game.memory.buffer).getBigInt64(Number(binding)+48,true))
}
// Check retained geometry identity across hands, field, near and distant
// transports, and the player's cabin. Similar silhouettes are insufficient.
function geometry(layer){
  const node=game.en_node(scene,game.layer(BigInt(layer)))
  assert(node)
  const mesh=new DataView(game.memory.buffer).getBigInt64(Number(node)+40,true)
  return Number(game.ep_geometry(game.engine_pass_packet(scene),mesh))
}
const rifle=geometry(37), sleeve=geometry(64), breaker=geometry(65)
for(const id of [60,61,62,63])assert.equal(geometry(id),rifle)
assert.notEqual(sleeve,rifle)
assert.notEqual(breaker,rifle)
assert.equal(copies(60),6)
assert.equal(copies(65),2)
assert.equal(copies(63),copies(32))
const prop=readFileSync("assets/rifle.mesh")
const projector=readFileSync("assets/breaker.mesh")
const mount=offset=>Array.from({length:3},(_,k)=>BigInt(projector.readInt16LE(offset+2*k)))
const support=mount(28), trigger=mount(34)
const elements=prop.readUInt32LE(8)
// Reconstruct each palm from the forearm's bind pose (tools/kit_pose.py).
// Sample both arm chains independently of the IK solver's scratch targets.
const palm=game.__flex_alloc(48n), grip=palm+24n
function checkGrip(suit,j,x,y,z,gx,gy,gz){
  const arm=game.pieceAt(suit,j), rest=game.suitBox(suit,j)
  const weapon=game.pieceAt(suit,12n)
  game.offsetPose(palm,arm,arm+24n,x-game.game_x(rest),y-game.game_y(rest),z-game.game_z(rest))
  game.offsetPose(grip,weapon,weapon+24n,gx,gy,gz)
  assert(game.distance(palm,grip)<10n,`Palm on joint ${j} lost contact with the weapon`)
}
assert.equal(new Set(rigs.map(game.hairRig)).size,10)
// The last two passengers need a further second to saturate after the ramp.
for(let t=0;t<1060;t++){
  game.simulate()
  const deck=rigs.filter(slot=>slot>=6n).map(game.hairWetness)
  if(deck.some(w=>w>0n && w<1000n) && deck.includes(0n))separated=true
  if(t%20===0){
    assert(game.updateScene(960n,540n))
    assert(activeSlots()<=6)
    let visibleInside=0
    for(const slot of [1,2,3,4,5]) {
      const inside=copies(48+slot), outside=copies(54+slot)
      assert(!(inside && outside))
      if(inside)visibleInside++
      if(outside)groundDetail=true
    }
    if(visibleInside>=2)deckDetail=true
    if(game.exteriorVisible()){
      assert.equal(copies(61),copies(10))
      assert.equal(copies(62),copies(13))
    }
  }
  if(t===200){
    const frozen=tips()
    game.togglePause()
    game.simulate()
    assert.deepEqual(tips(),frozen)
    game.beginPlay()
  }
  if(t%5!==0)continue
  for(let i=0n;i<8n;i++){
    const field=game.showWeapon()
    const suit=field?game.trooper(i):game.crewMember(i)
    if(game.down(suit))continue
    if(field && i>=6n){
      checkGrip(suit,10n,24n,1272n,-451n,...support)
      checkGrip(suit,11n,166n,1251n,-302n,...trigger)
    }else{
      checkGrip(suit,10n,24n,1272n,-451n,-32n,-24n,-107n)
      checkGrip(suit,11n,166n,1251n,-302n,23n,-60n,99n)
    }
  }
  for(const g of drapes.values()){
    let prev=game.strand_particle(g,0n,0n)
    assert.equal(game.strand__distance(prev,prev+24n),0n)
    for(let k=1n;k<5n;k++){
      const p=game.strand_particle(g,0n,k)
      const rest=Number(game.strand__distance(prev,p))
      const length=Number(game.strand__distance(prev+24n,p+24n))
      drapePeak=Math.max(drapePeak,Number(game.strand__distance(p,p+24n)))
      drapeStretch=Math.max(drapeStretch,Math.abs(length-rest)/rest)
      prev=p
    }
  }
  for(const slot of rigs){
    const rig=game.hairRig(slot)
    for(let i=0n;i<52n;i++){
      const root=game.strand_particle(rig,i,0n)
      assert.equal(game.stormHairValue(root),0x808080n)
      let prev=root
      for(let k=1n;k<5n;k++){
        const node=game.strand_particle(rig,i,k)
        const len=Number(game.strand__distance(node,prev))
        const moved=Number(game.strand__distance(node+24n,prev+24n))
        peak=Math.max(peak,Number(game.strand__distance(node,node+24n)))
        stretch=Math.max(stretch,Math.abs(moved-len)/len)
        prev=node
      }
    }
  }
}
assert(separated && rigs.every(i=>game.hairWetness(i)===1000n))
assert(deckDetail && groundDetail,'Missing close hair during disembarkation')
assert(peak>4000 && peak<31750 && stretch<.02,'Unstable guide dynamics or clipped displacements')
assert(game.updateScene(960n,540n))
const wet=rearPacket()
for(const i of rigs)assert.equal(wet[4*(996+Number(i))+1],1)
console.log('Ten independent grooms tracked the drop and disembarkation, peak offset',
  (peak/1000).toFixed(1),'mm, max link error',(stretch*100).toFixed(2)+'%')
console.log('Plaits and scarves, peak offset',(drapePeak/1000).toFixed(1),'mm, max link error',
  (drapeStretch*100).toFixed(2)+'%')
assert(drapePeak>10000 && drapePeak<254000 && drapeStretch<.02,'Unstable braid or scarf dynamics')
// The drill starts with six blades in hand. The matching scabbards must
// be empty, without removing handles from other passengers in the scene.
game.resetGame(0n)
assert.equal(game.beginVanguard(),1n)
assert(game.updateScene(960n,540n))
assert.deepEqual([copies(37),copies(64),copies(38)],[0,0,1])
const file=Array.from({length:6},(_,j)=>game.escortSuit(BigInt(j)))
const armed=rearPacket()
assert.equal(new Set(file).size,6)
assert(identities.some((_,i)=>file.includes(game.hairActor(BigInt(i)))))
identities.forEach((_,i)=>{
  const drawn=file.includes(game.hairActor(BigInt(i)))
  assert.equal(armed[4*(996+i)+3],Number(drawn),'Sheathed knife in slot '+i)
})
// Leave the sealed cabin. Both the squad and the spire should cast
// shadows in the same scene that shades the procedural ground.
game.resetRange()
assert.deepEqual(tips(),rest)
assert(scene && game.updateScene(960n,540n))
const work=mkdtempSync(resolve("build/check-shaders-"))
try {
  for (const wgsl of [false,true]) {
    assert(game.engine_browser_attach(scene,wgsl?4n:3n,0n))
    assert(game.engine_browser_plan(scene))
    const device={
      wgsl, programCount:0, surfaces:0, lights:0, skies:0, depth:false, casters:0,
      program(id,vs,fs) {
        ++this.programCount
        if (fs.includes("sw_r4026")) {
          ++this.surfaces
          assert.match(fs,wgsl ? /@binding\(9\)/ : /sw_r4009\b/)
          assert.match(fs,wgsl ? /@binding\(28\)/ : /sw_r4028\b/)
        }
        if(wgsl) {
          assert.match(vs,/@vertex/)
          assert.match(fs,/@fragment/)
        } else {
          const files=[work+"/"+this.programCount+".vert",work+"/"+this.programCount+".frag"]
          writeFileSync(files[0],vs)
          writeFileSync(files[1],fs)
          try {execFileSync("glslangValidator",["-l",...files],{stdio:"pipe"})}
          catch(error) {throw Error(String(error.stdout)+String(error.stderr))}
        }
      },
      props:0, rifleDraws:[], breakerDraws:[],
      mesh(id,format,vertices,indices){
        if(id===rifle){
          ++this.props
          assert(prop.subarray(256).equals(Buffer.concat([vertices,indices])))
        }
        if(id===breaker){
          ++this.props
          assert(projector.subarray(256).equals(Buffer.concat([vertices,indices])))
        }
      },range(){},end(){},
      block(slot,data) {
        if(slot===9) { ++this.lights; assert.equal(data.byteLength,544) }
      },
      image(slot,w,h,channels) {
        if(slot===6)assert.deepEqual([w,h,channels],[1536,1024,4])
        if(slot===8) { ++this.skies; assert.deepEqual([w,h,channels],[512,512,4]) }
      },
      begin(w,h,clear,post,slot,side,refresh) {
        assert.deepEqual([side,refresh],[1536,1])
        this.depth=true
      },
      draw(i,shader,mesh,flags,count,instances) {
        if(this.depth) ++this.casters
        if(mesh===rifle) {
          assert.equal(count,elements)
          this.rifleDraws.push([this.depth,instances])
        }
        if(mesh===breaker) {
          assert.equal(count,projector.readUInt32LE(8))
          this.breakerDraws.push([this.depth,instances])
        }
      },
      scene() { assert(this.depth); this.depth=false }
    }
    submitPasses(game,Number(game.engine_packet(scene)),Number(game.engine_pass_packet(scene)),device)
    assert.equal(device.programCount,25)
    assert.equal(device.surfaces,8)
    assert.deepEqual([device.lights,device.skies,device.depth],[1,1,false])
    assert(device.casters>=2)
    assert.equal(device.props,2)
    assert.deepEqual(device.rifleDraws,[[true,6],[false,6],[false,1]])
    assert.deepEqual(device.breakerDraws,[[true,2],[false,2]])
  }
  console.log("Both backends share one rifle mesh across player and squad, and one shield breaker across both carriers and shadows")
  console.log("Linked 25 WebGL2 shader pairs, checked WebGPU entries and verified lighting and shadow packets")
} finally {
  rmSync(work,{recursive:true,force:true})
  game.engine_close(scene)
}
