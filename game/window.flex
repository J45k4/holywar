// The engine owns the window and presents each frame. Keep the game's
// existing mouse capture, pause handling and SDL audio queue.
global nativeWindow=0;
global outputDevice=0;
global audioUnavailable=0;
global hotkeys=0;
global mouseBits=0;
global fullscreen=0;
global monotonic=0;

fn audioSetup() {
    if !gui__sdl || gui__int("SDL_InitSubSystem",16,0,0,0,0,0)<0 {return 0;}
    let spec=gr_zero(alloc(32),32);
    gui__put32(spec,24000);game_short(spec+4,0x8010);store8(spec+6,2);game_short(spec+8,512);
    outputDevice=gui__call("SDL_OpenAudioDevice",0,0,spec,0,0,0);
    if !outputDevice {return 0;}
    gui__call("SDL_PauseAudioDevice",outputDevice,0,0,0,0,0);
    return 1;
}
fn serviceAudio() {
    if silent || state==TITLE || state==PAUSE {
        if outputDevice {
            gui__call("SDL_CloseAudioDevice",outputDevice,0,0,0,0,0);outputDevice=0;
            gui__call("SDL_QuitSubSystem",16,0,0,0,0,0);
        }
        return 0;
    }
    if !outputDevice && !audioUnavailable {
        if !audioSetup() {audioUnavailable=1;note("Audio unavailable, continuing without sound.\n");}
    }
    if !outputDevice {return 0;}
    let queued=gui__call("SDL_GetQueuedAudioSize",outputDevice,0,0,0,0,0);
    while queued<4096 {
        if gui__int("SDL_QueueAudio",outputDevice,soundBlock(512),2048,0,0,0)<0 {return 0;}
        queued=queued+2048;
    }
    return 1;
}
fn keyBit(key) {
    if key==26 || key==22 || key==4 || key==7 {return game_move_key(key);}
    if key==44 {return 16;}
    if key==225 || key==229 {return 32;}
    if key==224 || key==228 {return 64;}
    if key==226 || key==230 {return 128;}
    if key==21 {return 256;}
    if key==80 {return 512;}
    if key==79 {return 1024;}
    if key==82 {return 2048;}
    if key==81 {return 4096;}
    if key==8 {return PLANT;}
    return 0;
}
fn grabMouse(on) {
    hotkeys=0;mouseBits=0;
    if !gui_relative_mouse(nativeWindow,on) && on {
        note("Relative mouse unavailable. Use arrow keys to turn.\n");
    }
}
fn deploy() {
    if state!=PAUSE {seedWreck(microseconds());}
    beginPlay();grabMouse(1);
    if outputDevice {gui__call("SDL_ClearQueuedAudio",outputDevice,0,0,0,0,0);}
}
fn startDrill(event){
    // Sample Shift at the drill event. A quick release may already be
    // in the same SDL queue, especially on the first frame after focus.
    let ridge=gui_key(nativeWindow,225) || gui_key(nativeWindow,229);
    if gui_event_kind(event)==GUI_KEY_DOWN && (gui_event_modifiers(event)&3) {ridge=1;}
    if ridge {beginRidge();}
    else {beginVanguard();}
    grabMouse(1);
    if ridge {hotkeys=32;}
    if outputDevice {gui__call("SDL_ClearQueuedAudio",outputDevice,0,0,0,0,0);}
}
fn handleEvents(event) {
    while gui_poll(event) {
        let kind=gui_event_kind(event);
        let code=gui_event_code(event);
        if kind==GUI_QUIT || kind==GUI_CLOSE {return 0;}
        if kind==GUI_FOCUS && !code && state==LIVE {togglePause();grabMouse(0);}
        if kind==GUI_KEY_DOWN && !gui_event_repeat(event) {
            if code==GUI_KEY_ESCAPE {
                if state!=LIVE {return 0;}
                togglePause();grabMouse(0);
            }else if code==40 && state!=LIVE {deploy();}
            else if code==40 && aboard {leaveTransport();}
            else if code==14 && state!=LIVE && state!=PAUSE {startDrill(event);}
            else if code==11 {toggleHud();}
            else if code==25 {toggleCraterView();}
            else if code==16 {toggleAudio();}
            else if code==9 {fullscreen=!fullscreen;gui_fullscreen(nativeWindow,fullscreen);}
            else if state==LIVE {hotkeys=hotkeys|keyBit(code);}
        }
        if kind==GUI_KEY_UP {hotkeys=hotkeys&(keyBit(code)^ -1);}
        if kind==GUI_MOUSE_MOVE && state==LIVE {look(gui_event_dx(event),gui_event_dy(event));}
        if kind==GUI_MOUSE_DOWN || kind==GUI_MOUSE_UP {
            let bit=0;
            if gui_event_button(event)==1 {bit=64;}
            if gui_event_button(event)==3 {bit=128;}
            if kind==GUI_MOUSE_DOWN {
                if state==LIVE {mouseBits=mouseBits|bit;}
                else if bit==64 && (state==TITLE || state==PAUSE || age>30) {
                    if drillHit(gui_event_x(event),gui_event_y(event),gui_width(nativeWindow),gui_height(nativeWindow)) {startDrill(event);}
                    else {deploy();}
                }
            }else {mouseBits=mouseBits&(bit^ -1);}
        }
        setInput(hotkeys|mouseBits);
    }
    return 1;
}
fn microseconds(){
    if !monotonic {monotonic=alloc(16);}
    syscall(228,1,monotonic,0,0,0,0);
    return load64(monotonic)*1000000+load64(monotonic+8)/1000;
}
fn interactive() {
    let d=engine_open("Rain Spire - Battle of Enfeil - Wizards & Sand",1440,810,sceneCapacity,ENGINE_AUTO);
    if !initScene(d) {failWith("Failed to start the programmable scene");return 1;}
    nativeWindow=engine_window(d);
    if engine_backend(d)==ENGINE_GL {gui_gl_swap_interval(nativeWindow,1);}
    if !nativeSound() {return 1;}
    let event=alloc(128);let result=0;
    while !result && handleEvents(event) {
        let start=microseconds();let mode=state;
        advance(start);
        if mode==LIVE && state!=LIVE {grabMouse(0);}
        serviceAudio();
        let w=gui_pixel_width(nativeWindow);let h=gui_pixel_height(nativeWindow);
        if w>0 && h>0 {
            if !paint(w,h) {result=2;}
        }
        // Cap uncoupled displays, and avoid busy looping when paused.
        let period=6800;if state==PAUSE || w<=0 || h<=0 {period=30000;}
        let ms=(period-(microseconds()-start))/1000;
        if ms>0 {gui__call("SDL_Delay",ms,0,0,0,0,0);}
    }
    if outputDevice {gui__call("SDL_CloseAudioDevice",outputDevice,0,0,0,0,0);}
    if gui__sdl {gui__call("SDL_QuitSubSystem",16,0,0,0,0,0);}
    grabMouse(0);engine_close(d);gui_quit();
    return result;
}
