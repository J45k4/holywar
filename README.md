# Rain Spire

**Battle of Enfeil** is a single-player Flexscript FPS mission for Wizards & Sand. Land in a rainstorm, cross the spire’s shield and plant a charge beneath the hull. The machine and the invading infantry are editable PuppyCAD assemblies.

## Play

Run `./run.sh` from this checkout on Linux x86-64, or use `./run.sh --mute` for a silent start. The native game uses SDL2 2.26+, OpenGL 4.5 and a mouse and keyboard. The launcher builds the compiler from the SDK revision in `flexscript.lock` with an installed Flexscript bootstrap compiler. It uses the ignored `flexscript/` checkout and clones it if missing. Set `FLEXSCRIPT_COMPILER` to select another bootstrap executable.

For an offline desktop browser build, open `build/Rain-Spire.html` directly. Rebuild it with `python3 tools/web.py`. The file includes the WebAssembly simulation, meshes, shaders, textures and sound effects. The game tries WebGPU first, then WebGL 2. A browser with gzip decompression and one of these graphics APIs is required. Append `#mute` to the file URL for a silent start.

For faster WebAssembly physics, the packer uses Binaryen's `wasm-opt` when available. Put it on PATH, set `WASM_OPT` to the executable, or run `npm install --prefix build/wasm-tools --no-audit --no-fund --ignore-scripts binaryen@123.0.0` before packing. This is an optional build step.

**Flash warning** — The descent and shield crossing include flickering lights, camera shake and visual distortion. The planted charge produces a brief, intense white flash.

Click or press **Enter** to begin the [orbital descent](view/Descent.mp4). Eight soldiers stand braced in the windowless troop bay. Watch the altimeter above the doors, or look around as the ship takes hits. At touchdown the lights turn green and the doors open onto a battle already in progress. Press **Enter** during the descent to skip it. Retries start directly on the ground.

Move the mouse to look around without holding a button. A browser tab can lock the pointer. In an embedded viewer that blocks pointer lock, move near an edge to keep turning and back toward the middle to stop. Leaving the game area stops edge turning. **Esc** pauses the game and restores the cursor.

To [practise the blade encounter](#the-slow-blade), click **Blade Drill** or press **K** from the title or debrief. You start with your blade drawn, 520 m from the enemy. **Shift + K** starts on the last climb, 171 m from the commander.

**Only the bomb can destroy the spire.**

1. Sprint across the mud. When **BURST / STRAFE** appears, look for a line of splashes racing toward you. Step across it with **A** or **D**. Each cannon commits to a line when its burst begins. The blue field deflects rifle shots, including shots aimed straight at a gun. All five mounts stay operational until the bomb goes off.
2. Dodge before you reach the shield. The [red band](view/field.png) slows you across its full 2 m width in both directions. Stop inside the small blue ring directly under the suspended hull, within 3 m of its axis. Hold **E** on the ground for 1.5 seconds. Releasing E, jumping, firing or leaving the ring cancels placement.
3. Hold **W + Shift** to sprint as soon as the bomb is armed. Get at least **14 m from the bomb** before its seven-second fuse expires. Each second, one group of lights goes dark on the charge. The red circle marks the blast radius. The HUD reads **CLEAR** once you are outside it. Survive the blast and the view turns toward the surviving squad.
4. You and the squad draw blades as you turn away from the wreck. Follow the squad over the ridge and out onto the plain. Hold **W + Shift** to run the 520 m approach. Face the lead guard and hold the **right button** when his sword rises. After the clash, release the block and hold the **left button** on his chest to press the blade through.

| Input | Action |
| --- | --- |
| Enter during descent | Skip to the battlefield |
| K on the title or debrief | Start the full 520 m blade drill |
| Shift + K on the title or debrief | Practise the last 171 m from the climb to the duel |
| W A S D, Shift, Space | Move, sprint, jump |
| Mouse or arrows | Look |
| Left button or Ctrl | Fire. With the knife, tap for a cut or hold for a slow thrust |
| Hold right button or Alt | Aim the rifle or raise the knife to block |
| R | Reload the rifle during the assault. Automatic on empty |
| Hold E | Plant the bomb under the spire |
| V after detonation | Switch between first person and the crater view |
| H, M, F | Toggle HUD, sound, fullscreen |
| Esc | Pause and release the mouse. A second Esc exits the native game |
| Enter or click | Resume or deploy again |

## Battle of Enfeil

![The Enfeil squad in the rain, posed using the in-game infantry rigs](view/enfeil.png)

The Fremen wear fitted Atreides rain armour for this landing. Six designs from the Enfeil character pack appear in ship 07 and among the ground troops. Background troops keep their helmets, with raised and closed visors. The desert stillsuits remain separate CAD studies.

| Soldier | How to recognise them |
| --- | --- |
| Squad leader | Pale shoulder plates, palm inlays on both sides of the cuirass and a long braid |
| Veteran | Scarred face, repaired shoulder, red crest and a pair of brass rings on a red cord |
| Recruit | Short black curls, two gold bands on each sleeve and crossed webbing |
| Kesra, field medic | Silver curls, linen forearm wraps, twin pouches and a rolled dressing |
| Rukan, charge carrier | Shaved head, full beard, copper clasps and a marked charge case |
| Izem, scout | High knot, red scarf with trailing ends, wrist wraps and a pale shin stripe |

The recruit and Izem carry their knives upright. The other four wear curved sheaths across the back of the belt. Each survivor's sheath empties when they draw their blade.

[See the squad aboard ship 07](view/enfeil-bay.png), [follow the leader on the approach](view/enfeil-landing.png) or [inspect the fittings in PuppyCAD](cad/README.md). The group portrait uses a staged walk in the game engine. The approach follows a soldier during normal combat.

### Character workshop

Run `python3 tools/character.py --bundle` and open `build/Enfeil-Studio.html` in a WebGL 2 browser. Both the editor and its exported mission work offline. To build just the editor, use `python3 tools/character.py` and open `build/Character-Workshop.html`.

* Pick one of six portraits. Switch between **Face**, **Armour**, **Full kit** and **T-pose**, then drag to turn the model. `build/Enfeil-Squad.html` starts with the armour in view.
* In **T-pose**, use **PNG ↓** to save the front, both sides and back as a single 2880 × 1000 character sheet. All four views use the same scale.
* Shape adjusts the active face in millimetres. Paint adds colour to its portrait. Sculpt, the jaw hinge and Subdivide change the shared close-up mesh. Shift-drag to turn the head while brushing.
* Open `build/Enfeil-Hair.html` or select **Hair**. Adjust **Volume** for each face. Increase **Wetness** to see how rain weighs the tufts down. To inspect the simulation, enable **52 guides**, turn the head or press **Gust of wind**, then **Freeze** and **Step**. **.pcad ↓** saves the current guide paths as editable PuppyCAD sweeps.
* **Save** downloads the profile as JSON. **Load** also accepts the [sample with cheek markings](cad/character/insignia.json). **Export playable mission** in the bundled studio downloads a complete game using the edited squad and crew. The normal mission and the original CAD assembly stay intact.

The [workshop notes](cad/character/README.md) cover dependencies and profile replay. The game and workshop use the same [pinned SDK](flexscript.lock) for the [Flexscript CAD tools](https://github.com/J45k4/flexscript/blob/3b882585963560ef09a2f32350de7565281f8ec0/libs/cad/characters.md), hair simulation and lighting.

## Orbital descent

The opening compresses a descent from 216 km and the run down the aisle into 12.4 seconds. The bulkhead display counts down in metres. Five nearby blasts and a hard landing drive the camera, the soldiers' knees and shoulders, the hanging straps and the lighting. Each blast emits sound at the struck side of the hull and throws sparks from the corresponding conduit. The engine changes pitch with thrust. Rain fades in as the doors slide apart.

The battle below runs for the last 5.6 seconds of the approach. You hear muffled reports through the hull as you get closer. When the doors open, tracers are already tearing up the mud, missiles are ricocheting and the infantry are firing back. The mission clock and your controls start as you clear the ramp. Skipping advances the same simulation to that moment. Projectiles, craters, ship damage and falling debris carry through. Pausing freezes the descent and sounds in flight.

About 7.8 seconds into the [descent](view/Descent.mp4), an upper gun walks five rounds across the rear doors of ship 07. The rounds tear through the plates and strike the floor a few frames later. Look through the cooling holes to see the ground rushing up. Sparks scatter into the aisle and smoke collects under the ceiling. The overhead alarm sounds twice, pauses, then repeats before the lights turn green.

[Watch the crews deploy](view/Boarding.mp4). All seven ships have the same hollow troop bay, sliding rear doors and extendable ramp. Each starts with eight soldiers, four along each wall. On your ship the opening burst kills the two closest to the doors. Four survivors follow you down the ramp and two stay aboard to guard the bay. Skipping the flight preserves the casualties and damage.

Hold **S** as soon as you clear the ramp to walk back inside. Ship 07 delays departure while you are on deck. You can also walk into any other intact transport after it opens. The lights turn from red to green as the hatch moves. The hull and closed doors stop rifle shots.

The 24 kHz mono bank in `assets/transport.wav` contains a five-second engine loop, two hull strikes and the hatch mechanism. `tools/transport_sound.py` documents the cuts and processing of the original 18-second effects take generated with Sound. The finished bank ships with the game. Flexscript synthesizes the alarm and the crack of punctured armour at startup. The red lamps pulse with the horn. Muting and skipping cancel its voice.

## Landing ships, rockets and the shield

[Watch the assault](view/Assault.mp4). Six friendly transports descend in three pairs. Your own ship lifts away behind you. Look for blue lift jets, white missile trails and orange exhaust on both flanks. The spire fires red tracers back through the formation.

Transports launch from their wing rails while airborne. Touchdown cuts off further launches. Four soldiers with shoulder launchers fire from the ground, including while you descend. Each rocket leaves the actual muzzle, with recoil and backblast at the launch site. Arming the bomb ends supporting fire. Missiles already in flight keep moving.

Two [shield breaker carriers](game/breakers.flex) brace on either side of the ramp. Follow their amber beams to the foot of the shield. The carriers stagger their shots so the two hot patches meet just ahead of you. Step into the overlap as the beams sweep down. Amber seams ripple through the red cells while the field lets you move up to 0.24 m/s faster. The shield still turns bullets and rockets away. You need to get under the spire and plant the bomb.

Each beam starts at the emitter on the moving model and ends at the near surface of the shield. A transport or a loose hull panel can block the shot. When a carrier goes down or the bomb is armed, the beam cuts out and the heat fades with the moving shield. The charge, discharge and impact travel from their own positions at the usual speed of sound.

The spire is **104 m tall and 16.4 m wide**. Its keel hovers about 10 m above the mud, putting the crown about 114 m up. The blue field reaches the ground and runs 5 m beyond the waist. The five 1.9 m gun barrels, shield, sound sources and planting zone move with the hull.

Each cannon opens a [small gap in the shield](view/firing-gap.png) where its shell crosses. Look for a bright ring that follows the burst and closes in about 0.15 seconds of battlefield time. Only that outgoing shell gets through. Rifle fire aimed into the ring still ricochets. Even inside the curtain the rifle cannot disable a gun.

### Crossing the field

[Watch the 18-second crossing with stereo audio](view/Crossing.mp4). The player turns to watch the barrage while backing through the shield, plants the charge and sprints out. The player draws a breath before contact, holds it through the red layer and gasps when clear. This happens automatically. The radio dissolves into static, the battlefield goes quiet and a quickening double heartbeat comes through the helmet. The rifle shakes and its display flickers. The centre of the sight and the fuse readout stay usable.

The shield slows you for a metre on either side of the blue curtain. As you approach, nearby cells glow red and two bright lines on the wet ground mark the edges. Walking speed drops from 5.16 to 0.6 m/s and sprint speed drops from 9 to 0.72 m/s. The same speed limits apply in midair. Crossing a stationary shield head-on takes 2.8 seconds at a sprint or 3.3 seconds at a walk. The spire’s drift can shorten or lengthen the crossing. The shield itself deals no damage, but the guns keep firing and the fuse keeps ticking.

Speed matters. Slow objects push through resistance. Above 12 m/s relative to the field, fast projectiles and loose bodies rebound at the core. Rifle hits leave a tight ripple and throw a bright fragment along the reflected path. Rockets make a wider wave. Loose armour, ship sections and ejected riders can lose momentum in the layer.

The battle runs at 26% speed in the densest part of the layer and 59% under the spire. This affects actual flights, soldiers and impacts together. Rain slows and the view bends at the edges. Once through, only the view beyond the curtain has the blue refraction. Input, aim, reload, planting, heartbeat and the seven-second timer keep real time. Leaving the shield restores normal speed.

The simulation sweeps each rocket against the moving field and the ground every tick. A hit on the side or crown preserves 76–90% of the rocket’s speed relative to the field. The damaged fins pitch it into a dive as the sputtering motor rolls it sideways. Once the motor cuts, the casing coasts under gravity and air resistance. The smoke trail follows the actual flight. Direct hits and ricochets dig craters about 5 m across, throw mud and send waves through the ground. A strike within 3.6 m can hurt you.

### Transport damage

Each transport has eleven collision boxes matching the assemblies in its mesh. Three direct autocannon hits on structural sections tear the hull apart. Thin pressure doors take less structural damage. Each shell counts once and continues to the mud. The renderer cuts the liner and armour along the path through the moving ship. Holes follow retracting doors and detached pieces. A separate floor crossing uses the shell’s current path as the ship descends. After detonation, a falling section can hit a parked ship. The relative speed at the contact and the mass of the fragment determine the damage. A glancing impact can leave a scar, while a hard hit releases the engines, wings and cabin into the same physics simulation as the spire. The parts inherit the ship’s movement and spin. They collide, leave furrows and kick up mud.

The soldiers keep their own positions, joints and hit boxes from the deck to the ground. A penetrating round can kill a soldier inside. Fallen soldiers share a local physics simulation with the deck, walls and braced occupants. They remain aboard as the ship moves. If the hull breaks apart, everyone still aboard inherits its motion. The hit flings the remaining crew clear. A rigid torso and two hinged legs tumble against the changing terrain at 120 Hz. A direct tracer hit can separate the suit into fourteen pieces, even in flight.

Engine noise follows each ship. Launches, shield impacts and ground blasts emit sound at their own positions at 343 m/s. A close cannon pass lowers distant sounds so you can still hear which side the rounds are passing on.

## Dodging a burst

[Watch the same burst twice](view/Strafe.mp4). At the opening position, the third mount sends 35 tracers down an 18 m line. Standing still leaves 59 HP. Stepping right when the first tracer hits the mud leaves 100 HP. All 35 rounds land at identical positions and times in both runs. [Watch the sprint to the spire](view/Dodge.mp4) for three successive dodges.

The guns estimate where you are heading once per pass. The streak, flyby, hit test, ground contact, mud and sound all use that round's flight. A direct hit costs 12 HP. A miss can do 1–6 HP of splash damage inside 1.8 m. A round can hurt you only once.

Within 8.5 m, an impact also kicks the view away from the contact and briefly muffles the sound. You can feel a close burst even when you evade all the damage. The view and hearing recover as the shock decays. Your aim stays under mouse control.

## Destroying the spire

The [Flexscript destruction module](flexscript/libs/game/destruction/README.md) handles fracture, rigid-body contacts, soil displacement and travelling ground waves. Rain Spire supplies the PuppyCAD shape, the upward rupture, shield and aircraft rules, sound selection and visual effects. The standalone [Impact example](flexscript/examples/render/impact-scene.flex) exercises the same simulation and retained renderer with a smaller scene.

[Watch from 100 metres away](view/Distant.mp4) in one continuous 23-second first-person take at 1080p60. The observer dodges a burst and stops about 100.4 m from the planted case. The flash comes three seconds in. The boom reaches the observer 0.293 seconds later, followed by the separate impacts. The camera follows the plume and debris with a fixed field of view.

[Watch two different detonations](view/Detonation.mp4) or [watch the assault from orbit](view/Rain-Spire.mp4). The explosion starts at the planted case. The pressure front crosses the hover gap, breaks the base first and travels the length of the hull in about half a second. The [plume bursts through the roof](view/eruption.png) and lights the clouds. A second spray of sparks follows it out of the crown. You lose the mission if you are within 14 m at ignition. Once clear, you carry your remaining health into the next fight.

The same charge opens a [circular hole](view/charge-crater.png) around its actual position over 20 ticks, about a third of a second. On flat ground the opening measures about 11.6 m across at ground level and 4.8 m deep. Mud piles up around the rim. The cut remains in the collision grid while the inner walls cool, steam rises and debris falls into the hole.

Press **V** after detonation to look down into the crater. Press it again to return to the player. The overhead camera fades plates that pass too close to the lens. It leaves the player, sound listener and physics in place. Redeploying clears the crater and restores first person.

Each deployment gets a fresh fracture seed. While the seven-second fuse burns, the game prepares **56–74 irregular pieces** in small batches. It builds a convex solid from the exported PuppyCAD profile and slices it with slanted planes. Each cut closes both sides with new surfaces. The same polygons give each piece its visible shape, collision hull, mass distribution and principal axes. The five cannons keep their last aim, use their original meshes and fall with tapered eight-sided colliders. The model uses an effective density of 60 kg/m³ for the hollow machine. The hull and guns together weigh about 1,058 tonnes. The pieces behave as rigid bodies after fracture.

Flexscript solves gravity, rotation, contact impulses and friction at 120 Hz. Fast landings use 240 or 480 Hz for the falling piece and any pieces it could touch during the tick. The solver checks corners, edge crossings and terrain under broad faces, so a plate can bridge a crater. Piles sleep together and wake when struck, when the ground underneath changes, or when a strong wave arrives.

Consecutive collision checks start by retesting the last separating face in its current position. For a broad plate, the solver clips each row of ground samples to the plate's footprint and the highest possible support. The remaining samples use the full 20 cm terrain resolution. A face can rest on two banks at once when the contact points are at least 75 cm apart.

For repeatable takes, `wreck` and `wreck2` replay the planting sequence and move the observer 43.5 m from the spire with 72 ticks left on the fuse. Both run at 60 game ticks per second. The first seed breaks the spire into 67 pieces and the second into 66. Transport wreckage adds its own bodies. The detonation video switches to the overhead camera during the first take. Use `pit` for a still of that crater. The second take and the assault replay stay in first person.

## The slow blade

[Watch the 52-second replay with stereo audio](view/Slow-Blade.mp4). It starts in the last second of the fuse. At 0:13 it cuts to the final climb, then plays at game speed all the way through the duel.

The gunfire dies away as the spire falls. Up to six survivors regroup in the wreckage. The squad leader calls “Knives out. Slow blade penetrates the shield.” You sling your rifle and draw alongside them during the turn. The HUD captions the order. You can block or thrust as soon as control returns.

Keep **W** held through the blast to walk between the lead soldiers at the [rally point](view/rally.png). Hold **Shift** as well to run. The two guides match your pace and stop when you do. Allow about 90 seconds to run to the line or just under four minutes to walk. **V** pauses the encounter while you inspect the crater.

Beyond the wreckage, [rolling ground](view/climb.png) rises to a 20 m ridge about 390 m from the rally point. At [the crest](view/ridge.png) you can see the army spread across 332 m of open ground. Fifteen companies stand 13 abreast and 16 deep, each with two red standards. [Five swordsmen](view/vanguard.png) stand out in front, bringing the total to **3,125 guards**.

After the descent you have about 80 m of open plain to cross. Stop anywhere and the army holds its ground. If you approach a wing, the distance and your fighting pace follow the nearest guard. Every guard has a personal shield.

![The squad faces the waiting companies across the rain-swept plain](view/plain.png)

The squad spreads out over the last 26 m and slows to a fighting walk. Four squadmates take the flanks, leaving you a clear path to the commander.

[A blue ripple](view/personal-shield.png) marks a fast hit and follows the moving armour. Fourteen rounded sections cover the head, torso, arms, hands, legs and boots. A tilted cone covers the hat. The gaps between limbs remain open.

* Close the last few steps yourself. The lead guard holds his ground until you enter sword range. When [his sword rises](view/sword-arm.png), face him and hold the **right mouse button** or **Alt**. [The blades spark gold](view/parry.png) on a block. Stepping back can also put you out of reach. An unblocked hit takes 32 HP.
* After the clash, release the block. Aim at the chest and hold the **left mouse button** or **Ctrl** for just over a second. A quick cut bounces off. With steady pressure, [the point sinks into the red field](view/slow-thrust.png) and the vibration builds. Turning or stepping out of reach breaks contact.
* One breach opens the line. The guard buckles, the sword drops into the mud and the reserves advance through the gap. The drill results show how many cuts you parried. Press **K** to start over or **Shift + K** to retry from the climb. **Enter** redeploys on the battlefield.

The 24 kHz mono bank in `assets/blades.wav` contains the squad order, equipment sounds, steel and six wet footfalls generated with Sound. `tools/blade_sound.py` documents the cuts. The game plays the order over the helmet radio and positions footsteps, steel clashes and shield impacts on the battlefield.

## Heavy landings

[Watch a 568 kg cannon, a 24,125 kg plate and a transport take a hit](view/Mudfall.mp4). The three ground-level views use the same second detonation. In `mud` and `mud2`, the camera follows the ground under your boots. In the [plate view](view/mudfall.png), the strike lands 7.35 m away and cuts about 1.3 m into the mud. The `crash` view shows a section of the spire hitting a parked transport and tearing it apart.

The solver estimates work absorbed by the soil from the normal impulse and the closing speed at each contact. A hard landing cuts a furrow in the direction of slip, pushes up a rim and throws wet sheets, droplets and clods from the original surface. Gentle resting contacts leave the ground alone. Each crash sound starts at its contact point.

The bomb and heavy strikes also push on Flexscript’s [damped wave grid](flexscript/libs/game/destruction/ground.flex). It covers the battlefield at 1.6 m intervals, updates at 60 Hz and carries disturbances at about 59 m/s. Wreckage, terrain rendering and the player's boots all sample this moving surface through `game/ground_motion.flex`. Head movement follows local vertical motion and slope with a short spring delay. The waves decay. Permanent dents remain until redeployment.

## Character movement

The close rigs use a sculpted face, separate eye surfaces, a blink shape key and six sets of [facial dimensions and hair volumes](assets/roster.json). [The hair solver](game/hair.flex) steps 52 five-point guides at 60 Hz on each of the five haired soldiers in each group. Rukan has a shaved head. Gravity, changes in the head's motion, crosswind and a scalp collision sphere affect the guides. Hair on deck stays dry and takes on water after disembarkation. The leader's braid and Izem's scarf use separate five-point curves with their own weight, damping and backplate clearance.

The [infantry importer](tools/heads.py) grows overlapping curls from the CAD scalp. Each head has 225 locks along the hairline and 936 tapered ribbons over the crown. The [shader](game/shaders/groom.flex) lifts the curls and spreads their finer fibres according to the character's volume and current wetness. [Close views](game/fibres.flex) add up to seven fibres per ribbon. They thin out with distance and disappear beyond 2.8 m. The ribbons and locks keep moving. Helmets and distant crew need no extra guide simulation.

The characters use procedural animation at 60 Hz. The squad marches upright with blades carried low. The front pairs widen their stance and lower into guard as they close with the enemy. Each soldier plans the next step from the direction and speed of travel. The boot rolls from heel to toe over a fixed footprint. Walks and sprints switch on a footfall so the planted boot keeps its place. In a sprint both feet leave the ground between strikes, and the arm opposite the leading leg swings forward.

Footfalls drive local splashes and the squad’s step sounds. During the advance and duel, the last two steps of each nearby fighter leave fading ripples where their boots landed. The landing teams turn toward the aisle, run off the ramp and settle into cover.

The [Enfeil rifle](tools/rifle.py) uses one mesh in first person, on the ground and aboard every transport. The crew carry it low in the aisle and raise it as the ramp opens. Each elbow bends independently to keep both hands on the grips. The rifle follows its own joint when a soldier slings it or drops it. In first person, the support hand turns at the wrist to draw the angled magazine. The flash follows the tip through recoil and shield interference.

A squadmate draws a knife from the belt, shifts weight before a thrust and recoils when the edge hits a personal field. The lead guard and four flanking guards plant their feet and turn through the waist before cutting. The same joints position the sword, the shield and the contact point for a parry. The ranks behind them shift their weight in place.

[The formation renderer](game/line_draw.flex) keeps the five lead guards and nearby fighters in the articulated draw list. The engine culls the remaining companies against the camera and batches visible soldiers by mesh, with a simpler mesh beyond 47.5 m. The two detail levels and the shield solver share each soldier’s position, height, bearing and ID. Wind moves the split tails of the [standards](game/shaders/ranks_vertex.flex). The wet ground reflects the first rank and its banners.

The shared foot and arm solvers are in [footwork.flex](game/footwork.flex) and [arms.flex](game/arms.flex). [guard_steps.flex](game/guard_steps.flex) and [guard_vertex.flex](game/shaders/guard_vertex.flex) use the same leg pivots for the collision volumes and the visible armour.

## Squad physics

[Watch the rifle and autocannon hits at half speed](view/Breakup.mp4). The six runners, two shield breaker carriers, four rocket troops and 56 transport passengers wear articulated, breakaway suits. A rifle shot stops at the first piece it hits. A cannon tracer can break a suit apart and continue to the mud. Shots through gaps in the pose can miss.

The render mesh, moving hit boxes and rigid bodies use the same fourteen poses per soldier. `tools/squad.py` writes the centres, half extents and masses into the mesh header. Each part inherits the soldier's motion. The shoulder launcher and shield breaker have separate bounds and masses of 8.6 kg and 9.2 kg respectively. The projectile applies an impulse at the hit point. Thirteen connections release with equal and opposite impulses, sending the helmet, pack, weapon and armored sections in different directions. The release energy is a game effect. The tests check that the breakup adds no net momentum beyond the shot.

Flexscript solves gravity, spin, collisions, friction and bounce at 120 Hz, increasing to 240 or 480 Hz for fast pieces. The model represents armor and equipment as rigid boxes. Each ejected soldier tumbles independently against the terrain. Once a suit breaks apart, its pieces enter a shared physics world with room for all 68 suits. Plates from different soldiers can knock each other aside or stack. The eight corners of each box test the crater surface. Hard landings throw up small splashes.

Pieces in contact settle together after 0.4 seconds of low motion. Later hits, falling gear or nearby craters can set them moving again. Distant piles stay still.

The pinned Flexscript compiler uses native WebAssembly instructions for the solver’s binary32 arithmetic.

## Flybys and cannon sound

[Watch the close passes](view/Flyby.mp4) or listen in stereo ([WAV](view/Flyby.wav), [MP3](view/Flyby.mp3)). Two tracers whistle past on the left and right, then four arrive in quick succession. A final burst hits the mud behind the firing line. The replay sets the aim and shot times for the two low mounts. Everything from muzzle to crater runs through the game.

The simulation finds the closest point on each flight segment relative to your moving head, after clipping the segment against the ground. A miss within 9 m can emit a falling whistle from that point. Each round can whistle once, with a 100 ms gap per side so a rapid volley stays distinct. The impact sound travels separately from the contact point.

`assets/ballistics.wav` contains original sound effects edited into short mono samples at 24 kHz. The first six 250 ms clips are three wet strikes and three air rushes with descending whistles. The final 750 ms clip combines a thump, splash and debris for the collapsing hull. The game varies the pitch and level of successive strikes.

`assets/helmet.wav` contains three radio calls and two pairs of breaths made with Sound. `tools/helmet_sound.py` prepares the original takes. `game/helmet.flex` synthesizes the heartbeat and receiver noise, filters the two ears independently and mixes the close sounds after the battlefield. The distance delay on world emitters remains active throughout the crossing.

`assets/spire.wav` contains four original mechanical effects inspired by the [sound reference](https://www.youtube.com/watch?v=V-3Lo1LV5t8). A rising growl and a continuous turbine come from the lower hull. A servo chirps at the pivot that starts a sweep. Crossing the field triggers a deeper call. Detonation cuts the motor and sends out a descending mechanical groan. Close impacts briefly lower the roar so you can still hear a burst passing to one side. `tools/spire_sound.py` documents how the bank was prepared from an original 18-second effects take. The finished bank ships with the game.

[Watch one burst](view/Cannon-burst.mp4) or [listen in stereo](view/Cannon-burst.wav). The top gun starts firing at about 0.5 seconds. You hear it on the right at about 0.83 seconds. The first tracer hits the mud at about 1.08 seconds and the sound reaches you from the left at 1.11 seconds. The rapid crack and lower growl are synthesized in Flexscript.

Each gun has a Flexscript emitter bound to its moving muzzle. Each tracer renews one continuous voice. Its impact emits a separate sound from the actual contact point. Reports already in flight can reach you after the gun stops firing. Rifle controls and HUD feedback are immediate. Pause freezes travel and mute discards pending sounds.

Rain Spire uses Flexscript’s default speed of sound, **343 m/s**, for every world emitter. The mixer calculates travel time from the source to the listener in three dimensions. Moving while a sound is in flight changes when it arrives. At normal speed, tracers reach their nominal targets in 0.6 seconds of battle time.

## Craters

Every red streak is one simulated tracer. Its tail and tip come from the same flight segment used for collision. A moving gun cannot drag an airborne round to a new destination. The first intersection with the current terrain excavates soil, deposits an uneven rim and darkens the exposed mud. An earlier impact can make a later round hit a ridge early or continue into a deeper hole. Craters persist until a new deployment.

At contact, the surface breaks into streaks of muddy water, droplets slowed by air drag and tumbling clods. The lower spray rises from the new crater floor. Successive hits overlap to form a [moving plume](view/burst-splash.png) and a trench. Rifle shots kick up a small splash without changing the terrain.

[The terrain renderer](game/terrain_draw.flex) connects the scene to the SDK’s 20 cm height grid. Flat tiles use two triangles at rest and follow the wave grid during ground motion. Only dented tiles need full resolution. The engine skips tiles outside the view and reuses indexed geometry for each level of detail. Rendering, walking, falling and rifle traces share the same cell diagonal. Repeated shell impacts can excavate to 2.4 m. The bomb can reach deeper through `game/excavation.flex`. The height field supports depressions and ridges without overhangs. Rain, ripples and glints are shaders.

[Highlands](game/highlands.flex) adds a second grid with 1.6 m cells outside the 204.8 m landing zone. The squad scouts an exit through the wreckage while you turn. The rolling ground, ridge and open plain follow that heading. The two grids meet at the same elevation, and fallen plates keep their original support. Boots, player movement and both renderers use the same terrain triangles. The ridge itself hides the army until you can look over it.

![Native encounter](view/encounter.png)
![Breakaway armor in flight](view/breakup.png)
![A single tracer about to hit](view/tracer.png)
![Wet earth and droplets above the new crater](view/splash.png)
![Crater after the spray settles](view/crater.png)
![Planting the bomb](view/plant.png)

## Edit the machine

1. Open `cad/spire.pcad` in PuppyCAD and select **Rain Spire**. The project is a 1:100 model in millimetres. Its 1,040 mm hull becomes 104 m tall and about 16.4 m wide in the game. It hovers about 10 m above the plain. The field extends roughly 5 m beyond the waist.
2. Edit the meridian sketches, revolves or component placements. Keep occurrence names for the six shells, the bands, the sensor and mounts M1 through M5. Each mount has a fixed Base and Ring, and a moving Pivot, Sleeve, Cuff, Rim and Tip. The miniature is exterior game art.
3. Save, then run `./cad/export.sh`. This uses the current project, checks the assembly, writes the native text IR, STEP and 3MF, and rebuilds the preview and game mesh. The script looks for the native PuppyCAD executable in the sibling checkout or on PATH. Set `PUPPYCAD` to override it.
4. Restart the game. For a refreshed offline HTML file run `python3 tools/web.py` again.

**Only use `./cad/export.sh --design` to replace the saved project** with the original procedural design in `cad/design.py`. Keep a copy of manual work before regenerating.

The importer checks watertightness and positive volume for all 58 occurrences and converts the positioned PuppyCAD 3MF to a Y-up indexed mesh. It derives the five local pivot axes, muzzle positions, beacon, band elevations and radial collision profile from that geometry. Fracture, field, hover, aiming, effects and weather are runtime elements.

## Rendering and lighting

[The battle scene](game/scene.flex) builds one Flexscript retained scene for the window, captures and browser. The shared first-person camera follows the player’s head and a separate roll pivot. The SDK manages the hierarchy, culling, instance batches and uploads. The simulation owns the moving bodies and supplies uniform data, changed terrain rows and streamed mesh updates.

The [shader modules](game/shaders/shaders.flex) are typed Flexscript functions. Each `engine_pipeline` call pairs a vertex function with a fragment function. The compiler emits desktop GLSL for native OpenGL and packages both WGSL and GLSL ES for WebAssembly. Edit the functions and rebuild the game to change a material.

Flexscript handles surface lighting, soft sun shadows, environment reflections and exposure. [Battle lighting](game/lighting.flex) supplies a storm panorama, changes the sunlight as the weather clears and assigns four local lights to the strongest nearby bursts, impacts and explosions. [Shadow vertices](game/shaders/shadows.flex) follow the same poses as the spire, ships and soldiers. A 1,536-pixel shadow map follows the camera and fades at its edges.

The game supplies the [wet armour finish](game/shaders/common.flex), [deformed mud and puddles](game/shaders/terrain_fragment.flex), and [moving cabin lamps](game/shaders/transport_fragment.flex). The lamps use the engine's light model in ship coordinates. [The final pass](game/shaders/post_fragment.flex) adds depth-based cabin shading, bloom, wet glass and the blast flash. This programmable path uses raster lighting. Automatic ray tracing and indirect-light gathering are available in the standard scene renderer.

## Verification and captures

`./tests/check.sh --all` also exercises the character workshop in a private browser. It saves six four-view sheets to `build/Enfeil-Sheets/` and checks their scale and framing. It sculpts and paints a posed head, tests undo, reload and subdivision, checks the hair overlay and starts an exported mission. The shader tests follow individual hair roots and tips through the drop, a pause and the crew's exit into the rain.

`./tests/check.sh` runs native and WebAssembly gameplay tests, captures headless frames and links all 25 generated WebGL 2 shader pairs when glslangValidator is present. The transport tests check altitude, impacts, planted boots, audio, pause, skip and the handoff to live combat. They compare every airborne round, all 56 passenger poses and seat records, the damaged ship and its eleven loose parts across a normal descent and direct deployment. Tests also cover walking back up a ramp, rifle cover, all seven teams unloading without interference and ejection before and after deployment. A stress test releases all 952 suit parts at once and checks that every ship starts the next deployment with eight soldiers. The mission tests count airborne rounds and contacts on every tick. They compare three paths through the opening burst and account for every point of damage. Node checks the change in energy and both linear and angular momentum for each connection at rifle and cannon impact poses. Other checks cover shock recovery, stereo flybys, machine sounds, settling and reactivation, crater geometry, shield interception, planting, detonation and escape.

The spire tests check for open edges, lost volume, incorrect inertia, changes to repeatable cuts and missing momentum transfer. They compare clipped rows with a full scan and sample the underside of the settled wreckage against the cratered terrain. They also check the flight of the blast across the gap, the order in which the hull lifts, the effect of mass and slip on a dent, wave travel and decay, airborne and grounded camera response, and reset on redeployment.

The shield checks span both directions of travel, moving-wall impacts, a rifle shot aimed into a firing gap, a deflected fragment landing in the mud, the delayed fall of an ejected passenger, and a one-second breath hold. They also check the stereo filter, pause, mute and redeployment. The browser test reads both clocks from the live render packet and measures seven seconds from arming to detonation.

The [shield breaker tests](tests/air.flex) track both hands across a firing cycle, trace the beams to the moving field and measure walking speed while the hit areas overlap and after they fade. They also sprint the same route with and without the charge and check that a transport or a detached panel interrupts a beam. The frame checks follow both beams between their endpoints on the native and browser renderers.

The [motion tests](tests/motion.flex) check that everyone has drawn a blade at the rally point. They cross the landing zone boundary, check foot contact on slopes and trace sightlines to every guard from both sides of the crest. They also test blocking, a slow reach, a missed cut and an empty magazine without firing a shot. The tests check sightlines to the standards, sample the flat ground across both wings and verify a ricochet, quick cut and slow thrust on a guard in the last company. The tests also measure grounded boots, the knife’s position in the palm, shield coverage and weight transfer. They repeat the shield calculation within a tick to catch accidental extra steps. The mission tests hold **W** through the collapse and check the draw before control returns. In WebGL, the tests follow the lead soldiers’ paths and footfalls, check the positions of the waiting ranks and count distinct soldier IDs in the GPU buffers at the crest.

The blade tests move the sword arm through a fixed ray and follow a ripple through the same motion. They check a straight approach with no camera steering, crossing a squadmate’s path, a retreat, a missed block when looking away, a parry on uneven ground, a fast cut and a slow thrust. Turning away mid-thrust has to break contact and stop the sound. The tests also check squad strikes, the dropped sword’s length and ground contacts, and a fresh drill after defeat. Both renderers must show the blue field, the ivory knife and the red pressure point. The native capture also checks the gold flash at the parry.

The embedded browser test clicks **Blade Drill**, runs the full route, blocks, waits a second after contact and holds the blade through the field. It checks for full health and uses **Shift + K** from the results screen to restart on the climb, all without pointer lock.

The frame pacing test feeds the game 60 Hz and 120 Hz display timestamps rounded to tenths of a millisecond. The clock starts with 1 ms of tolerance so rounding a refresh to 16.6 ms cannot cause a repeated pose followed by two physics ticks. It still accumulates actual elapsed time and catches up after a missed frame.

The flight tests check rail and shoulder launches, grazing contacts, crown deflections, motor pulses, gravity, sound travel, crater placement and missile counts. Transport tests fire through a gap, cross a moving engine with three distinct rounds and drop a real piece of the spire onto a parked ship. The browser test checks the flight and damage data sent to WebGL, along with lift jets, shield ripples, airborne explosions and ground flashes.

`./tests/check.sh --all` runs extra fracture seeds and the original 12-person ground squad twice, checks for overlaps between settled pieces and compares the final positions and orientations of all 168 suit parts. It also re-exports the spire and six infantry configurations from PuppyCAD, checks the infantry STEP files and IR, compares the meshes byte for byte, exercises keyboard and mouse controls in a private Sway compositor, then plays the offline file through detonation, debris landings, the blade draw, the duel and redeployment in Chromium. It also checks the **K** shortcut and listens for the radio order and the squad’s footsteps in offline Web Audio.

Use `./tests/check.sh --all --gpu` to play through the mission on both hardware WebGL 2 and WebGPU. The default browser run uses WebGL 2 with SwiftShader. The browser test checks camera movement with all mouse buttons released in a standalone tab and in an embedded frame that denies pointer lock. It reads the GPU frame state to check the handoff, breakup and shock. Pixel checks cover the three helmet options, the shoulder crest, the nearest standing soldier, deployment lights, sparks, torn deck plates, smoke, the opening hatch and the outdoor combat effects. The window test uses a dummy audio device. Chromium disables audio output and renders into offline Web Audio buffers to check the engine, the direction of the first hull strike, the timing of the alarm and the delayed cannon burst. These extra checks use Python 3, Pillow, Sway, wtype, grim, Chromium and a recent Node version.

```sh
./run.sh --capture build/drop.png drop 48 1920 1080
./run.sh --capture build/breach.png drop 496 1920 1080
./run.sh --capture build/smoke.png drop 528 1920 1080
./tools/record.sh drop
./run.sh --capture build/assault.png assault 64 1920 1080
./tools/record.sh assault
./run.sh --capture build/breaker.png breaker 181 1280 720
./tools/record.sh breaker
./run.sh --capture build/inside-03.png boarding 105 1920 1080
./tools/record.sh boarding
./run.sh --capture view/encounter.png clean 13 1920 1080
./run.sh --capture view/firing-gap.png demo 91 1600 900
./run.sh --capture view/tracer.png tracer 35 1600 900
./run.sh --capture view/impact.png tracer 36 1600 900
./run.sh --capture view/splash.png tracer 48 1600 900
./run.sh --capture view/breakup.png breakup 57 1600 900
./run.sh --capture view/burst-splash.png crater 154 1600 900
./run.sh --capture view/crater.png tracer 100 1600 900
./run.sh --capture view/before.png crater 114 1600 900
./run.sh --capture view/inside.png crater 302 1600 900
./tools/record.sh crossing
./run.sh --capture view/field.png crossing 584 1600 900
./run.sh --capture view/plant.png demo 875 1600 900
./run.sh --capture view/eruption.png wreck 138 1600 900
./run.sh --capture build/distant.png distant 244 1920 1080
./run.sh --capture view/charge-crater.png pit 208 1600 900
./run.sh --capture view/collapse.png demo 1401 1600 900
./run.sh --capture view/mudfall.png mud2 95 1600 900
./run.sh --capture build/ship-hit.png crash 75 1600 900
./run.sh --capture build/first.png wreck 148 1600 900
./run.sh --capture build/second.png wreck2 148 1600 900
./run.sh --capture view/enfeil.png enfeil 808 1920 1080
./run.sh --capture view/enfeil-bay.png drop 48 1920 1080
./run.sh --capture view/enfeil-landing.png landing 96 1920 1080
./tools/record.sh blades
./run.sh --capture view/rally.png blades 718 1920 1080
./run.sh --capture view/climb.png blades 3025 1920 1080
./run.sh --capture view/ridge.png blades 4478 1920 1080
./run.sh --capture view/plain.png blades 5532 1920 1080
./run.sh --capture view/vanguard.png blades 6018 1920 1080
./run.sh --capture view/personal-shield.png blades 6166 1920 1080
./run.sh --capture view/sword-arm.png blades 6178 1920 1080
./run.sh --capture view/parry.png blades 6201 1920 1080
./run.sh --capture view/slow-thrust.png blades 6281 1920 1080
./run.sh --capture build/drill.png drill 4632 1280 720
./tools/record.sh
```

The recording script uses FFmpeg to mux a deterministic input replay and the stereo game mix into [Rain-Spire.mp4](view/Rain-Spire.mp4). It writes audio directly to a file. The 43.05-second assault recording runs from orbit to the spire collapse at 1080p60. The `blades` replay starts one second before ignition. For stills, count ticks on the full 108-second timeline. The 52-second movie keeps seconds 0–13 and 69–108. The `drill` capture counts ticks from the rally point on the practice field. It uses the same movement, block, thrust and damage rules as the mission. For a still in `demo` mode, ticks count from deployment on the ground. The 11-second `boarding` replay follows the same deployment from cameras on ships 07, 03, 05 and 04. Pass `drop`, `assault`, `breaker`, `boarding`, `crossing`, `blades`, `demo`, `wreck`, `distant`, `mud`, `breakup`, `compare`, `dodge`, `flyby` or `burst` to `./tools/record.sh` to regenerate one clip. [Tracer.mp4](view/Tracer.mp4) isolates one ordinary round and follows it at quarter speed without audio.

The eight-second `breaker` replay follows the opening volley from the ramp to both carriers and the impact on the shield. It writes `view/Shield-Breaker.mp4` at 1080p60 with stereo audio. See the [PuppyCAD export instructions](cad/README.md#shield-breaker) for the model and the game mesh.

Run `./cad/infantry.sh` to export the saved soldiers and update both crew meshes, the squad, the player's gloves and the rifle. To rebuild just the rifle and first-person arms, run `python3 tools/rifle.py`. Run `python3 cad/enfeil_rifle.py` to export the standalone PuppyCAD and GLB models. The [infantry notes](cad/README.md) cover the editable parts, poses, STEP export and offline viewer.

Run `python3 tools/lander.py` to rebuild the transport exterior and missile meshes. Run `python3 tools/transport.py` to regenerate the near and distant versions of the bay, doors and crew. Run `python3 tools/wardens.py` to rebuild the detailed guard, both reserve meshes, the field standard, ivory blade and glove. The other supporting meshes come from `tools/rifle.py`, `tools/charge.py` and `tools/squad.py`. The weather textures use NumPy in `tools/weather.py`. The optional font rebuild uses Pillow in `tools/type.py`, with Noto Sans SemiCondensed Bold and Condensed Black. Font attribution and license are in `assets/Noto-OFL.txt`.
