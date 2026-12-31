// Native file access and audio samples. The scene retains the model and texture data.
global fileSize=0;

fn chars(p) {let i=0;while p && load8(p+i) {i=i+1;}return i;}
fn note(p) {syscall(1,2,p,chars(p),0,0,0);return 0;}
fn failWith(reason) {
    note(reason);
    if gui_error {note("  ");note(gui_error);}
    note("\n");return 0;
}
fn asset(path) {
    let fd=syscall(2,path,0,0,0,0,0);
    if fd<0 {return failWith(path);}
    let n=syscall(8,fd,0,2,0,0,0);
    syscall(8,fd,0,0,0,0,0);
    if n<=0 || n>33554432 {syscall(3,fd,0,0,0,0,0);return failWith(path);}
    let p=alloc(n+1);let k=0;
    while k<n {
        let read=syscall(0,fd,p+k,n-k,0,0,0);
        if read<=0 {syscall(3,fd,0,0,0,0,0);return failWith(path);}
        k=k+read;
    }
    syscall(3,fd,0,0,0,0,0);
    store8(p+n,0);fileSize=n;return p;
}
fn nativeSound() {
    let samples=asset("assets/ballistics.wav");
    if !samples || !initSound(samples,fileSize) {return failWith("Invalid ballistics.wav");}
    let machine=asset("assets/spire.wav");
    if !machine || !initMachine(machine,fileSize) {return failWith("Invalid spire.wav");}
    let comms=asset("assets/helmet.wav");
    if !comms || !initHelmet(comms,fileSize) {return failWith("Invalid helmet.wav");}
    let blades=asset("assets/blades.wav");
    if !blades || !initBlades(blades,fileSize) {return failWith("Invalid blades.wav");}
    let ship=asset("assets/transport.wav");
    if !ship || !initTransport(ship,fileSize) {return failWith("Invalid transport.wav");}
    return 1;
}
