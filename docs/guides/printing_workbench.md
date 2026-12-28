# Frame and faces printing workbench

Open `src/examples/printing/frame-and-faces/workbench.scad` to experiment with
the frame-and-faces print model. Its Customizer parameters select a prism or
antiprism, a dual, the size, an output, selected face indices, and the plate,
mount, seam, and socket dimensions. Dimensions are in millimetres before the
`WB_SCALE` multiplier, which scales the complete assembly including the face
plate's internal skin, pillow, and clearance dimensions.

The checked-in `workbench.json` contains three named presets for the dual of a
`{7/3}` prism. `dual_prism_7_3_frame` emits the frame and its sockets.
`dual_prism_7_3_face_0` emits plate 0, and `dual_prism_7_3_assembly` previews
the frame with all plates. Choose a preset in the Customizer parameter set
selector, or load one from the command line:

```sh
openscad -p src/examples/printing/frame-and-faces/workbench.json \
    -P dual_prism_7_3_frame \
    -o frame.stl \
    src/examples/printing/frame-and-faces/workbench.scad
```

Replace the preset name with `dual_prism_7_3_face_0` to export the selected
plate. Keep the preset JSON with the SCAD file so the model identifier,
constructor values, scale, output selection, face indices, and all dimensions
travel together, including the projection cap and debug-overlay setting.

For another supported prism family, set `WB_MODEL`, `WB_N`, and `WB_STEP` in a
new preset. For a custom constructor or transform, add a named case to
`_workbench_poly()` and include every new constructor parameter in the preset.
Use `WB_OUTPUT = "assembly"` to preview the complete frame with all plates,
`"frame"` for the socketed frame, or `"selected_faces"` for the faces listed in
`WB_FACE_INDICES`. `WB_DEBUG_SHOW_SOURCE` overlays the source polyhedron during
preview and does not add it to the exported print geometry.
