// Bind the renderer and player footing to the same physical surface.
global wavePixels=0;
global wavePeak=0;
global waveActive=0;
fn waveData(){return wavePixels;}
fn waveVersion(){return destruction_wave_version(battlefield);}
fn waveOn(){return wavePeak>0;}
fn kickGround(x,z,spread,speed){
    let hit=destruction_kick(battlefield,x,z,spread,speed);
    waveActive=destruction_active(battlefield);return hit;
}
fn stepGround(){
    wavePeak=destruction_step_ground(battlefield);
    waveActive=destruction_active(battlefield);return wavePeak;
}
fn groundOffset(x,z){return destruction_offset(battlefield,x,z);}
fn groundVelocity(x,z){return destruction_velocity(battlefield,x,z);}
