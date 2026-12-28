# Rain Spire

A single-player Flexscript FPS encounter for Wizards & Sand. The machine is an editable PuppyCAD assembly. Its exported solids, joints and hull profile drive the game.

## Play

Run `./run.sh` from this checkout on Linux x86-64, or use `./run.sh --mute` for a silent start. The native game uses SDL2 2.26+, OpenGL 4.5 and a mouse and keyboard. The launcher builds the compiler from the SDK revision in `flexscript.lock` with an installed Flexscript bootstrap compiler. It uses the ignored `flexscript/` checkout and clones it if missing. Set `FLEXSCRIPT_COMPILER` to select another bootstrap executable.

For an offline desktop browser build, open `build/Rain-Spire.html` directly. Rebuild it with `python3 tools/web.py`. The file includes the WebAssembly simulation, meshes, shaders, textures and sound effects. It needs WebGL 2 and gzip decompression support. A GPU is strongly recommended. Append `#mute` to the file URL for a silent start.

For faster WebAssembly physics, the packer uses Binaryen's `wasm-opt` when available. Put it on PATH, set `WASM_OPT` to the executable, or run `npm install --prefix build/wasm-tools --no-audit --no-fund --ignore-scripts binaryen@123.0.0` before packing. This is an optional build step.

**Flash warning** — The planted charge produces a brief, intense white flash.

Click or press **Enter** to deploy. **Only the bomb can destroy the spire.**

Move the mouse to look around without holding a button. A browser tab can lock the pointer. In an embedded viewer that blocks pointer lock, move near an edge to keep turning and back toward the middle to stop. Leaving the game area stops edge turning. **Esc** pauses the game and restores the cursor.

1. Sprint across the mud. When **BURST / STRAFE** appears, look for a line of splashes racing toward you. Step across it with **A** or **D**. Each cannon commits to a line when its burst begins. Five rifle hits on one mount jam it for five seconds. Shots that have already left the barrel keep flying.
2. Walk through the blue curtain. Stop inside the small blue ring directly under the suspended hull, within 3 m of its axis. Hold **E** on the ground for 1.5 seconds. Releasing E, jumping, firing or leaving the ring cancels placement.
3. Get at least **14 m from the bomb** before its five-second fuse expires. The red circle marks the blast radius. The HUD reads **CLEAR** once you are outside it. The machine breaks apart even if you stay behind, but you need to survive to win.

| Input | Action |
| --- | --- |
| W A S D, Shift, Space | Move, sprint, jump |
| Mouse or arrows | Look |
| Left button or Ctrl | Fire |
| Hold right button or Alt | Aim |
| R | Reload, also automatic on empty |
| Hold E | Plant the bomb under the spire |
| V after detonation | Switch between first person and the crater view |
| H, M, F | Toggle HUD, sound, fullscreen |
| Esc | Pause and release the mouse. A second Esc exits the native game |
| Enter or click | Resume or deploy again |

## Dodging a burst

[Watch the same burst twice](view/Strafe.mp4). At the opening position, the third mount sends 35 tracers down an 18 m line. Standing still leaves 46 HP. Stepping right when the first tracer hits the mud leaves 100 HP. All 35 rounds land at identical positions and times in both runs. [Watch the sprint to the spire](view/Dodge.mp4) for three successive dodges.

The guns estimate where you are heading once per pass. The streak, flyby, hit test, ground contact, mud and sound all use that round's flight. A direct hit costs 12 HP. A miss can do 1–6 HP of splash damage inside 1.8 m. A round can hurt you only once.

Within 8.5 m, an impact also kicks the view away from the contact and briefly muffles the sound. You can feel a close burst even when you evade all the damage. The view and hearing recover as the shock decays. Your aim stays under mouse control.

## Destroying the spire

[Watch from 100 metres away](view/Distant.mp4) in one continuous first-person take at 1080p60. The observer dodges a burst and stops about 101.6 m from the planted case. The flash comes three seconds in. The boom reaches the observer 0.296 seconds later, followed by the separate impacts. The camera follows the plume and debris with a fixed field of view.

[Watch two different detonations](view/Detonation.mp4) or [play the full mission recording](view/Rain-Spire.mp4). The explosion starts at the planted case. The pressure front crosses the hover gap, breaks the base first and lifts successive sections of the hull. The [plume bursts through the roof](view/eruption.png) and lights the clouds. A second spray of sparks follows it out of the crown. The blast decides the mission outcome immediately. Falling wreckage cannot take away a win outside the 14 m danger radius.

The same charge opens a [circular hole](view/charge-crater.png) around its actual position over 20 ticks, about a third of a second. On flat ground the opening measures about 11.6 m across at ground level and 4.8 m deep. Mud piles up around the rim. The cut remains in the collision grid while the inner walls cool, steam rises and debris falls into the hole.

Press **V** after detonation to look down into the crater. Press it again to return to the player. The overhead camera fades plates that pass too close to the lens. It leaves the player, sound listener and physics in place. Redeploying clears the crater and restores first person.

Each deployment gets a fresh fracture seed. While the five-second fuse burns, the game prepares **56–74 irregular pieces** in small batches. It builds a convex solid from the exported PuppyCAD profile and slices it with slanted planes. Each cut closes both sides with new surfaces. The same polygons give each piece its visible shape, collision hull, mass distribution and principal axes. The five cannons keep their last aim, use their original meshes and fall with tapered eight-sided colliders. The model uses an effective density for the hollow machine and treats the pieces as rigid after fracture.

Flexscript solves gravity, rotation, contact impulses and friction at 120 Hz. Fast landings use 240 or 480 Hz for the falling piece and any pieces it could touch during the tick. The solver checks corners, edge crossings and terrain under broad faces, so a plate can bridge a crater. Piles sleep together and wake when struck, when the ground underneath changes, or when a strong wave arrives.

Consecutive collision checks start by retesting the last separating face in its current position. For a broad plate, the solver clips each row of ground samples to the plate's footprint and the highest possible support. The remaining samples use the full 20 cm terrain resolution. A face can rest on two banks at once when the contact points are at least 75 cm apart.

For repeatable takes, `wreck` and `wreck2` replay the planting sequence and move the observer 43.5 m from the spire with 72 ticks left on the fuse. Both run at 60 game ticks per second. The first seed gives 67 bodies in total and the second gives 66. The detonation video switches to the overhead camera during the first take. Use `pit` for a still of that crater. The second take and the full mission replay stay in first person.

## Heavy landings

[Watch a 568 kg cannon and a 4,034 kg plate hit the mud](view/Mudfall.mp4). These are two ground-level views of the second detonation. The `mud` and `mud2` replays disable automatic tracking so you can see the camera respond to the ground. In the [plate view](view/mudfall.png), the strike is about 6.1 m away. The centre of the scar stays 1.33 m below its original height after the spray falls.

The solver estimates work absorbed by the soil from the normal impulse and the closing speed at each contact. A hard landing cuts a furrow in the direction of slip, pushes up a rim and throws wet sheets, droplets and clods from the original surface. Gentle resting contacts leave the ground alone. Each crash sound starts at its contact point.

The bomb and heavy strikes also push on a damped wave grid in `game/ground_motion.flex`. It covers the battlefield at 1.6 m intervals, updates at 60 Hz and carries disturbances at about 59 m/s. Wreckage, terrain rendering and the player's boots all sample this moving surface. Head movement follows local vertical motion and slope with a short spring delay. The waves decay. Permanent dents remain until redeployment.

## Squad physics

[Watch the rifle and autocannon hits at half speed](view/Breakup.mp4). The twelve runners have articulated, breakaway suits. A rifle shot stops at the first piece it hits. A cannon tracer can break a suit apart and continue to the mud. Shots through gaps in the pose can miss.

The render mesh, moving hit boxes and rigid bodies use the same fourteen poses per runner. `tools/squad.py` writes the centres, half extents and masses into the mesh header. Each part inherits the runner's motion. The projectile applies an impulse at the hit point. Thirteen connections release with equal and opposite impulses, sending the helmet, pack, rifle and armored sections in different directions. The release energy is a game effect. The tests check that the breakup adds no net momentum beyond the shot.

Flexscript solves gravity, spin, collisions, friction and bounce at 120 Hz, increasing to 240 or 480 Hz for fast pieces. The model represents armor and equipment as rigid boxes and omits anatomy. All 168 parts share a physics world, so plates from different runners can knock each other aside or stack. The eight corners of each box test the crater surface. Hard landings throw up small splashes.

Pieces in contact settle together after 0.4 seconds of low motion. Later hits, falling gear or nearby craters can set them moving again. Distant piles stay still.

The pinned Flexscript compiler uses native WebAssembly instructions for the solver’s binary32 arithmetic.

## Flybys and cannon sound

[Watch the close passes](view/Flyby.mp4) or listen in stereo ([WAV](view/Flyby.wav), [MP3](view/Flyby.mp3)). Two tracers whistle past on the left and right, then four arrive in quick succession. A final burst hits the mud behind the firing line. The replay sets the aim and shot times for the two low mounts. Everything from muzzle to crater runs through the game.

The simulation finds the closest point on each flight segment relative to your moving head, after clipping the segment against the ground. A miss within 9 m can emit a falling whistle from that point. Each round can whistle once, with a 100 ms gap per side so a rapid volley stays distinct. The impact sound travels separately from the contact point.

`assets/ballistics.wav` contains original sound effects edited into short mono samples at 24 kHz. The first six 250 ms clips are three wet strikes and three air rushes with descending whistles. The final 750 ms clip combines a thump, splash and debris for the collapsing hull. The game varies the pitch and level of successive strikes.

`assets/spire.wav` contains four original mechanical effects inspired by the [sound reference](https://www.youtube.com/watch?v=V-3Lo1LV5t8). A rising growl and a continuous turbine come from the lower hull. A servo chirps at the pivot that starts a sweep. Crossing the field triggers a deeper call. Detonation cuts the motor and sends out a descending mechanical groan. Close impacts briefly lower the roar so you can still hear a burst passing to one side. `tools/spire_sound.py` documents how the bank was prepared from an original 18-second effects take. The finished bank ships with the game.

[Watch one burst](view/Cannon-burst.mp4) or [listen in stereo](view/Cannon-burst.wav). The top gun starts firing at about 0.5 seconds. You hear it on the right at 0.74 seconds. The first tracer hits the mud at about 1.08 seconds and the sound reaches you from the left at 1.11 seconds. The rapid crack and lower growl are synthesized in Flexscript.

Each gun has a Flexscript emitter bound to its moving muzzle. Each tracer renews one continuous voice. Its impact emits a separate sound from the actual contact point. Sounds already traveling can reach you after the gun jams. Rifle controls and HUD feedback are immediate. Pause freezes travel and mute discards pending sounds.

Rain Spire uses Flexscript’s default speed of sound, **343 m/s**, for every world emitter. The mixer calculates travel time from the source to the listener in three dimensions. Moving while a sound is in flight changes when it arrives. Tracers still take 0.6 seconds to reach their targets.

## Craters

Every red streak is one simulated tracer. Its tail and tip come from the same flight segment used for collision. A moving gun cannot drag an airborne round to a new destination. The first intersection with the current terrain excavates soil, deposits an uneven rim and darkens the exposed mud. An earlier impact can make a later round hit a ridge early or continue into a deeper hole. Craters persist until a new deployment.

At contact, the surface breaks into streaks of muddy water, droplets slowed by air drag and tumbling clods. The lower spray rises from the new crater floor. Successive hits overlap to form a [moving plume](view/burst-splash.png) and a trench. Rifle shots kick up a small splash without changing the terrain.

`game/terrain.flex` stores a 20 cm height grid. Flat tiles use two triangles at rest and follow the wave grid during ground motion. Only dented tiles need full resolution. Both renderers skip tiles outside the view and share an index buffer. Rendering, walking, falling and rifle traces share the same cell diagonal. Repeated shell impacts can excavate to 2.4 m. The bomb can reach deeper through `game/excavation.flex`. The height field supports depressions and ridges without overhangs. Rain, ripples and glints are shaders.

![Native encounter](view/encounter.png)
![Breakaway armor in flight](view/breakup.png)
![A single tracer about to hit](view/tracer.png)
![Wet earth and droplets above the new crater](view/splash.png)
![Crater after the spray settles](view/crater.png)
![Planting the bomb](view/plant.png)

## Edit the machine

1. Open `cad/spire.pcad` in PuppyCAD and select **Rain Spire**. The project is a 1:100 model in millimetres. Its 520 mm hull becomes 52 m tall and about 8.2 m wide in the game. It hovers about 10 m above the plain. The field extends roughly 5 m beyond the waist.
2. Edit the meridian sketches, revolves or component placements. Keep occurrence names for the six shells, the bands, the sensor and mounts M1 through M5. Each mount has a fixed Base and Ring, and a moving Pivot, Sleeve, Cuff, Rim and Tip. The miniature is exterior game art.
3. Save, then run `./cad/export.sh`. This uses the current project, checks the assembly, writes the native text IR, STEP and 3MF, and rebuilds the preview and game mesh. The script looks for the native PuppyCAD executable in the sibling checkout or on PATH. Set `PUPPYCAD` to override it.
4. Restart the game. For a refreshed offline HTML file run `python3 tools/web.py` again.

**Only use `./cad/export.sh --design` to replace the saved project** with the original procedural design in `cad/design.py`. Keep a copy of manual work before regenerating.

The importer checks watertightness and positive volume for all 58 occurrences and converts the positioned PuppyCAD 3MF to a Y-up indexed mesh. It derives the five local pivot axes, muzzle positions, beacon, band elevations and radial collision profile from that geometry. Fracture, field, hover, aiming, effects and weather are runtime elements.

## Verification and captures

`./tests/check.sh` runs native and WebAssembly gameplay tests, captures headless frames and validates the WebGL shaders when glslangValidator is present. Tests count airborne rounds and contacts on every tick of a full mission. They compare three paths through the opening burst and account for every point of damage. Node checks the change in energy and both linear and angular momentum for each connection at rifle and cannon impact poses. Other checks cover shock recovery, stereo flybys, machine sounds, settling and reactivation, crater geometry, jamming, planting, detonation and escape.

The spire tests check for open edges, lost volume, incorrect inertia, changes to repeatable cuts and missing momentum transfer. They compare clipped rows with a full scan and sample the underside of the settled wreckage against the cratered terrain. They also check the flight of the blast across the gap, the order in which the hull lifts, the effect of mass and slip on a dent, wave travel and decay, airborne and grounded camera response, and reset on redeployment.

The frame pacing test feeds the game 60 Hz and 120 Hz display timestamps rounded to tenths of a millisecond. The clock starts with 1 ms of tolerance so rounding a refresh to 16.6 ms cannot cause a repeated pose followed by two physics ticks. It still accumulates actual elapsed time and catches up after a missed frame.

`./tests/check.sh --all` runs extra fracture seeds and the full squad twice, checks for overlaps between settled pieces and compares the final positions and orientations of all 168 suit parts. It also compares a fresh PuppyCAD export to the shipped mesh, exercises keyboard and mouse controls in a private Sway compositor, then plays the offline file through detonation, debris landings and redeployment in Chromium.

The browser test checks camera movement with all mouse buttons released in a standalone tab and in an embedded frame that denies pointer lock. It reads the GPU frame state to check breakup and shock, and checks captured pixels for the HUD, terrain, incoming shot, impact, airborne mud, crater and charge. The window test uses a dummy audio device. Chromium disables audio output and renders a second deployment into an offline Web Audio buffer to check the delayed burst and its stereo direction. These extra checks use Python 3, Pillow, Sway, wtype, grim, Chromium and a recent Node version.

```sh
./run.sh --capture view/encounter.png clean 13 1920 1080
./run.sh --capture view/tracer.png tracer 35 1600 900
./run.sh --capture view/impact.png tracer 36 1600 900
./run.sh --capture view/splash.png tracer 48 1600 900
./run.sh --capture view/breakup.png breakup 57 1600 900
./run.sh --capture view/burst-splash.png crater 154 1600 900
./run.sh --capture view/crater.png tracer 100 1600 900
./run.sh --capture view/before.png crater 114 1600 900
./run.sh --capture view/inside.png crater 302 1600 900
./run.sh --capture view/plant.png demo 680 1600 900
./run.sh --capture view/eruption.png wreck 117 1600 900
./run.sh --capture build/distant.png distant 232 1920 1080
./run.sh --capture view/charge-crater.png pit 208 1600 900
./run.sh --capture view/collapse.png demo 1086 1600 900
./run.sh --capture view/mudfall.png mud2 91 1600 900
./run.sh --capture build/first.png wreck 148 1600 900
./run.sh --capture build/second.png wreck2 148 1600 900
./tools/record.sh
```

The recording script uses FFmpeg to mux a deterministic input replay and the stereo game mix into [Rain-Spire.mp4](view/Rain-Spire.mp4). It writes audio directly to a file. The replay uses the same look, movement, firing, ammunition and damage rules as play. Pass `demo`, `wreck`, `distant`, `mud`, `breakup`, `compare`, `dodge`, `flyby` or `burst` to `./tools/record.sh` to regenerate one clip. [Tracer.mp4](view/Tracer.mp4) isolates one ordinary round and follows it at quarter speed without audio.

The supporting meshes come from `tools/rifle.py`, `tools/charge.py` and `tools/squad.py`. The weather textures use NumPy in `tools/weather.py`. The optional font rebuild uses Pillow in `tools/type.py`, with Noto Sans SemiCondensed Bold and Condensed Black. Font attribution and license are in `assets/Noto-OFL.txt`.
