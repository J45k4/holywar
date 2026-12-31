// Shared by the offline workshop and the game packer. All edits to the
// control mesh and the RGBA atlas run through Flexscript's CAD library.
export async function enfeilWorkshop(wasm, source, atlas, body) {
    let api;
    const bytes = (at, length) => new Uint8Array(api.memory.buffer, Number(at), length);
    const decoder = new TextDecoder();
    const host = {
        syscall(number, a, b, c) {
            if (number === 228n) {
                const clock = new DataView(api.memory.buffer, Number(b),16);
                const ns = BigInt(Math.floor(performance.now()*1e6));
                clock.setBigInt64(0, ns/1000000000n, true);
                clock.setBigInt64(8, ns%1000000000n, true);
                return 0n;
            }
            if (number === 1n && a === 2n) {
                console.error(decoder.decode(bytes(b,Number(c))));
                return c;
            }
            if (number === 60n) throw Error('Workshop terminated (' + a + ')');
            return -38n;
        },
        ffi_call() { throw Error('No external CAD calls in the workshop'); }
    };
    api = (await WebAssembly.instantiate(wasm, {flex:host})).instance.exports;
    function call(name,...args) {
        const result = api[name](...args.map(BigInt));
        if (result === 0n) {
            const addr = api.faceError();
            if (!addr) throw Error('Invalid input to '+name);
            const text = bytes(addr,256);
            throw Error(decoder.decode(text.subarray(0,text.indexOf(0))));
        }
        return Number(result);
    }
    if (source.byteLength<8 || !body.byteLength || body.byteLength%24) throw Error('Invalid character data');
    const input = call('__flex_alloc',source.byteLength);
    const model = call('__flex_alloc',body.byteLength);
    bytes(model,body.byteLength).set(body);
    bytes(input,source.byteLength).set(source);
    const header = new DataView(source.buffer,source.byteOffset);
    const n = header.getUint32(0,true), faces = header.getUint32(4,true);
    if (source.byteLength!==8+n*24+faces*6 || atlas.length!==1536*1024*4) throw Error('Invalid portrait data');
    call('faceInit',input+8,n,input+8+24*n,faces,model,body.length/24);
    const pixels = () => bytes(api.facePixels(),atlas.length);
    pixels().set(atlas);
    const reset = () => { call('faceReset'); pixels().set(atlas); };
    const stroke = edit => {
        if (edit[0]===3) call('faceStroke',...edit.slice(1));
        else call('faceBrush',...edit);
    };
    function evaluate(smooth, jaw) {
        const result = call('faceEvaluate',smooth,jaw);
        const info = new DataView(api.memory.buffer,result,24);
        const [start,count,triangles] = [0,8,16].map(k=>Number(info.getBigInt64(k,true)));
        return {count, triangles, vertices:bytes(start,count*24).slice(),
            indices:new Uint16Array(api.memory.buffer,start+count*24,triangles*3).slice()};
    }
    function wind(x,y,z,rain,steps) {
        const out=call('faceWind',x,y,z,rain,steps);
        const words=new Uint32Array(api.memory.buffer,out,512);
        return Float32Array.from({length:256},(_,i)=>words[i*2]);
    }
    function guides() {
        const start=call('faceGuideData');
        const count=Number(new DataView(api.memory.buffer,start,8).getBigInt64(0,true));
        const indices=new Uint16Array(count*8);
        for(let i=0;i<count;i++)for(let k=0;k<4;k++){
            indices.set([i*5+k,i*5+k+1],i*8+2*k);
        }
        return {count,indices,vertices:bytes(start+8,count*5*24).slice()};
    }
    function guideFile() {
        const descriptor=call('faceGuideFile');
        const result=new DataView(api.memory.buffer,descriptor,16);
        return bytes(result.getBigInt64(0,true),Number(result.getBigInt64(8,true))).slice();
    }
    return {reset,stroke,evaluate,pixels,wind,guides,guideFile};
}

// A profile is a compact, versioned edit history. Every number is validated
// before replay. Profiles contain no code, native pointers or file paths.
export const controls = [
    ['jaw', 'Jaw width', -22,22], ['cheeks', 'Cheekbones', -16,16],
    ['nose', 'Nose depth', -11,13], ['spacing', 'Eye spacing', 57,74],
    ['brow', 'Brow lift', -5,8]
];
export const stampLimit=256;
// Both endpoints of the swept brush, including the radius, must be
// inside the same portrait. Coordinates are millionths of the entire atlas.
export function paintTile(edit, legacy=false) {
    const cols=legacy?2:3, size=legacy?627:512;
    const side=(n,count)=>{
        const px=n*(size*count-1)/1000000, cell=Math.floor(px/size);
        return px-edit[5]>=cell*size && px+edit[5]<=(cell+1)*size-1 ? cell : -1;
    };
    const x=side(edit[1],cols),y=side(edit[2],2);
    if(x<0 || y<0 || x!==side(edit[3],cols) || y!==side(edit[4],2))return -1;
    return cols*y+x;
}

// Preserve existing four-person profiles. Transfer paint relative to each
// eye line, in mm, so an old cheek mark stays on the same soldier.
function migrateProfile(data,defaults) {
    const order=[1,0,2,3];
    const old=[[343,260,2.51,2.62],[955,263,2.447,2.54],[333,890,2.51,2.54],[960,890,2.447,2.54]];
    const plates=[[265.5,202,1.733,1.745],[770,189,1.703,1.73],
                  [1283,190,1.718,1.702],[278,724,1.81,1.787]];
    function transfer(e){
        if(e[0]!==3)return e;
        const k=paintTile(e,true), a=old[k], b=plates[order[k]];
        const point=(v,axis)=>Math.round((b[axis]+(v*1253/1e6-a[axis])*b[axis+2]/a[axis+2])*1e6/(axis?1023:1535));
        return [3,point(e[1],0),point(e[2],1),point(e[3],0),point(e[4],1),
                Math.max(1,Math.round(e[5]*b[2]/a[2])),e[6],e[7]];
    }
    const roster=order.map(i=>data.roster[i]).concat(defaults.slice(4));
    return validateProfile({...data,version:2,roster,selected:order[data.selected],
        edits:data.edits.map(stroke=>stroke.map(transfer))});
}
export function validateProfile(data,defaults) {
    const int=(v,lo,hi)=>Number.isInteger(v) && v>=lo && v<=hi;
    const legacy=data?.version===1, size=legacy?4:6;
    if (!data || (!legacy && data.version!==2) || !Array.isArray(data.roster) || data.roster.length!==size ||
        !int(data.selected,0,size-1) || !int(data.jawPose,0,8) || !int(data.subdivide,0,1) ||
        !Array.isArray(data.edits) || data.edits.length>stampLimit) throw Error('Invalid Enfeil profile');
    const roster=data.roster.map(row=>{
        const face=Object.fromEntries(controls.map(([key,name,lo,hi])=>{
            if (!row || !int(row[key],lo,hi)) throw Error('Invalid '+name.toLowerCase());
            return [key,row[key]];
        }));
        // The first version of the editor saved faces without a hair setting.
        const volume=row.volume===undefined ? 80 : row.volume;
        if(!int(volume,0,100))throw Error('Invalid hair volume');
        return {...face,volume};
    });
    let count=0;
    for (const gesture of data.edits) {
        if (!Array.isArray(gesture) || !gesture.length || (count+=gesture.length)>stampLimit)
            throw Error('Invalid stroke history');
        for (const edit of gesture) {
            if (Array.isArray(edit) && edit[0]===gesture[0][0]) {
                if (edit[0]===3 && edit.length===8 && edit.slice(1,5).every(n=>int(n,0,1000000)) &&
                    Math.hypot(edit[1]-edit[3],edit[2]-edit[4])<=60000 &&
                    int(edit[5],1,48) && int(edit[6],0,0xffffffff) && int(edit[7],0,1000) && paintTile(edit,legacy)>=0) continue;
                if (int(edit[0],1,2) && edit.length===6 && edit.slice(1,4).every(n=>int(n,-156000,156000)) &&
                    int(edit[4],1000,60000) && (edit[0]===1 ? int(edit[5],-4000,4000) : int(edit[5],0,1000))) continue;
            }
            throw Error('Invalid brush stamp');
        }
    }
    if(legacy){
        if(!defaults || defaults.length!==6)throw Error('Missing six-person defaults');
        return migrateProfile({...data,roster},defaults);
    }
    return {version:2, roster, selected:data.selected, jawPose:data.jawPose,
        subdivide:data.subdivide, edits:data.edits};
}

export function replay(workshop, profile) {
    const data=validateProfile(profile);
    workshop.reset();
    for (const stroke of data.edits) for (const edit of stroke) workshop.stroke(edit);
    return workshop.evaluate(data.subdivide,data.jawPose);
}

// Skip quantising the mesh if the edits only affect the atlas or uniforms.
// Both the desktop packer and browser download must make the same choice.
export function needsFaceBake(profile) {
    return !!(profile.subdivide || profile.jawPose || profile.edits.some(stroke=>stroke[0][0]!==3));
}

// Re-index only the close facial skin. RIG1 hit boxes, poses, gear, eye
// caps and groom guides survive byte for byte. Shader positions are metres,
// with X/Z reversed from portrait space. Game triangle indices are uint32.
export function bakeMesh(raw,face) {
    const src=new DataView(raw.buffer,raw.byteOffset,raw.byteLength);
    const word=i=>src.getUint32(i,true);
    const n=word(4), count=word(8), indexAt=256+32*n;
    if (word(0)!==0x4853454d || word(12)!==32 || indexAt+4*count!==raw.byteLength || count%3)
        throw Error('Unsupported game mesh');
    const map=new Int32Array(n);
    let others=0, kept=0;
    for(let i=0,p=256;i<n;i++,p+=32){
        map[i]=(raw[p+27]===48 && raw[p+24] && src.getFloat32(p+28,true)===1)?-1:others++;
    }
    for(let p=indexAt;p<raw.length;p+=12){
        const a=map[word(p)], b=map[word(p+4)], c=map[word(p+8)];
        if (a===undefined || b===undefined || c===undefined || (a<0)!==(b<0) || (a<0)!==(c<0))
            throw Error('Mixed face and gear triangle');
        if(a>=0) kept+=3;
    }
    if (others===n || kept===count) throw Error('No facial skin in mesh');
    const newN=others+face.count, newCount=kept+face.indices.length;
    const out=new Uint8Array(256+32*newN+4*newCount);
    out.set(raw.subarray(0,256));
    const dst=new DataView(out.buffer);
    dst.setUint32(4,newN,true);dst.setUint32(8,newCount,true);
    for(let i=0,p=256;i<n;i++,p+=32) if(map[i]>=0) out.set(raw.subarray(p,p+32),256+map[i]*32);
    const f=new DataView(face.vertices.buffer,face.vertices.byteOffset,face.vertices.byteLength);
    for(let i=0,p=256+others*32,q=0;i<face.count;i++,p+=32,q+=24) {
        let length=0;
        for(let k=0;k<3;k++)length+=f.getInt8(q+7+k)**2;
        if(!length)throw Error('Missing face normal');
        for(let k=0;k<3;k++) {
            const sign=k===1?1:-1;
            dst.setFloat32(p+k*4,sign*f.getInt16(q+k*2,true)/32000,true);
            dst.setFloat32(p+12+k*4,sign*f.getInt8(q+7+k)/Math.sqrt(length),true);
            out[p+24+k]=f.getUint8(q+10+k);
        }
        out[p+27]=48;dst.setFloat32(p+28,1,true);
    }
    const indices=new Uint32Array(out.buffer,256+32*newN,newCount);
    let i=0;
    for(let p=indexAt;p<raw.length;p+=4) if(map[word(p)]>=0)indices[i++]=map[word(p)];
    for(const id of face.indices) indices[i++]=others+id;
    return out;
}
