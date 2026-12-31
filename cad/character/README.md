# Enfeil character workshop

This offline editor works on the close-up infantry used by the game. It reads
the soldier's actual gear and face from [squad.mesh](../../assets/squad.mesh)
and six identities from [roster.json](../../assets/roster.json). The
PuppyCAD assembly supplies the head loft, hair paths and underlying suit.
[The mission fittings](../../tools/enfeil.py) add each role's equipment.

## Build and play

Run from the game root. The build uses the same Flexscript compiler as
[the game](../../README.md), Python 3, NumPy and Pillow. The build script
clones the [pinned SDK](../../flexscript.lock) if `flexscript/` is absent.
If you already have that checkout, the build checks its revision and
leaves your working tree untouched.

```sh
python3 tools/character.py
python3 tools/character.py --bundle
python3 tools/character.py --play cad/character/insignia.json
```

* The first command makes `build/Character-Workshop.html` for face editing,
  `build/Enfeil-Hair.html` for hair controls and `build/Enfeil-Squad.html`
  for armour inspection.
* The second builds the editor, the stock mission and `build/Enfeil-Studio.html`.
  Open the studio and choose **Export playable mission** to download a game
  with the current edits. The downloaded file runs independently.
* The third command uses Node.js to replay [the example](insignia.json)
  and writes `build/Enfeil-custom.html`. Use a saved profile in its place to
  replay your own edits. The example sets the veteran's hair to full volume,
  widens his jaw, adds two painted lines, sculpts a cheek and subdivides
  the close-up heads once.

The editor needs WebGL 2, WebAssembly and browser compression streams.
It runs directly from a file and makes no network requests. The game can
use WebGPU or WebGL 2. Open it with `#mute` for a silent start. Both export
methods leave the original meshes, portraits and assembly intact.

## Edit a head

| Control | Effect |
| --- | --- |
| Identity and Shape | Set jaw width, cheekbones, nose depth, eye spacing and brow lift in millimetres. Each portrait keeps its own values. |
| Sculpt | Inflate, carve or smooth the shared head. Depth applies per stamp. The workshop limits total displacement to 12 mm from the original point. |
| Paint | Add colour to the active portrait. Brush radius is in texture pixels. A stamp that would cross the edge of a portrait is rejected. |
| Hair | Set **Volume** for the selected face. Drag to turn or send a gust through the hair. Increase **Wetness** to compress the crown and draw the wisps together. **52 guides** marks pinned roots in cyan and free ends in gold. Max tip offset measures the largest displacement of a physical guide tip, in millimetres. |
| ¼ speed, Freeze and .pcad ↓ | Slow playback to catch a gust. Freeze the hair, turn the head to inspect a bend or **Step** one physics tick. Download the current paths as 52 editable PuppyCAD sweep features. **Resume** or a new gust restarts the simulation. |
| Expression | Preview a blink or move the weighted jaw through eight degrees. The jaw pose is baked into the shared mesh. Blinking remains animated in play. |
| Subdivide | Toggle one Loop pass from 7,976 to 31,904 triangles per close face. Use Mesh to see the triangulation. |
| Undo and Redo | Replay whole brush gestures. Ctrl or Command + Z undoes a stroke. Add Shift to redo. |
| Reset | Reset the chosen identity, hair volume, jaw and view. Brush history is retained. Reload the page for a clean set of heads. |

Drag to orbit, or hold Shift while dragging in Sculpt and Paint. With the
viewport focused, use the arrows to turn, + and − to zoom and Home to
reset the camera. The helmet, material view, weather, camera and blink
slider are preview controls. Equipment and weather in play follow the
mission. Switch the framing to **Armour**, **Full kit** or **T-pose**
to see the rest of the suit. The reference pose unfolds the existing
arms and opens the gloves. In play the hands grip their weapons.

In **T-pose**, choose **PNG ↓** to save a 2880 × 1000 sheet of the active
character. The front, both sides and back share one orthographic scale
and one instant of the hair simulation. Each export uses the current
face, surface and helmet settings and leaves your camera where it was.

The six portraits share a head topology. Rukan is bald.
The remaining five styles use the same
scalp paths with different curl, sweep and volume. Add `#hair` to the
studio URL to start on the hair controls.

**Save** stores a version 2 JSON profile with six sets of face parameters
including `volume` (0–100, default 80 for older profiles),
the selected index, jaw pose, subdivision flag and up to 256 brush stamps
grouped by gesture. A sculpt stamp is in the neutral head's local space.
A paint stamp uses normalized atlas coordinates in millionths and a packed
RGBA colour. [The adapter](adapter.mjs) validates the profile before replay.
Version 1 profiles are transferred to the new atlas using each portrait's
eye line and scale. The leader and veteran exchange indices, and Rukan
and Izem start with the supplied defaults. Profiles contain no executable code.

The separate `Enfeil-guides.pcad` snapshot contains one 0.6 mm diameter
sweep per physical guide in head-local space. Each uses five points, Y up
and +Z forward. It stores a single pose without the scalp, the follower
locks or animation. The diameter makes the paths visible in PuppyCAD.
Opening the snapshot needs the existing PuppyCAD pipe sweep feature.

## How it fits together

1. [The importer](../../tools/heads.py) reconstructs the CAD loft, samples
   extra rings around the eyes, mouth and nose, separates the lid margins
   and fits curved eye surfaces and ears. It joins the CAD hair pieces into
   52 root-to-tip paths. The 225 free locks use 13 rings each, with one
   primary lock per path. From an off-centre whorl, six overlapping curls
   follow each path towards the hairline. A broad tuft, a narrower lock
   and a flyaway share each curl. The 936 ribbons use 16 pairs of edge
   vertices each.
2. [The workshop](workshop.flex) compiles to WebAssembly. It calls
   [Flexscript CAD](https://github.com/J45k4/flexscript/blob/3b882585963560ef09a2f32350de7565281f8ec0/libs/cad/characters.md) for indexed
   surfaces, UVs, painting, sculpting, an eyelid key, two-bone skinning,
   subdivision and hair guides. A depth-tested pick recovers the neutral
   position or texture coordinates, even with the jaw posed. Save and
   export use the same operations as the live view.
3. [The runtime](../../game/hair.flex) steps independent guides for the
   exposed heads at 60 Hz. Each guide has five points. A moving local frame
   supplies gravity and head acceleration, with crosswind and increasing
   drag in rain. A sphere approximates the scalp. The leader's plait and
   Izem's scarf each have a separate, heavier guide, anchored to the
   upper back with a rounded collision proxy. These two guides animate
   in the workshop and game and are separate from the scalp export.
   Nearby strands clump together in rain. The simulation omits individual
   hair contacts, fluid droplets and separate beard dynamics.
4. [The shared shaders](../../game/shaders/groom.flex) interpolate guide
   displacement, lift the crown, rotate the lock normals and carry the fibre
   direction into lighting. The [CAD shader helpers](https://github.com/J45k4/flexscript/blob/3b882585963560ef09a2f32350de7565281f8ec0/libs/cad/groom-shader.flex)
   generate extra fine fibres from the ribbon width, a stable seed and a
   copy number. The editor uses seven per ribbon in the face view, ten
   when zoomed in and three in the armour view and on the exported sheets.
   In the editor and outdoors, each fine strand faces the camera. Its
   opacity follows its projected width so the curve stays visible between
   pixel centres. The cabin reserves alpha for contact shadows.
   [In play](../../game/fibres.flex), the number falls from seven to zero
   by 2.8 m. Four packed displacements per guide fit in the existing rear
   passenger uniform block. Hair uses the same 32-byte vertex stride as the
   armour. The main portrait [shader](../../game/shaders/identity.flex)
   handles shape, texture mapping and the eyes in both views.
5. [The baker](bake.mjs) rebuilds just the close facial skin when needed.
   It preserves the suit header, collision boxes, joint pivots, gear, guide
   data and distant crew. The game stores each new face alongside its
   original gear in one mesh with 32-bit triangle indices.

Run `./tests/check.sh --all --gpu` to validate CAD reimport, native and
WebAssembly physics, GPU bindings, the editor, the exported mission and
both browser renderers. The SDK's [surface tests](https://github.com/J45k4/flexscript/blob/3b882585963560ef09a2f32350de7565281f8ec0/libs/cad/tests/character.flex)
and [guide tests](https://github.com/J45k4/flexscript/blob/3b882585963560ef09a2f32350de7565281f8ec0/libs/cad/tests/groom.flex) can also run independently.
