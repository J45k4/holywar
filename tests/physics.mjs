import assert from "node:assert/strict"

// Independent double-precision checks of the SDK's binary32 rigid bodies.
// Body axes are the three columns of the local-to-world rotation matrix.
const add=(a,b)=>a.map((v,k)=>v+b[k])
const sub=(a,b)=>a.map((v,k)=>v-b[k])
const scale=(a,s)=>a.map(v=>v*s)
const dot=(a,b)=>a.reduce((s,v,k)=>s+v*b[k],0)
const cross=([x,y,z],[u,v,w])=>[y*w-z*v,z*u-x*w,x*v-y*u]
const length=a=>Math.hypot(...a)

export function checkReleases(e) {
  const actor=e.trooper(0n)
  for(const cannon of [0n,1n]){
    e.resetGame(1n)
    e.walkTicks(0n,cannon?125n:10n)
    if(!cannon) {e.pointAt(e.pieceAt(actor,0n)); e.fire()}
    assert.equal(e.down(actor),1n)
    const memory=new DataView(e.memory.buffer)
    const word=p=>memory.getBigInt64(Number(p),true)
    const vector=p=>[0n,8n,16n].map(k=>Number(word(p+k)))
    const floats=p=>[0n,8n,16n].map(k=>memory.getFloat32(Number(p+k),true))
    const world=e.pieceWorld(), hit=vector(actor+56n)
    function measure(j) {
      const body=e.pieceBody(actor,j)
      const position=sub(floats(body+8n),scale(hit,.001))
      const v=floats(body+64n), omega=floats(body+88n)
      const momentum=scale(v,1/memory.getFloat32(Number(body+112n),true))
      const inverse=floats(body+120n)
      const axes=[0n,24n,48n].map(k=>floats(body+256n+k))
      const spin=axes.map((axis,k)=>scale(axis,dot(axis,omega)/inverse[k])).reduce(add)
      return {momentum,angular:add(cross(position,momentum),spin),energy:(dot(v,momentum)+dot(omega,spin))/2}
    }
    // Isolate each connection at the impact pose before any forces from
    // gravity or terrain can change the pair's energy or momentum.
    for(let j=1n;j<14n;j++){
      const parent=e.attachment(j)
      const p=vector(e.pieceAt(actor,j)),q=vector(e.pieceAt(actor,parent))
      const pivot=p.map((v,k)=>{
        const mid=Math.trunc((v+q[k])/2)
        return mid+Math.min(36,Math.max(-36,Math.trunc((hit[k]-mid)/7)))
      })
      const joules=Math.trunc((cannon?215:90)*1450/(1000+Math.floor(length(sub(pivot,hit)))))
      const a=measure(parent), b=measure(j)
      e.separate(world,actor,j,cannon)
      const c=measure(parent), d=measure(j)
      for(const field of ["momentum","angular"])
        assert.ok(length(sub(add(c[field],d[field]),add(a[field],b[field])))<.001,field+" at joint "+j)
      assert.ok(Math.abs((c.energy+d.energy)-(a.energy+b.energy)-joules)<.01,"release energy at joint "+j)
    }
  }
  console.log("Both impact poses conserved linear and angular momentum across all 13 connections")
}

export function checkSquad(e) {
  // Exercise all 168 pieces together, then redeploy to test reuse of the
  // solver arena. Fire through the regular input path once per cooldown.
  const actors=Array.from({length:12},(_,i)=>e.trooper(BigInt(i)))
  const order=[0,5,4,8,7,9,10,11,6,3,2,1]
  function run(){
    e.groundedShot()
    e.clearSalvos()
    const world=e.pieceWorld()
    let peak=0,next=0
    for(let t=1;t<=560;t++){
      let buttons=0n
      if(t%6===0){
        const a=actors[order[next++%order.length]]
        if(!e.down(a)) {e.pointAt(e.pieceAt(a,0n)); buttons=64n}
      }
      e.walkTicks(buttons,1n)
      const data=new DataView(e.memory.buffer)
      const word=p=>data.getBigInt64(Number(p),true)
      const down=actors.filter(a=>e.down(a))
      const active=down.filter(a=>word(a+48n)<24n)
      peak=Math.max(peak,active.length)
      if(down.length===actors.length && !active.length){
        assert.equal(peak,12)
        assert.equal(word(world+8n),169n) // all parts and the ground
        assert.equal(word(world+16n),168n)
        assert.equal(word(world+192n),0n,"physics fault")
        // Check the final poses with the SDK's exhaustive pair scan,
        // independent of the game's sorted bounds and sleep filtering.
        assert.equal(e.ph_collide(world),1n)
        for(let i=0n;i<word(world+24n);i++){
          const c=e.ph_contact(world,i)
          const a=word(c), b=word(c+8n)
          const depth=data.getFloat32(Number(c+64n),true)
          assert.ok(depth<.006,`Parts ${a} and ${b} overlap by ${depth} m at rest`)
        }
        const poses=actors.map(a=>Array.from({length:14},(_,j)=>{
          const p=Number(e.pieceAt(a,BigInt(j)))
          return Array.from(new BigInt64Array(e.memory.buffer,p,7))
        }))
        return {world,poses}
      }
    }
    assert.fail("Squad failed to settle")
  }
  const first=run()
  assert.deepEqual(run(),first)
  console.log("All 168 pieces settled twice with identical poses and reused the physics arena")
}
