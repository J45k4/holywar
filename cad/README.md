# Infantry in PuppyCAD

[Open the editable project](infantry.pcad) and select one of the six assemblies. Each figure is full size in millimetres, feet down on the XY plane. The sealed figure stands about 1.80 m tall. The machine in [spire.pcad](spire.pcad) uses a separate 1:100 scale.

## Battle of Enfeil

| Front | Profile | Back |
| --- | --- | --- |
| ![Sealed armour and short sword](../view/Atreides.png) | ![Shoulder layers and close backplate](../view/Atreides-side.png) | ![Rain harness and red crest](../view/Atreides-back.png) |

**Atreides** has a sealed helm. **Atreides scout** raises the visor. **Assault veteran** leaves the head uncovered. All three share the high collar, overlapping shoulder shells, inset breastplate, tapered waist, fitted spine and arm guards. The shoulder span is about 602 mm. The outer backplate sits 187 mm behind the body centreline. [Atreides STEP](Atreides.step) contains the sealed assembly.

The game issues this armour to all twelve soldiers on the ground and all eight passengers in each of the seven transports. The blue eyes and individual faces vary independently of the plates. A wet surface shader adds rain beads, scratches and sky reflections. The game has its own articulated weapons and grip poses.

## Desert studies

**Fremen**, **Fremen filter** and **Fremen patrol** share a separate water recovery suit. The three head options are a hood with a nose tube, a mask and a lowered hood. [View the hooded figure](../view/Fremen.png) or open the [Fremen STEP assembly](Fremen.step). The hood, hoses, pumps, water reservoir and desert garments stay in the CAD library and inspection file. The Enfeil game meshes exclude this equipment.

## Inspect or edit

From the repository root, run `python3 tools/armoury.py` to make just the offline viewer. Open `build/Infantry.html` in a browser with WebGL 2. Drag to turn a figure. Shift-drag or right-drag to pan. Scroll or pinch to zoom. Select a solid to highlight it and read its occurrence name. The view buttons frame the head, chest, back or whole figure. Switch assemblies to compare them from the same angle.

For changes to the game, edit [infantry.pcad](infantry.pcad) in PuppyCAD. Set `PUPPYCAD` to the native executable if it is outside the sibling checkout and not on PATH. The following commands export the saved geometry, verify it and refresh the browser game.

```sh
./cad/infantry.sh
python3 tests/cad.py
python3 tools/web.py
```

The exporter also writes the text IR, both faceted STEP assemblies and the offline viewer. The browser game and the inspection file are independently portable. Only the game includes the face atlas and animation.

**Running `./cad/infantry.sh --design` replaces the edited project** with the Python tailoring patterns. Save a copy before doing this. The design combines sketch lofts, revolved seals, Bézier shoulders, convex plate and fitting tools, and closed meshes for the sculpted surfaces. Repeated parts share their definition. In the supplied design 963 part definitions supply 1,187 distinct mounted solids across the six assemblies. The STEP files contain individually closed solids. The pieces overlap at joints and attachment points, as expected for a game figure.

## Geometry and animation

* Keep the occurrence IDs when changing a part. They store the joint, equipment layer, smoothing threshold and mount number. Occurrence names can change and must remain unique within each assembly. Shared occurrences use the same transform across assemblies.
* [The importer](../tools/import_infantry.py) checks matching faces along every edge and positive volume for each unique placed 3MF object. It reverses the neutral arm positions, converts to metres and binds the geometry to the game skeleton. The transport grip uses a second sleeve pose. The distant crew uses a simplified version of the same tailoring patterns.
* The native CAD face has separate eyes, lids, brows and lips. In the game the face is a sculpted surface with a [four-face texture](../concept/fremen-faces.png) made for the squad. The [generation prompt](../concept/fremen-faces.prompt.txt) is included. To reproduce the raw pixels, run `ffmpeg -v error -y -i concept/fremen-faces.png -f rawvideo -pix_fmt rgba assets/fremen.rgba` from the repository root.
* Collision uses fourteen moving boxes per soldier. A falling passenger uses a torso and two hinged legs until a hit separates the pieces. For a substantial change in silhouette, review the bounds in [squad.py](../tools/squad.py) and [ejection.flex](../game/ejection.flex).

## Costume references

The angular shoulders and visor draw on [Keith Christensen’s concept studies](https://dunenewsnet.com/2021/11/concept-artist-keith-christensen-shares-his-surreal-experience-working-on-dune-movie/) and [production costume photographs](https://nerdist.com/article/dune-first-look-easter-eggs-breakdown/). The separate desert design uses the [costume designers’ account of the water recovery system](https://www.wired.com/video/watch/wired-news-and-science-dune-costume-designers-break-down-dunes-stillsuits). The figures and fittings were built for this project.
