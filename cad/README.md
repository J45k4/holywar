# Infantry in PuppyCAD

[Open the editable project](infantry.pcad) and select one of the six assemblies. Each figure is full size in millimetres, feet down on the XY plane. The sealed figure stands about 1.80 m tall. The machine in [spire.pcad](spire.pcad) uses a separate 1:100 scale.

## Battle of Enfeil

Run `python3 cad/enfeil_squad.py` from the repository root to create `build/Enfeil-Squad.pcad`. Open the project in PuppyCAD and switch between the squad leader, veteran, recruit, Kesra, Rukan and Izem. Each is a full-size assembly with individually selectable plates, fasteners, clothing and equipment. The exporter reopens the project and checks every placed solid before replacing the output.

The six front, side and rear character sheets and the two paintings in the Enfeil pack were image references. [The equipment patterns](../tools/enfeil.py) fit the saved infantry bodies and supply the game, dropship, workshop and CAD export. The CAD figures have a neutral stance and simple solid colours. The [character workshop](character/README.md) shows the fitted silhouettes, facial expressions, hair fibres and weathered finishes. Edit the base geometry in [infantry.pcad](infantry.pcad) and the mission fittings in the patterns. Save changes to the generated inspection project under a new name to retain them across builds.

## Base armour

| Front | Profile | Back |
| --- | --- | --- |
| ![Sealed armour and short sword](../view/Atreides.png) | ![Shoulder layers and close backplate](../view/Atreides-side.png) | ![Rain harness and red crest](../view/Atreides-back.png) |

**Atreides** has a sealed helm. **Atreides scout** raises the visor. **Assault veteran** leaves the head uncovered. All three share the high collar, overlapping shoulder shells, inset breastplate, tapered waist, fitted spine and arm guards. The shoulder span is about 602 mm. The outer backplate sits 187 mm behind the body centreline. [Atreides STEP](Atreides.step) contains the sealed assembly.

The game uses the joint placements and inner garments from these assemblies. Enfeil's outer shells and personal equipment replace the original chest, shoulder and back pieces on the close rigs. A wet surface shader adds rain beads, scratches and sky reflections. The game has its own articulated weapons and grip poses.

## Desert studies

**Fremen**, **Fremen filter** and **Fremen patrol** share a separate water recovery suit. The three head options are a hood with a nose tube, a mask and a lowered hood. [View the hooded figure](../view/Fremen.png) or open the [Fremen STEP assembly](Fremen.step). The hood, hoses, pumps, water reservoir and desert garments stay in the CAD library and inspection file. The Enfeil game meshes exclude this equipment.

## Inspect or edit

From the repository root, run `python3 tools/armoury.py` to make just the offline viewer. Open `build/Infantry.html` in a browser with WebGL 2. Drag to turn a figure. Shift-drag or right-drag to pan. Scroll or pinch to zoom. Select a solid to highlight it and read its occurrence name. The view buttons frame the head, chest, back or whole figure. Switch assemblies to compare them from the same angle.

For changes to the game, edit [infantry.pcad](infantry.pcad) in PuppyCAD. Set `PUPPYCAD` to the native executable if it is outside the sibling checkout and not on PATH. The following commands export the saved geometry, verify it and refresh the browser game.

```sh
./cad/infantry.sh
python3 cad/enfeil_squad.py
python3 cad/enfeil_rifle.py
python3 tests/cad.py
python3 tools/character.py --bundle
```

The exporter also writes the text IR, both faceted STEP assemblies and the offline viewer. The browser game and the inspection file are independently portable. Only the game includes the face atlas and animation.

**Running `./cad/infantry.sh --design` replaces the edited project** with the Python tailoring patterns. Save a copy before doing this. The design combines sketch lofts, revolved seals, Bézier shoulders, convex plate and fitting tools, and closed meshes for the sculpted surfaces. Repeated parts share their definition. In the supplied design 963 part definitions supply 1,187 distinct mounted solids across the six assemblies. The STEP files contain individually closed solids. The pieces overlap at joints and attachment points, as expected for a game figure.

## Enfeil rifle

The [prop generator](../tools/rifle.py) extrudes the side profiles, bevels the edges and adds the top channel, sight marks and fittings. Run `python3 tools/rifle.py` from the repository root to regenerate `assets/rifle.mesh` and the separate first-person `assets/sleeve.mesh`. The [scene](../game/scene.flex) uploads the rifle once and reuses the whole mesh at every distance. Suit joint 12 carries it through the field, cabin and debris poses. The cell finish identifies the part that moves during a first-person reload.

Run `python3 cad/enfeil_rifle.py` to write `build/Enfeil-Rifle.pcad` and `build/Enfeil-Rifle.glb`. The exporter checks the game mesh byte for byte and opens the saved assembly in PuppyCAD to verify its 297 closed solids. The GLB keeps the game's Y-up coordinates, normals and colours and groups the parts into seven named sections. Edit the profiles in the generator to change all three outputs together.

## Shield breaker

The [shield breaker](../tools/breaker.py) is an exterior game prop. Its tapered shell, pale shoulder collar, open carry arch, recessed hand well, support grip and amber emitter use the same [profile tools](../tools/profiles.py) as the rifle.

Run both commands from the repository root after changing the design.

```sh
python3 tools/breaker.py
python3 cad/shield_breaker.py
```

The first command writes `assets/breaker.mesh`. The two palm positions, emitter centre, mass and collision bounds travel with the mesh. The [carrier poses](../game/breakers.flex) use the same attachment points to aim, brace, recoil and lower the prop.

The second command checks the mesh byte for byte and exports `build/Enfeil-Shield-Breaker.pcad` and `build/Enfeil-Shield-Breaker.glb`. PuppyCAD reopens all 322 closed solids. The GLB preserves the same surface geometry in nine named sections with a separate emissive finish. Run `python3 tests/cad.py` to check the assembly and compare its GLB with the game mesh.

Open the assembly in PuppyCAD and use **Views** to switch between **Overview**, **Profile**, **Emitter**, **Grip**, **Crown** and **Handle**. To start directly on the overview, run `puppycad --view-mode build/Enfeil-Shield-Breaker.pcad`.

## Geometry and animation

* Keep the occurrence IDs when changing a part. They store the joint, equipment layer, smoothing threshold and mount number. Occurrence names can change and must remain unique within each assembly. Shared occurrences use the same transform across assemblies.
* [The importer](../tools/import_infantry.py) checks matching faces along every edge and positive volume for each unique placed 3MF object. It reverses the neutral arm positions, converts to metres and binds the geometry to the game skeleton. The field and transport crews share the same arm pivots and grip. The distant crew uses a simplified version of the same tailoring patterns.
* The native CAD face has separate eyes, lids, brows and lips. [The close-up importer](../tools/heads.py) resamples the head loft, splits the moving lid margins, shapes the ears and uses the CAD hair paths as physical guides. The [portrait atlas](../concept/enfeil-six.png) was generated from the six character references. Each face has a 512 × 512 tile. To reproduce the raw pixels, run `ffmpeg -v error -y -i concept/enfeil-six.png -f rawvideo -pix_fmt rgba assets/fremen.rgba` from the repository root.
* Use the [character workshop](character/README.md) to edit those heads and export an offline mission. A saved profile records the surface edits independently of the PuppyCAD assembly. The guide solver, subdivision, sculpting, UV paint, skinning, modifiers and shape keys live in [Flexscript CAD](https://github.com/J45k4/flexscript/blob/3b882585963560ef09a2f32350de7565281f8ec0/libs/cad/characters.md).
* Collision uses fourteen moving boxes per soldier. A falling passenger uses a torso and two hinged legs until a hit separates the pieces. For a substantial change in silhouette, review the bounds in [squad.py](../tools/squad.py) and [ejection.flex](../game/ejection.flex).

## Costume references

The angular shoulders and visor draw on [Keith Christensen’s concept studies](https://dunenewsnet.com/2021/11/concept-artist-keith-christensen-shares-his-surreal-experience-working-on-dune-movie/) and [production costume photographs](https://nerdist.com/article/dune-first-look-easter-eggs-breakdown/). The separate desert design uses the [costume designers’ account of the water recovery system](https://www.wired.com/video/watch/wired-news-and-science-dune-costume-designers-break-down-dunes-stillsuits). The figures and fittings were built for this project.
