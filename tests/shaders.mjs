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
for(const name of readdirSync("assets").filter(n=>/\.(mesh|rgba|r8)$/.test(n))) {
  const path="assets/"+name, bytes=readFileSync(path)
  assert(game.registerAsset(copy(Buffer.from(path+"\0")),copy(bytes),BigInt(bytes.length)))
}
const scene=game.createBattle(960n,540n)
// Leave the sealed cabin. Both the squad and the spire should cast
// shadows in the same scene that shades the procedural ground.
game.resetRange()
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
      mesh(){},range(){},end(){},
      block(slot,data) {
        if(slot===9) { ++this.lights; assert.equal(data.byteLength,544) }
      },
      image(slot,w,h,channels) {
        if(slot===8) { ++this.skies; assert.deepEqual([w,h,channels],[512,512,4]) }
      },
      begin(w,h,clear,post,slot,side,refresh) {
        assert.deepEqual([side,refresh],[1536,1])
        this.depth=true
      },
      draw() { if(this.depth) ++this.casters },
      scene() { assert(this.depth); this.depth=false }
    }
    submitPasses(game,Number(game.engine_packet(scene)),Number(game.engine_pass_packet(scene)),device)
    assert.equal(device.programCount,25)
    assert.equal(device.surfaces,8)
    assert.deepEqual([device.lights,device.skies,device.depth],[1,1,false])
    assert(device.casters>=2)
  }
  console.log("Linked 25 WebGL2 shader pairs, checked WebGPU entries and verified lighting and shadow packets")
} finally {
  rmSync(work,{recursive:true,force:true})
  game.engine_close(scene)
}
