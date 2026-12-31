import assert from "node:assert/strict"

function reader(e) {
  const view=new DataView(e.memory.buffer)
  const word=p=>Number(view.getBigInt64(Number(p),true))
  const f=p=>view.getFloat32(Number(p),true)
  const vec=(p,read=word)=>[0n,8n,16n].map(k=>read(p+k))
  function face(p,j) {
    const face=e.destruction_face(p,j)
    const start=word(face+24n)
    return Array.from({length:word(face+32n)},(_,k)=>word(e.destruction_index(p,BigInt(start+k))))
  }
  return {word,f,vec,face}
}

// Sample all faces of the settled real mission, independently of the
// grid traversal in the contact generator. A crater can be narrower than
// the distance between two corners of a single plate.
export function checkWreckTerrain(e) {
  const {word,vec,face}=reader(e)
  const n=e.trialRest()
  assert.ok(n>=61n && n<=79n)
  let deepest=0,under=0
  for(let i=0n;i<n;i++){
    const p=e.cell(i)
    const points=Array.from({length:word(p)},(_,k)=>vec(e.wreckPoint(i,BigInt(k))))
    for(let j=0n;j<word(p+8n);j++){
      const vs=face(p,j).map(k=>points[k])
      if(Math.min(...vs.map(v=>v[1]))>700)continue
      const center=[0,1,2].map(k=>vs.reduce((s,v)=>s+v[k],0)/vs.length)
      for(let k=0;k<vs.length;k++){
        const a=vs[k],b=vs[(k+1)%vs.length]
        const steps=v=>Math.max(1,Math.ceil(Math.hypot(...a.map((x,q)=>x-v[q]))/110))
        const cols=steps(b),rows=steps(center)
        for(let l=0;l<=cols;l++)for(let r=0;r<=rows;r++){
          const [x,y,z]=a.map((x,q)=>Math.round((x+(b[q]-x)*l/cols)*(1-r/rows)+center[q]*r/rows))
          if(y>700)continue
          deepest=Math.max(deepest,Number(e.terrainAt(BigInt(x),BigInt(z)))-y)
          under++
        }
      }
    }
  }
  assert.ok(under>10000 && deepest<=20,"Wreck overlaps a rim by "+deepest+" mm")
  console.log(`Sampled ${under} points under ${n} settled bodies, maximum ground overlap ${deepest} mm`)
}

function shape(e,seed) {
  const n=e.trialWreck(seed)
  assert.ok(n>=61n && n<=79n)
  const {word,face,vec,f}=reader(e)
  const volumes=[]
  for(let i=0n;i<n;i++){
    const p=e.cell(i),nv=word(p),nf=word(p+8n)
    const edges=new Map()
    for(let j=0n;j<nf;j++){
      const loop=face(p,j)
      assert.ok(loop.length>=3)
      for(let k=0;k<loop.length;k++){
        const a=loop[k],b=loop[(k+1)%loop.length]
        assert.ok(a>=0 && a<nv && a!==b)
        const key=Math.min(a,b)*nv+Math.max(a,b)
        edges.set(key,(edges.get(key)??0)+1)
      }
    }
    assert.equal(nv-edges.size+nf,2,"open piece "+i)
    assert.ok([...edges.values()].every(x=>x===2),"non-manifold edge on piece "+i)
    // Express the full tensor in the solver's frame. All off-diagonal
    // entries must vanish and the diagonal must match its three moments.
    const body=e.wreckBody(i)
    const [x,y,z]=vec(p+112n),[u,v,w]=vec(p+136n)
    const tensor=[[x,w,v],[w,y,u],[v,u,z]]
    const axes=[0n,24n,48n].map(k=>vec(body+256n+k,f))
    const moments=vec(body+120n,f).map(inv=>1e4*f(body+112n)/inv)
    assert.ok(moments.every(value=>value>0 && Number.isFinite(value)))
    for(let j=0;j<3;j++)for(let k=0;k<3;k++){
      const projection=axes[j].reduce((s,d,r)=>s+d*axes[k].reduce((t,v,q)=>t+v*tensor[r][q],0),0)
      const expected=j===k?Math.max(1,projection):0
      const actual=j===k?moments[j]:projection
      assert.ok(Math.abs(actual-expected)<Math.max(x,y,z)*1e-5,"inertia of piece "+i)
    }
    if(i<n-5n)volumes.push(word(p+96n))
  }
  const ratio=volumes.reduce((a,b)=>a+b)/Number(e.trialVolume())
  assert.ok(Math.abs(1-ratio)<.0002,"fragment volume "+ratio)
  return volumes
}

// Take two real neighbours from the split, isolate them and drive their
// shared faces towards each other. A third piece gives the free-fall
// reference for the external impulse due to gravity and air drag.
function checkMomentum(e){
  const n=e.trialWreck(72941n),w=e.trialWorld()
  e.isolateWreck()
  const {word,vec,f}=reader(e)
  for(let j=1n;j<n-5n;j++)if(e.touchWreck(0n,j))break
  assert.ok(word(w+24n)>0)
  const c=e.ph_contact(w,0n)
  const a=BigInt(word(c)-1),b=BigInt(word(c+8n)-1)
  const normal=vec(c+40n,f)
  const speed=i=>vec(e.wreckBody(i)+64n,f)
  const mass=i=>1/f(e.wreckBody(i)+112n)
  const momentum=()=>speed(a).map((v,k)=>mass(a)*v+mass(b)*speed(b)[k])
  for(let i=0n;i<n;i++){
    const body=e.wreckBody(i)
    if(i!==a && i!==b)e.metreVector(body+8n,120000n+30000n*i,40000n,0n)
    const sign=i===a?1:i===b?-1:0
    e.metreVector(body+64n,...normal.map(v=>BigInt(Math.round(v*sign*3000))))
    e.metreVector(body+88n,0n,0n,0n)
    e.readWreck(i)
    e.cacheWreck(i)
  }
  const initial=momentum(),before=speed(a)
  e.walkTicks(0n,1n)
  const free=speed(n-1n)
  assert.ok(Math.abs(free[1]+9.81/60)<.001 && !free[0] && !free[2])
  assert.ok(Math.hypot(...speed(a).map((v,k)=>v-before[k]-free[k]))>.01,"No impulse exchange")
  const drag=Math.pow(1-1/1024,2)
  const error=momentum().map((p,k)=>(p-drag*initial[k])/(mass(a)+mass(b))-free[k])
  assert.ok(Math.hypot(...error)<1e-4,"Net internal impulse "+error)
  assert.ok(!e.trialHits() && !e.trialFault())
}

// Match the three frames of the mud replay. Verify the terrain itself in
// addition to the splash and the change in reflected light in frames.py.
function checkPlateImpact(e){
  assert.equal(e.watchMud(1n),1n)
  const {word}=reader(e)
  const plate=e.section(60n)
  const bed=()=>e.soilAt(-69073n,-52452n)
  assert.equal(e.sectionMass(60n),24125n)
  e.walkTicks(0n,68n)
  assert.equal(word(plate+64n),-1)
  const before=bed()
  e.walkTicks(0n,27n)
  assert.equal(word(plate+64n),Number(e.mudStart(1n))+74,"Plate first touched the ground outside the take")
  const depth=bed()
  assert.ok(depth<before-1200n,"The plate failed to cut into the wet soil")
  e.walkTicks(0n,130n)
  assert.equal(bed(),depth,"The depression disappeared with the spray")
}

export function checkWreck(e,all){
  const first=shape(e,72941n),world=e.trialWorld()
  shape(e,3453039151n) // Includes a 2.3-litre tetrahedron at the tapered end.
  for(let i=0;i<(all?48:5);i++){
    const seed=BigInt(Math.imul(8924+i,1274126177)>>>0)
    assert.notDeepEqual(shape(e,seed),first)
  }
  assert.deepEqual(shape(e,72941n),first)
  assert.equal(e.trialWorld(),world)
  checkMomentum(e)
  if(all)checkPlateImpact(e)
  console.log("Closed random hulls, repeatable cuts, free fall and momentum transfer passed")
}
