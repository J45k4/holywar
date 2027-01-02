import {readFileSync} from "node:fs"
import assert from "node:assert/strict"
import {checkReleases,checkSquad} from "./physics.mjs"
import {checkWreck,checkWreckTerrain} from "./wreck.mjs"
const {instance} = await WebAssembly.instantiate(readFileSync("build/check.wasm"), {
  flex: {syscall(){ throw Error("Unexpected host call in simulation") }}
})
const e = instance.exports
const header = Number(e.spireHeader())
new Uint8Array(e.memory.buffer,header,256).set(readFileSync("assets/spire.mesh").subarray(0,256))
new Uint8Array(e.memory.buffer,Number(e.squadHeader()),256).set(readFileSync("assets/squad.mesh").subarray(0,256))
new Uint8Array(e.memory.buffer,Number(e.breakerHeader()),256).set(readFileSync("assets/breaker.mesh").subarray(0,256))
new Uint8Array(e.memory.buffer,Number(e.landerHeader()),256).set(readFileSync("assets/lander.mesh").subarray(0,256))
// Wasm helpers take word arguments and return zero-extended binary32 bits.
const bits=new DataView(new ArrayBuffer(4))
function f32(x) { bits.setFloat32(0,x,true); return BigInt(bits.getUint32(0,true)) }
for (const [x,y] of [[3,7],[-.125,2.25],[0,-3],[1e-20,1e-20],[4096.25,1.1]]) {
  const a=f32(x), b=f32(y), u=Math.fround(x), v=Math.fround(y)
  assert.equal(e.f32_add(a,b),f32(u+v))
  assert.equal(e.f32_sub(a,b),f32(u-v))
  assert.equal(e.f32_mul(a,b),f32(u*v))
  assert.equal(e.f32_div(a,b),f32(u/v))
  if(x>=0) assert.equal(e.f32_sqrt(a),f32(Math.sqrt(u)))
}
function checkBank(file,check) {
  const bank=readFileSync("assets/"+file+".wav")
  const size=BigInt(bank.length),ptr=e.__flex_alloc(size)
  new Uint8Array(e.memory.buffer,Number(ptr),bank.length).set(bank)
  assert.equal(check(ptr,size),0n,file+" simulation")
  if(file==="ballistics")checkWreckTerrain(e)
}
checkBank("ballistics",e.checkSimulation)
checkBank("spire",e.checkMachine)
checkBank("transport",e.checkTransport)
assert.equal(e.checkAir(),0n,"landing ships and shield ricochets")
checkBank("helmet",e.checkHelmet)
checkBank("blades",e.checkBlades)
checkWreck(e,process.argv.includes("--all"))
checkReleases(e)
if(process.argv.includes("--all"))checkSquad(e)
console.log("WebAssembly simulation passed")
