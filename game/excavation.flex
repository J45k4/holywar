// This mission has a single charge. The SDK keeps independent schedules
// for games with multiple craters opening at the same time.
global pitRadius=6200;
global pitDepth=4800;
global pitTicks=0;
global chargePit=0;
fn beginExcavation(x,z){return destruction_excavate(chargePit,battlefield,x,z);}
fn advanceExcavation(elapsed){return destruction_excavate_step(chargePit,elapsed);}
