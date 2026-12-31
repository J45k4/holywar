// Feed real pointer strokes to the offline editor. Check what it writes,
// then actually boot the exported mission in the same private Chromium.
import assert from 'node:assert/strict'
import {access, mkdir, readFile, writeFile} from 'node:fs/promises'
import {resolve} from 'node:path'
import {pathToFileURL} from 'node:url'
import {gunzipSync} from 'node:zlib'
import {needsFaceBake,paintTile,validateProfile} from '../cad/character/adapter.mjs'

export async function checkWorkshop({command,evaluate,mouse,waitForCanvas,profile,errors}){
  const local=file=>pathToFileURL(resolve(file)).href
  const screen=(width,height)=>command('Emulation.setDeviceMetricsOverride',
    {width,height,deviceScaleFactor:1,mobile:false})
  const waitUntil=async (check,message)=>{
    const deadline=Date.now()+25000
    while(!await check()){
      if(errors.length || Date.now()>deadline)throw Error(errors.join('\n')||message)
      await evaluate('new Promise(resolve=>requestAnimationFrame(()=>resolve(true)))')
    }
  }
  async function downloaded(name){
    const path=resolve(profile,name)
    await waitUntil(()=>access(path).then(()=>true,()=>false),'Download failed for '+name)
    return path
  }
  async function open(path){
    const {root}=await command('DOM.getDocument')
    const {nodeId}=await command('DOM.querySelector',{nodeId:root.nodeId,selector:'#file'})
    await command('DOM.setFileInputFiles',{files:[path],nodeId})
    await waitUntil(()=>evaluate('!document.getElementById("file").value'),'Profile load timeout')
  }
  await command('Page.setDownloadBehavior',{behavior:'allow',downloadPath:profile})
  await screen(728,640)
  await command('Page.navigate',{url:local('build/Enfeil-Studio.html')})
  await waitUntil(()=>evaluate("document.body?.dataset.ready==='true'"),'Workshop did not render')
  const [x,y,triangles]=await evaluate(`(()=>{
    const r=model.getBoundingClientRect()
    return [Math.round(r.left+r.width*.56),Math.round(r.top+r.height*.43),face.triangles]
  })()`)
  assert(triangles>7000)
  assert.equal(await evaluate("$('people').children.length"),6)
  const baseRoster=JSON.parse(await readFile('assets/roster.json','utf8'))
  const sample=JSON.parse(await readFile('cad/character/insignia.json','utf8'))
  const migrated=validateProfile(sample,baseRoster)
  assert.equal(migrated.version,2)
  assert.equal(migrated.selected,1)
  assert.equal(migrated.roster[1].jaw,sample.roster[0].jaw)
  assert.deepEqual(migrated.roster.slice(4),baseRoster.slice(4))
  assert.equal(paintTile(migrated.edits[1][0]),1)
  await open(resolve('cad/character/insignia.json'))
  assert.deepEqual(await evaluate('profile'),migrated)
  await evaluate('restore(blank())')
  // Render each full suit both ways. Verify that arms extend beyond the
  // neutral silhouette in the reference stance and stay in the viewport.
  const cuts=await evaluate(`(async()=>{
    const gl=model.getContext('webgl2')
    const data=new Uint8Array(model.width*model.height*4)
    function sample(){
      gl.readPixels(0,0,model.width,model.height,gl.RGBA,gl.UNSIGNED_BYTE,data)
      let x0=model.width,x1=0,y0=model.height,y1=0,colour=0
      for(let p=0;p<data.length;p+=4) if(data[p+3]>127){
        const x=(p>>2)%model.width,y=Math.floor((p>>2)/model.width)
        x0=Math.min(x,x0);x1=Math.max(x,x1);y0=Math.min(y,y0);y1=Math.max(y,y1)
        colour+=data[p]
      }
      return [(x1-x0)/(y1-y0),Math.min(x0,y0,model.width-x1,model.height-y1),colour]
    }
    const result=[]
    for(let i=0;i<6;i++) {
      $('people').children[i].click()
      $('framing').children[3].click()
      const pose=sample()
      if($('sheet').hidden)throw Error('Missing T-pose export')
      // Check the restored view before the next animation frame. A turn
      // can leave the hair moving while the PNG encoder runs.
      const writing=$('sheet').onclick()
      if(sample()[2]!==pose[2]||!view.ok())throw Error('Sheet changed the preview for role '+i)
      await writing
      $('framing').children[2].click()
      $('angles').children[3].click()
      const back=sample()
      result.push([pose,back,$('tools').children[3].disabled])
    }
    center();select(0)
    return result
  })()`)
  const names=['Squad-Leader','Veteran','Recruit','Kesra-Field-Medic','Rukan-Charge-Carrier','Izem-Scout']
  const sheets=resolve('build/Enfeil-Sheets')
  await mkdir(sheets,{recursive:true})
  for(const [i,[pose,back,bald]] of cuts.entries()){
    assert(pose[0]>.91 && back[0]<.53 && pose[1]>0 && back[1]>0, 'Clipped or rigid kit '+i)
    assert.equal(bald,i===4)
    const name='0'+(i+1)+'-'+names[i]+'.png'
    const png=await readFile(await downloaded(name))
    assert.equal(png.toString('ascii',1,4),'PNG')
    assert.deepEqual([png.readUInt32BE(16),png.readUInt32BE(20)],[2880,1000])
    await writeFile(resolve(sheets,name),png)
  }
  assert.equal(new Set(cuts.map(c=>c[1][2])).size,6)
  // Hair controls stay available with the back in view. Verify both
  // longer five-point curves respond to the same gust and freeze control.
  const tails=await evaluate(`(()=>{
    setFraming(1);chooseTool(3);freezeHair(true)
    const before=hair.slice(248)
    impulse=18000;settle(4)
    const result=[framing,tool,hair[251]!==before[3],hair[255]!==before[7]]
    freezeHair(false);center()
    return result
  })()`)
  assert.deepEqual(tails,[1,3,true,true])
  assert(await evaluate('view.ok()'))
  async function stroke(){
    await mouse('mousePressed','left',1,x,y)
    await mouse('mouseMoved','left',1,x+8,y+7)
    await mouse('mouseReleased','left',0,x+8,y+7)
  }
  const vertices=async()=>Buffer.from(await evaluate('Array.from(face.vertices)'))
  const faceBefore=await vertices()
  // Measure the actual silhouette with motion paused. A material change
  // alone cannot make the crown cover more of the transparent background.
  const [flat,fluffy,wet]=await evaluate(`(()=>{
    const gl=model.getContext('webgl2')
    chooseTool(3);freezeHair(true)
    const mask=(volume,wetness)=>{
      editValue(13,wetness)
      const el=$('val14')
      el.value=volume;el.dispatchEvent(new Event('input'))
      const w=model.width,h=Math.floor(model.height*.32)
      const rgba=new Uint8Array(w*h*4)
      gl.readPixels(0,model.height-h,w,h,gl.RGBA,gl.UNSIGNED_BYTE,rgba)
      let total=0
      for(let i=3;i<rgba.length;i+=4) total+=rgba[i]
      return total/255
    }
    const result=[mask(0,0),mask(100,0),mask(100,100)]
    editValue(13,20);editValue(14,79);freezeHair(false)
    return result
  })()`)
  assert(fluffy>wet*1.04 && wet>flat*1.04, 'Hair volume and rain failed to change the silhouette')
  console.log('Crown coverage at minimum volume, full volume and in rain',...[flat,fluffy,wet].map(Math.round))
  // An ordinary slider event updates only the active identity.
  await evaluate(`select(1);const slider=$('val1');slider.value=14;
    slider.dispatchEvent(new Event('input'));editValue(14,68);editValue(6,5);chooseTool(1)`)
  const posed=await vertices()
  assert(!posed.equals(faceBefore))
  await stroke()
  const changed=await vertices()
  assert(!changed.equals(posed))
  assert.equal(await evaluate('profile.edits.length'),1)
  await evaluate("$('undo').click()")
  assert((await vertices()).equals(posed))
  await evaluate("$('redo').click();chooseTool(2)")
  assert((await vertices()).equals(changed))
  await stroke()
  const count=await evaluate("profile.edits.length")
  assert.equal(count,2)
  await evaluate("$('detail').click()")
  assert.equal(await evaluate('face.triangles'),4*triangles)
  assert(await evaluate('view.ok()'))
  await evaluate("$('save').click()")
  const saved=await downloaded('Enfeil-profile.json')
  const data=validateProfile(JSON.parse(await readFile(saved,'utf8')))
  assert.equal(data.selected,1)
  assert.equal(data.version,2)
  assert.equal(data.roster.length,6)
  assert.equal(data.roster[1].cheeks,14)
  assert.deepEqual(data.roster.slice(0,2).map(row=>row.volume),[79,68])
  const legacy=structuredClone(data)
  delete legacy.roster[0].volume
  assert.equal(validateProfile(legacy).roster[0].volume,80)
  legacy.roster[0].volume=101
  assert.throws(()=>validateProfile(legacy),/volume/)
  assert.equal(data.jawPose,5)
  assert.equal(data.edits[1][0][0],3)
  assert.equal(paintTile(data.edits[1][0]),1)
  assert(needsFaceBake(data))
  assert(!needsFaceBake({...data,subdivide:0,jawPose:0,edits:[data.edits[1]]}))
  const overEdge=[3,323000,220000,331000,220000,42,0xffffffff,880]
  assert.throws(()=>validateProfile({...data,edits:[[overEdge]]}),/Invalid/)
  assert.throws(()=>validateProfile({...data,edits:[[data.edits[1][0],data.edits[0][0]]]}),/Invalid/)
  await evaluate('restore(blank())')
  assert((await vertices()).equals(faceBefore))
  await open(saved)
  assert.deepEqual(await evaluate('profile'),data)
  const bad=resolve(profile,'invalid.json')
  await writeFile(bad,JSON.stringify({...data,subdivide:99}))
  await open(bad)
  assert.deepEqual(await evaluate('profile'),data)
  assert.match(await evaluate("$('notice').textContent"),/Invalid/)
  await screen(366,820)
  assert(await evaluate('document.documentElement.scrollWidth<=366'))
  await screen(728,640)
  const before=await evaluate('Array.from(hair)')
  await evaluate("chooseTool(3);$('rate').click();$('gust').click()")
  assert.equal(await evaluate("$('rate').getAttribute('aria-pressed')"),'true')
  await waitUntil(async()=>JSON.stringify(await evaluate('Array.from(hair)'))!==JSON.stringify(before),'No dynamics')
  assert.equal(await evaluate("workshop.guides().count"),52)
  assert(await evaluate("parseFloat($('travel').textContent)>0"))
  // Compare framebuffers in one tick so an intervening gust cannot count
  // as a drawn line. A helmet hides all guide geometry.
  assert(await evaluate(`(()=>{
    const gl=model.getContext('webgl2')
    function frame(){
      const rgba=new Uint8Array(model.width*model.height*4)
      gl.readPixels(0,0,model.width,model.height,gl.RGBA,gl.UNSIGNED_BYTE,rgba)
      return rgba
    }
    const bare=frame()
    $('guides').click()
    const guided=frame()
    $('helmet').click()
    const helmet=frame()
    $('guides').click()
    const off=frame()
    $('helmet').click()
    return guided.some((v,i)=>Math.abs(v-bare[i])>50) && helmet.every((v,i)=>v===off[i]) && view.ok()
  })()`))
  const frozen=await evaluate("$('freeze').click();Array.from(hair)")
  await evaluate("turn(.16,.04);$('pcad').click()")
  const guides=await readFile(await downloaded('Enfeil-guides.pcad'))
  assert.equal(guides.subarray(0,4).toString(),'PCAD')
  assert(guides.length>10000)
  assert.deepEqual(await evaluate('Array.from(hair)'),frozen)
  const stepped=await evaluate("editValue(12,-15);$('rate').click();Array.from(hair)")
  assert.notDeepEqual(stepped,frozen)
  assert(await evaluate('frozen'))
  await evaluate("$('freeze').click();$('rate').click();$('gust').click()")
  await waitUntil(async()=>JSON.stringify(await evaluate('Array.from(hair)'))!==JSON.stringify(stepped),'No movement after resuming')
  await evaluate("$('download').click()")
  const path=await downloaded('Enfeil-custom.html')
  const html=await readFile(path,'utf8')
  const bank=JSON.parse(html.split('\nconst data = ')[1].split('\n')[0])
  const extract=name=>gunzipSync(Buffer.from(bank[name],'base64'))
  assert.deepEqual(JSON.parse(extract('roster.json')),data.roster)
  for(const name of ['squad.mesh','crew.mesh']){
    const base=await readFile('assets/'+name),mesh=extract(name)
    assert.equal(mesh.readUInt32LE(8),base.readUInt32LE(8)+triangles*9)
    assert.deepEqual(mesh.subarray(16,256),base.subarray(16,256))
    assert.equal(mesh.length,256+32*mesh.readUInt32LE(4)+4*mesh.readUInt32LE(8))
  }
  assert(extract('crew-far.mesh').equals(await readFile('assets/crew-far.mesh')))
  const atlas=extract('fremen.rgba'),base=await readFile('assets/fremen.rgba')
  assert.equal(atlas.length,base.length)
  let pixels=0
  for(let i=0;i<atlas.length;i++) if(atlas[i]!==base[i]){
    assert((i>>2)%1536>=512 && (i>>2)%1536<1024 && i<512*1536*4,'Paint bled into another identity')
    pixels++
  }
  assert(pixels>40)
  await command('Page.navigate',{url:local(path)+'#mute'})
  await waitForCanvas(728)
  assert.deepEqual(errors,[])
  await command('Page.navigate',{url:'about:blank'})
  console.log('Sculpted and painted a posed head, replayed the strokes, checked volume, save/load and subdivision, exported frozen PuppyCAD guides, and booted its exported mission')
}
