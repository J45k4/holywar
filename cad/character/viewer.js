// The page only handles controls, projection and data transfer. The compact
// mesh and stroke log are passed to the same CAD code as the mission baker.
const $=id=>document.getElementById(id);
const model=$('model');
const mission=$('mission').textContent!=='null';
const roles=['Squad leader','Veteran','Recruit','Kesra · Field medic','Rukan · Charge carrier','Izem · Scout'];
let framing=0;
const blank=()=>({version:2,roster:structuredClone(defaults),edits:[],selected:0,jawPose:0,subdivide:0});
let profile=blank(), id=0, param=[], mode=0, tool=0, form=0, helmet=false, zoomed=false;
let yaw=-.19, pitch=.004, blinkFrame=0, messageTimer, held=null, spare=[];
let workshop, view, face, animated=false, windClock=0, timeLeft=0, impulse=0, showGuides=false;
let frozen=false, slow=false;
const fields=[], hair=new Float32Array(256);
const opts=controls.map(([,label,min,max])=>[label,min,max,'mm']);
opts.push(['Eyelids',0,100,'%'],['Jaw hinge',0,8,'°'],['Radius',5,52,'mm'],['Depth',1,32,'mm'],
    ['Strength',5,100,'%'],['Radius',2,45,'px'],['Opacity',5,100,'%'],['Crosswind',-15,15,'m/s'],['Wetness',0,100,'%'],
    ['Volume',0,100,'%']);
const settings=[0,0,0,0,0,0,0,20,12,52,10,80,2,20,80];

function tell(text){
    clearTimeout(messageTimer);
    $('notice').textContent=text;
    messageTimer=setTimeout(()=>$('notice').textContent='',2900);
}
function toggle(group,j){
    Array.from($(group).children).forEach((el,k)=>el.setAttribute('aria-pressed',String(j===k)));
}
function buttons(group,fn){
    Array.from($(group).children).forEach((el,k)=>el.onclick=()=>fn(k));
}
function redraw(){view?.draw();}
function update(i){
    const [,min,max,unit]=opts[i],v=param[i],{slider,label}=fields[i];
    slider.value=v;
    slider.style.setProperty('--to',(v-min)*100/(max-min)+'%');
    const plus=(i<3||i===4||i===12)&&v>0?'+':'';
    label.textContent=plus+(i===8?(v/10).toFixed(1):v)+(['%','°'].includes(unit)?'':' ')+unit;
    slider.setAttribute('aria-valuetext',label.textContent);
}
function select(k){
    cancelAnimationFrame(blinkFrame);
    id=profile.selected=k;
    param=settings.slice();
    controls.forEach(([key],i)=>param[i]=profile.roster[id][key]);
    param[6]=profile.jawPose;
    param[14]=profile.roster[id].volume;
    toggle('people',k);
    $('role').textContent=roles[k];
    if(k===4 && tool===3)chooseTool(0);
    $('tools').children[3].disabled=k===4;
    $('tools').children[3].title=k===4?'Rukan has a shaved head':'Hair motion and volume';
    $('id').textContent='/ 0'+(k+1);
    fields.forEach((f,i)=>update(i));
    redraw();
}
function editValue(i,v){
    if(i===5)cancelAnimationFrame(blinkFrame);
    if(i<5)profile.roster[id][controls[i][0]]=v;
    if(i===14)profile.roster[id].volume=v;
    else if(i>6)settings[i]=v;
    param[i]=v;
    if(i===6){
        const prev=profile.jawPose;
        profile.jawPose=v;
        try{refreshFace();}catch(e){profile.jawPose=param[i]=prev;tell(e.message);}
    }
    update(i);
    if(i===12 || i===13)wakeHair();
    redraw();
}
for(let i=0;i<roles.length;i++){
    const b=document.createElement('button');
    b.setAttribute('aria-label',roles[i]);b.title=roles[i];
    b.style.backgroundImage='url('+sheet+')';
    b.style.setProperty('--x',['3%','50%','97%'][i%3]);
    b.style.setProperty('--y',i>2?'100%':'0%');
    b.onclick=()=>select(i);
    $('people').appendChild(b);
}
opts.forEach(([title,min,max],i)=>{
    const row=document.createElement('label'),slider=document.createElement('input'),label=document.createElement('output');
    slider.type='range';slider.id='val'+i;slider.min=min;slider.max=max;slider.setAttribute('aria-label',title);
    label.setAttribute('for',slider.id);
    row.append(title,label,slider);
    $(i<5?'face':i<7?'expression':i<10?'sculptSliders':i<12?'paintSliders':'weather').appendChild(row);
    fields.push({slider,label,row});
    slider.oninput=()=>editValue(i,Number(slider.value));
});
// Keep the saved setting above the two weather previews.
$('weather').prepend(fields[14].row);
fields[14].row.title='Volume is saved with the selected identity';
fields[12].row.title=fields[13].row.title='Preview only. In the mission, weather follows the soldier.';
for(const [name,color] of [['Ochre','#ebc478'],['Umber','#723424'],['Chalk','#e4dfce'],['Carbon','#252630'],['Indigo','#476594']]){
    const b=document.createElement('button');
    b.setAttribute('aria-label',name);b.title=name;b.style.setProperty('--c',color);
    b.onclick=()=>{$('color').value=color;toggle('swatches',Array.from($('swatches').children).indexOf(b));};
    $('swatches').appendChild(b);
}
$('color').oninput=()=>toggle('swatches',-1);
toggle('swatches',0);
function material(k){mode=k;toggle('material',k);redraw();}
const editing=()=>tool===1||tool===2;
function chooseTool(k){
    if(k===3 && id===4)k=0;
    tool=k;
    if(editing() && framing)setFraming(0);
    toggle('tools',k);
    ['face','sculpt','paint','hair'].forEach((key,i)=>$(key).hidden=i!==k);
    $('history').hidden=!editing();
    model.classList.toggle('edit',editing());
    $('brush').hidden=true;
    document.querySelector('.hint').textContent=editing()?'Shift + drag':'Drag to turn';
    if(k===2||k===3)material(0);
    if(k!==3 && frozen)freezeHair(false);
    if(k===3 && helmet)$('helmet').click();
    if(k===3)wakeHair(18200);
    historyState();redraw();
}
function setForm(k){
    form=k;toggle('forms',k);
    fields[8].row.hidden=k===2;fields[9].row.hidden=k!==2;
}
buttons('tools',chooseTool);
buttons('forms',setForm);
buttons('material',material);
function setFraming(k){
    framing=k;
    zoomed=false;
    $('zoom').setAttribute('aria-pressed',false);
    $('zoom').hidden=k===3;
    $('sheet').hidden=k!==3;
    toggle('framing',k);
    if(k && editing())chooseTool(0);
    if(k===3){yaw=pitch=0;toggle('angles',0);}
    redraw();
}
buttons('framing',setFraming);
buttons('angles',k=>{
    yaw=[0,-.725,-Math.PI/2,Math.PI][k];pitch=0;toggle('angles',k);wakeHair(11500);redraw();
});
function center(){
    yaw=-.19;pitch=.004;zoomed=false;helmet=false;setFraming(0);
    toggle('angles',-1);
    $('zoom').setAttribute('aria-pressed','false');
    $('helmet').setAttribute('aria-pressed','false');
    material(0);
}
$('reset').onclick=()=>{
    profile.roster[id]={...defaults[id]};
    editValue(6,0);center();select(id);
    tell(roles[id]+' reset. Brush strokes are kept.');
};
$('helmet').onclick=()=>{
    helmet=!helmet;
    if(helmet && tool===3)chooseTool(0);
    $('helmet').setAttribute('aria-pressed',helmet);redraw();
};
$('zoom').onclick=()=>{if(framing)setFraming(0);zoomed=!zoomed;$('zoom').setAttribute('aria-pressed',zoomed);redraw();};
$('blink').onclick=()=>{
    cancelAnimationFrame(blinkFrame);
    const t=performance.now();
    function tick(now){
        const k=Math.max(0,(now-t)/400);
        param[5]=Math.round(100*Math.min(1,k*3,Math.max(0,1-k)*1.8));
        update(5);redraw();
        if(k<1)blinkFrame=requestAnimationFrame(tick);
    }
    tick(t);
};
function refreshFace(result){
    face=result || workshop.evaluate(profile.subdivide,profile.jawPose);
    view.mesh(face);
    $('detail').setAttribute('aria-pressed',!!profile.subdivide);
    $('detail').title=face.triangles.toLocaleString('en-US')+' face triangles · toggle Loop subdivision';
}
$('detail').onclick=()=>{
    profile.subdivide^=1;
    try{refreshFace();redraw();tell(face.triangles.toLocaleString('en-US')+' face triangles');}
    catch(e){profile.subdivide^=1;tell(e.message);}
};

// Simulate only while the groom is moving, using 60 Hz ticks independent
// of the preview frame rate. A brief turn starts a damped inertial response.
function settle(ticks){
    const gy=Math.round(-9810*Math.cos(pitch)),gz=Math.round(9810*Math.sin(pitch));
    // A turn decays at the simulation rate even if rendering falls behind.
    while(ticks>0){
        const n=Math.abs(impulse)<.5 ? ticks : 1;
        // Bound the combined gust and turn before integration. Sharp
        // reversals then stay within the 24-bit game displacement format.
        const x=Math.max(-19000,Math.min(19000,Math.round(param[12]*1050+impulse)));
        hair.set(workshop.wind(x,gy,gz,param[13]*10,n));
        impulse*=Math.pow(.79,n);
        ticks-=n;
    }
    if(tool===3){
        let peak=0;
        for(let i=3;i<hair.length && hair[i];i+=4){
            const tip=hair[i];
            peak=Math.max(peak,Math.hypot((tip&255)-128,((tip>>8)&255)-128,(tip>>16)-128)*.25);
        }
        $('travel').textContent=peak.toFixed(1)+' mm';
    }
}
function wakeHair(kick=0){
    if(!view || frozen)return;
    impulse=Math.max(-26000,Math.min(26000,impulse+kick));
    timeLeft=95;
    if(animated)return;
    animated=true;windClock=performance.now();
    const tick=now=>{
        if(frozen){animated=false;return;}
        const period=1000/(slow && tool===3 ? 15 : 60);
        const count=Math.max(0,Math.min(6,Math.floor((now-windClock)/period)));
        if(count>0){
            windClock=Math.max(windClock+count*period,now-period);
            settle(count);redraw();timeLeft-=count;
        }
        if(timeLeft>0)requestAnimationFrame(tick);else animated=false;
    };
    requestAnimationFrame(tick);
}
function freezeHair(value){
    frozen=value;
    $('freeze').setAttribute('aria-pressed',frozen);
    $('freeze').textContent=frozen?'Resume':'Freeze';
    $('freeze').title=frozen?'Resume hair motion':'Pause the guide simulation';
    $('rate').textContent=frozen?'Step':'¼ speed';
    $('rate').title=frozen?'Advance one physics tick':'Toggle quarter-speed playback';
    if(frozen)$('rate').removeAttribute('aria-pressed');
    else $('rate').setAttribute('aria-pressed',slow);
    if(!frozen){windClock=performance.now();wakeHair();}
}
$('freeze').onclick=()=>freezeHair(!frozen);
$('rate').onclick=()=>{
    if(frozen){settle(1);redraw();return;}
    slow=!slow;
    $('rate').setAttribute('aria-pressed',slow);
    windClock=performance.now();
};
$('gust').onclick=()=>{
    if(frozen)freezeHair(false);
    wakeHair(26000);
};
$('pcad').onclick=()=>{
    try{
        saveFile('Enfeil-guides.pcad',workshop.guideFile(),'application/octet-stream');
        tell('Saved the current hair paths as PuppyCAD sweeps.');
    }catch(error){tell(error.message);}
};
$('guides').onclick=()=>{
    showGuides=!showGuides;
    $('guides').setAttribute('aria-pressed',showGuides);
    if(showGuides && helmet)$('helmet').click();
    redraw();
};
function turn(x,y){
    yaw+=x;pitch=Math.max(-.55,Math.min(.55,pitch+y));
    toggle('angles',-1);wakeHair(-x*105000);redraw();
}
model.onkeydown=e=>{
    const a=['ArrowRight','ArrowLeft','ArrowUp','ArrowDown','-','+','Home','='].indexOf(e.key);
    if(a<0)return;
    e.preventDefault();
    if(a===6)center();
    else if(a>3){if(zoomed!==(a!==4))$('zoom').click();}
    else turn([.09,-.09,0,0][a],[0,0,-.055,.055][a]);
};
const stampCount=()=>profile.edits.reduce((n,stroke)=>n+stroke.length,0);
function historyState(){
    $('undo').disabled=!profile.edits.length;$('redo').disabled=!spare.length;
    $('stamps').textContent=profile.edits.length+' stroke'+(profile.edits.length===1?'':'s');
}
function restore(data){
    const next=validateProfile(data,defaults);
    let result;
    try{result=replay(workshop,next);}
    catch(e){replay(workshop,profile);throw e;}
    profile=next;refreshFace(result);view.paint();select(profile.selected);historyState();
}
function historyMove(forward){
    if(held)return;
    const edits=profile.edits.slice(),redo=spare.slice();
    const [from,to]=forward?[redo,edits]:[edits,redo];
    if(!from.length)return;
    to.push(from.pop());
    try{restore({...profile,edits});spare=redo;historyState();}
    catch(e){tell(e.message);}
}
$('undo').onclick=()=>historyMove(false);
$('redo').onclick=()=>historyMove(true);
document.addEventListener('keydown',e=>{
    if((e.ctrlKey||e.metaKey)&&e.key.toLowerCase()==='z'){
        e.preventDefault();historyMove(e.shiftKey);
    }
});

function cursor(e){
    $('brush').hidden=!editing()||e.shiftKey;
    if($('brush').hidden)return;
    const r=model.getBoundingClientRect();
    const scale=r.height/view.area();
    const size=2*(tool===1?param[7]:param[10]/1.73)*scale*1.1;
    Object.assign($('brush').style,{left:e.clientX-r.left+'px',top:e.clientY-r.top+'px',width:size+'px',height:size+'px'});
}
function brush(e){
    const x=e.clientX,y=e.clientY;
    if(held.last && Math.hypot(x-held.x,y-held.y)<(tool===2?2:6))return;
    if(stampCount()>=stampLimit){tell('Stroke limit reached. Undo a stroke to continue.');return;}
    const hit=view.pick(x,y,tool);
    if(!hit){held.last=null;redraw();return;}
    let edit;
    if(tool===1){
        edit=[form===2?2:1,...hit,param[7]*1000,form===2?param[9]*10:param[8]*(form?-100:100)];
    }else{
        const prev=held.last && Math.hypot(hit[0]-held.last[0],hit[1]-held.last[1])<60000 ? held.last : hit;
        edit=[3,...prev,...hit,param[10],parseInt($('color').value.slice(1)+'ff',16),param[11]*10];
        if(paintTile(edit)!==id){held.last=null;tell('Use a smaller brush near this edge.');redraw();return;}
    }
    try{
        workshop.stroke(edit);
        if(tool===1)refreshFace();else view.paint();
        if(!held.stroke){held.stroke=[];profile.edits.push(held.stroke);spare=[];}
        held.stroke.push(edit);
        held.last=hit;held.x=x;held.y=y;historyState();
    }catch(error){
        replay(workshop,profile);tell(error.message);
    }
    redraw();
}
model.onpointerdown=e=>{
    if(!e.isPrimary || e.button!==0 || !view)return;
    model.setPointerCapture(e.pointerId);
    held={pointer:e.pointerId,x:e.clientX,y:e.clientY,draw:editing()&&!e.shiftKey};
    if(held.draw)brush(e);
};
model.onpointermove=e=>{
    if(!view)return;
    cursor(e);
    if(!held||e.pointerId!==held.pointer)return;
    if(held.draw)brush(e);
    else{turn((e.clientX-held.x)*.009,(e.clientY-held.y)*.007);held.x=e.clientX;held.y=e.clientY;}
};
model.onpointerleave=()=>$('brush').hidden=true;
model.onlostpointercapture=()=>{held=null;};

function saveFile(filename,data,type){
    const href=URL.createObjectURL(new Blob([data],{type}));
    const link=document.createElement('a');
    link.download=filename;link.href=href;document.body.append(link);link.click();link.remove();
    setTimeout(()=>URL.revokeObjectURL(href),30000);
}
$('sheet').onclick=async()=>{
    const name='0'+(id+1)+'-'+roles[id].replace(/\b[a-z]/g,c=>c.toUpperCase()).replace(/[ ·]+/g,'-');
    $('sheet').disabled=true;
    try {
        const image=await view.turnaround();
        saveFile(name+'.png',image,'image/png');
    } catch (error) {
        tell(error.message);
    } finally {
        $('sheet').disabled=false;
    }
};
$('save').onclick=()=>{
    saveFile('Enfeil-profile.json',JSON.stringify(validateProfile(profile)),'application/json');
};
$('load').onclick=()=>$('file').click();
$('file').onchange=async e=>{
    const f=e.target.files[0];if(!f)return;
    try{
        if(f.size>98304)throw Error('Profile is too large');
        restore(JSON.parse(await f.text()));
        spare=[];historyState();tell('Profile restored');
    }catch(error){tell(error instanceof SyntaxError?'That file is not a JSON profile.':error.message);}
    finally{e.target.value='';}
};
async function inflate(text,format='deflate'){
    const data=Uint8Array.from(atob(text),c=>c.charCodeAt(0));
    const stream=new Blob([data]).stream().pipeThrough(new DecompressionStream(format));
    return new Uint8Array(await new Response(stream).arrayBuffer());
}
async function gzip(data){
    const stream=new Blob([data]).stream().pipeThrough(new CompressionStream('gzip'));
    const bytes=new Uint8Array(await new Response(stream).arrayBuffer());
    let result='';
    for(let i=0;i<bytes.length;i+=16384)result+=String.fromCharCode(...bytes.subarray(i,i+16384));
    return btoa(result);
}
async function missionHTML(){
    const [head,assets,tail]=JSON.parse($('mission').textContent);
    const data=validateProfile(profile);
    const skin=face, atlas=workshop.pixels().slice();
    assets['roster.json']=await gzip(JSON.stringify(data.roster));
    if(needsFaceBake(data)){
        for(const name of ['squad.mesh','crew.mesh']){
            const before=await inflate(assets[name],'gzip');
            assets[name]=await gzip(bakeMesh(before,skin));
        }
    }
    if(data.edits.some(stroke=>stroke[0][0]===3))assets['fremen.rgba']=await gzip(atlas);
    return head+JSON.stringify(assets)+tail;
}
$('download').hidden=!mission;
$('download').onclick=async()=>{
    const b=$('download'),caption=b.textContent;
    b.disabled=true;b.textContent='Baking uniforms and faces…';
    try{saveFile('Enfeil-custom.html',await missionHTML(),'text/html');}
    catch(e){tell(e.message);}
    finally{b.disabled=false;b.textContent=caption;}
};

// The two GLSL-ES stages come from Flexscript shader sources. Keep the
// rigid kit in its own VAO. Only the editable skin is re-uploaded on sculpt.
function renderer(bytes){
    const gl=model.getContext('webgl2',{alpha:true,antialias:true,preserveDrawingBuffer:true,premultipliedAlpha:true});
    if(!gl)throw Error('The character workshop needs WebGL 2. Open the file in a WebGL-enabled browser.');
    const program=gl.createProgram();
    for(const [kind,name] of [[gl.VERTEX_SHADER,'vs'],[gl.FRAGMENT_SHADER,'fs']]){
        const stage=gl.createShader(kind);
        gl.shaderSource(stage,$(name).textContent);gl.compileShader(stage);
        if(!gl.getShaderParameter(stage,gl.COMPILE_STATUS))throw Error(gl.getShaderInfoLog(stage));
        gl.attachShader(program,stage);
    }
    gl.linkProgram(program);
    if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw Error(gl.getProgramInfoLog(program));
    gl.useProgram(program);
    const attributes=[[3,gl.SHORT,false,0],[1,gl.UNSIGNED_BYTE,false,6],[3,gl.BYTE,true,7],
                      [3,gl.UNSIGNED_BYTE,true,10],[3,gl.BYTE,true,13],[3,gl.BYTE,false,16],[3,gl.BYTE,false,19],[1,gl.UNSIGNED_BYTE,false,22]];
    function geometry(){
        const vao=gl.createVertexArray(),vbo=gl.createBuffer(),ibo=gl.createBuffer();
        gl.bindVertexArray(vao);gl.bindBuffer(gl.ARRAY_BUFFER,vbo);
        attributes.forEach(([size,type,norm,offset],i)=>{
            gl.enableVertexAttribArray(i);gl.vertexAttribPointer(i,size,type,norm,24,offset);
        });
        function upload(vertices,indices,usage=gl.STATIC_DRAW){
            gl.bindVertexArray(vao);
            gl.bindBuffer(gl.ARRAY_BUFFER,vbo);gl.bufferData(gl.ARRAY_BUFFER,vertices,usage);
            gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,ibo);gl.bufferData(gl.ELEMENT_ARRAY_BUFFER,indices,usage);
        }
        function bind(){
            gl.bindVertexArray(vao);gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,ibo);
        }
        return {bind,upload};
    }
    const kit=geometry(),skin=geometry(),lines=gl.createBuffer();
    const guides=geometry(),paths=workshop.guides();
    guides.upload(paths.vertices,paths.indices);
    $('guides').textContent=paths.count+' guides';
    let wireSize=0;
    kit.upload(bytes.subarray(0,info.n*24),bytes.subarray(info.n*24,info.size));
    function mesh({vertices,indices}){
        skin.upload(vertices,indices,gl.DYNAMIC_DRAW);
        wireSize=0;
    }
    function wire(){
        gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,lines);
        if(wireSize)return;
        const ids=face.indices, edges=new Uint16Array(ids.length*2);
        const seen=new Set();
        for(let i=0;i<ids.length;i++){
            const a=ids[i],b=ids[i%3===2?i-2:i+1];
            const key=Math.min(a,b)*65536+Math.max(a,b);
            if(seen.has(key))continue;
            seen.add(key);edges[wireSize++]=a;edges[wireSize++]=b;
        }
        gl.bufferData(gl.ELEMENT_ARRAY_BUFFER,edges.subarray(0,wireSize),gl.DYNAMIC_DRAW);
    }
    const uni=gl.createBuffer(),block=new Float32Array(70*4);
    gl.bindBuffer(gl.UNIFORM_BUFFER,uni);gl.bufferData(gl.UNIFORM_BUFFER,block.byteLength,gl.DYNAMIC_DRAW);
    gl.bindBufferBase(gl.UNIFORM_BUFFER,0,uni);
    gl.uniformBlockBinding(program,gl.getUniformBlockIndex(program,'sw_block0'),0);
    const tex=gl.createTexture();
    gl.activeTexture(gl.TEXTURE0);gl.bindTexture(gl.TEXTURE_2D,tex);
    gl.texStorage2D(gl.TEXTURE_2D,1,gl.RGBA8,1536,1024);
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.LINEAR);
    gl.uniform1i(gl.getUniformLocation(program,'sw_r4001'),0);
    function paint(){
        gl.texSubImage2D(gl.TEXTURE_2D,0,0,0,1536,1024,gl.RGBA,gl.UNSIGNED_BYTE,workshop.pixels());
    }
    gl.enable(gl.DEPTH_TEST);gl.depthFunc(gl.LEQUAL);gl.clearColor(0,0,0,0);gl.disable(gl.DITHER);
    const area=()=>{
        const ratio=model.height/model.width;
        if(framing===3)return Math.max(2250,1960*ratio);
        if(framing===2)return Math.max(2250,960*ratio);
        if(framing===1)return Math.max(1000,784*ratio);
        return (zoomed?285:helmet?475:429)*Math.max(1,(zoomed ? .915 : .79)*ratio);
    };
    function draw(probe=0){
        if(!face)return;
        const factor=Math.min(2,Math.max(1.45,devicePixelRatio));
        const w=Math.round(model.clientWidth*factor),h=Math.round(model.clientHeight*factor);
        if(!w||!h)return;
        if(model.width!==w||model.height!==h){model.width=w;model.height=h;}
        gl.viewport(0,0,w,h);gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT);
        drawView(probe,w,h,yaw,pitch,area());
    }
    // One draw per viewport in the same frame keeps the pose, blinking
    // and wind identical. The PNG is independent of the window and its DPI.
    function turnaround(){
        const w=2880,h=1000;
        // Keep clear space behind the pack in both side views. The
        // viewport centres follow the supplied front/profile/back sheets.
        const views=[[520,1040,0],[1180,400,-Math.PI/2],[1700,400,Math.PI/2],[2360,1040,Math.PI]];
        try {
            model.width=w;model.height=h;
            if(gl.drawingBufferWidth!==w||gl.drawingBufferHeight!==h)throw Error('Insufficient space for a character sheet');
            gl.clearColor(0.73,0.695,0.671,1);
            gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT);
            for(const [centre,width,heading] of views){
                gl.viewport(centre-width/2,0,width,h);
                drawView(0,width,h,heading,0,1952,true);
            }
            return new Promise((resolve,reject)=>model.toBlob(blob=>
                blob?resolve(blob):reject(Error('Could not encode the character sheet'))));
        } finally {
            gl.clearColor(0,0,0,0);
            draw();
        }
    }
    function drawView(probe,w,h,heading,tilt,span,sheet=false){
        block.set([heading,tilt,span*w/h,span,param[0],param[1],param[2],param[3]-65.2,
            param[4],param[5]/100,param[13]/100,id,framing>1?741:framing?235:zoomed?(tool===3?-51:5):helmet?48:14,mode===0?0:1,+helmet,probe]);
        block.set(hair,16);
        block[68*4]=param[14]/100;
        block[68*4+1]=0;
        block[68*4+2]=span/h;
        block.set([framing>1?6350:framing?2200:990,framing===3?0:1.328,0,0],69*4);
        gl.bufferSubData(gl.UNIFORM_BUFFER,0,block);
        kit.bind();
        for(const [name,[start,num]] of Object.entries(info.parts)){
            if((name==='helmet'&&!helmet)||((name==='hair'||name==='tufts')&&(helmet||id===4)))continue;
            if((name==='grip'&&framing===3)||(name==='extended'&&framing!==3))continue;
            gl.drawElements(gl.TRIANGLES,num,gl.UNSIGNED_INT,start*4);
        }
        skin.bind();
        if(mode===2&&!probe){gl.enable(gl.POLYGON_OFFSET_FILL);gl.polygonOffset(1.5,2);}
        gl.drawElements(gl.TRIANGLES,face.indices.length,gl.UNSIGNED_SHORT,0);
        if(mode===2&&!probe){
            gl.disable(gl.POLYGON_OFFSET_FILL);wire();
            block[13]=2;gl.bufferSubData(gl.UNIFORM_BUFFER,0,block);
            gl.enable(gl.BLEND);gl.blendColor(0,0,0,profile.subdivide ? .37 : .56);
            gl.blendFunc(gl.CONSTANT_ALPHA,gl.ONE_MINUS_CONSTANT_ALPHA);
            gl.drawElements(gl.LINES,wireSize,gl.UNSIGNED_SHORT,0);
            gl.disable(gl.BLEND);
        }
        if(!helmet && id!==4 && !probe && mode===0 && (framing<2||sheet)){
            // Thin fibres can cover a fraction of a pixel. Shade them after
            // the opaque locks and face so the tips blend into the scene.
            const [start,num]=info.parts.tufts;
            block[68*4+1]=1;gl.bufferSubData(gl.UNIFORM_BUFFER,0,block);
            kit.bind();gl.enable(gl.BLEND);gl.depthMask(false);
            gl.blendFuncSeparate(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA,gl.ONE,gl.ONE_MINUS_SRC_ALPHA);
            gl.drawElementsInstanced(gl.TRIANGLES,num,gl.UNSIGNED_INT,start*4,zoomed?10:framing?3:7);
            gl.depthMask(true);gl.disable(gl.BLEND);
        }
        if(showGuides && tool===3 && !helmet && !probe && !sheet){
            guides.bind();
            block[13]=3;gl.bufferSubData(gl.UNIFORM_BUFFER,0,block);
            gl.drawElements(gl.LINES,paths.indices.length,gl.UNSIGNED_SHORT,0);
        }
    }
    const pixel=new Uint8Array(4);
    function pick(x,y,kind){
        const r=model.getBoundingClientRect();
        x=Math.floor((x-r.left)*model.width/r.width);
        y=model.height-1-Math.floor((y-r.top)*model.height/r.height);
        if(x<0||x>=model.width||y<0||y>=model.height)return null;
        gl.enable(gl.SCISSOR_TEST);gl.scissor(x,y,1,1);
        draw(kind);gl.readPixels(x,y,1,1,gl.RGBA,gl.UNSIGNED_BYTE,pixel);gl.disable(gl.SCISSOR_TEST);
        if(pixel[3]<250)return null;
        if(kind===1)return [0,1,2].map(i=>Math.round(pixel[i]*310000/255-155000));
        return [pixel[0]+(pixel[2]>>4)/16,pixel[1]+(pixel[2]&15)/16].map(u=>Math.round(u*1000000/255));
    }
    return {draw,turnaround,paint,mesh,pick,area,ok:()=>gl.getError()===gl.NO_ERROR};
}

async function start(){
    // Lay out all controls before the asynchronous asset decode. The
    // embedded editor can then size its frame while WebGL is starting.
    setForm(0);chooseTool(location.hash==='#hair'||document.body.dataset.tool==='hair' ? 3 : 0);select(0);
    setFraming(document.body.dataset.tool==='uniform'?1:0);
    const atlas=new Image();atlas.src=sheet;
    const [bytes,wasm]=await Promise.all([inflate(rawModel),inflate(rawWasm),atlas.decode()]);
    const source=document.createElement('canvas');
    source.width=1536;source.height=1024;
    const context=source.getContext('2d',{willReadFrequently:true});
    context.drawImage(atlas,0,0);
    const rgba=context.getImageData(0,0,1536,1024).data;
    workshop=await enfeilWorkshop(wasm,bytes.subarray(info.size),rgba,bytes.subarray(0,info.n*24));
    view=renderer(bytes);
    settle(30);view.paint();refreshFace();redraw();
    if(!view.ok())throw Error('The character geometry could not be uploaded.');
    new ResizeObserver(redraw).observe(model);
    $('msg').textContent='';
    document.querySelector('main').inert=false;
    document.body.dataset.ready='true';
}
start().catch(e=>{console.error(e);$('msg').textContent=e.message;});
