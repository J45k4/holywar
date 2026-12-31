import "engine";
import "scene.flex";

// Keep file data in Wasm memory. The engine can recreate every device
// resource after a canvas reset without fetching or decoding files again.
global fileTable=0;
global fileSize=0;
fn registerAsset(path,data,bytes){
    if !path || !data || bytes<=0 {return 0;}
    let file=alloc(32);store64(file,path);store64(file+8,data);
    store64(file+16,bytes);store64(file+24,fileTable);fileTable=file;
    return 1;
}
fn asset(path){
    let file=fileTable;
    while file {
        let name=load64(file);let i=0;
        while load8(path+i) && load8(path+i)==load8(name+i) {i=i+1;}
        if !load8(path+i) && !load8(name+i) {
            fileSize=load64(file+16);return load64(file+8);
        }
        file=load64(file+24);
    }
    fileSize=0;return 0;
}
fn createBattle(w,h){
    let e=engine_create(w,h,sceneCapacity,ENGINE_AUTO);
    if !initScene(e) {if e {engine_close(e);}return 0;}
    return e;
}
fn main() {return 0;}
