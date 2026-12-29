# Frame and faces quickstart

Open [`main_demo.scad`](../../src/examples/printing/frame-and-faces/main_demo.scad)
in OpenSCAD and use the Customizer to choose a polyhedron, output, and overall
scale. The defaults are a cube frame at the standard size.

- **Cube** and **Dual of {7/3} prism** are the starter models.
- **Frame with sockets** exports the edge frame, mounts, and plate sockets.
- **Face plate 0** exports the matching plate for the current model and scale.
- **Overall scale** is a multiplier on the complete assembly. The base
  placement inter-radius is 20 mm.

The Atut is available from the printing workbench: set `WB_MODEL` to
`"wb_atut"`. The workbench's `WB_OTHER_MODELS` list extends the shared
catalogue with locally defined models.

To print a matching set, export the frame and then export the face plate with
the same model and scale. For custom face indices, detailed dimensions, or
debug overlays, use the [printing workbench](printing_workbench.md).

## Which side is exposed?

Placement uses face-local coordinates: local `+Z` follows the placed face
normal, and local `-Z` is the opposite direction. The API's `side="exposed"`
means the side of a face region that borders empty space; `side="material"`
means the side toward the solid material. On a simple convex face these are
usually local `+Z` and `-Z`, respectively. On crossed or retrograde shapes, the
exposed side can differ from region to region. The frame's mount ring belongs
on the material side so it meets the printed plate.

These visual regression fixtures show the direction markers, face regions, and
mount positions for an atut and a retrograde antiprism:

| Atut | Retrograde `{7/4}` antiprism |
| --- | --- |
| ![Atut face material-side fixture](../../src/tests/regression/baselines/openscad/face_regions/face_plate_material_side_00_atut_t_neg05.png) | ![Retrograde antiprism face material-side fixture](../../src/tests/regression/baselines/openscad/face_regions/face_plate_material_side_01_retro_7_4_side.png) |

Source: [`face_plate_material_side.scad`](../../src/tests/regression/cases/face_regions/face_plate_material_side.scad).
For an ordinary convex face shell, see the
[basic printing tutorial](../tutorials/03_basic_printing.md).
