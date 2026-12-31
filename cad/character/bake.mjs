// Bake saved edits with the very same CAD Wasm module as the live editor.
import {readFileSync as read, writeFileSync as write, statSync} from 'node:fs';
import {join} from 'node:path';
import {enfeilWorkshop, validateProfile, replay, bakeMesh, needsFaceBake} from './adapter.mjs';

const [folder,profilePath]=process.argv.slice(2);
const tmp=name=>join(folder,name);
if (statSync(profilePath).size>98304) throw Error('Profile is too large');
const profile=validateProfile(JSON.parse(read(profilePath,'utf8')), JSON.parse(read('assets/roster.json','utf8')));
const workshop=await enfeilWorkshop(read(tmp('workshop.wasm')),read(tmp('face.raw')),
    read('assets/fremen.rgba'),read(tmp('body.raw')));
const face=replay(workshop,profile);
for(const name of ['squad.mesh','crew.mesh']) {
    const source=read('assets/'+name);
    write(tmp(name), needsFaceBake(profile) ? bakeMesh(source,face) : source);
}
write(tmp('fremen.rgba'),workshop.pixels());
write(tmp('roster.json'),JSON.stringify(profile.roster));
console.log('Baked',face.count,'facial vertices and',face.triangles,'triangles per close head');
