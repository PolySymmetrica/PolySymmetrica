# Frame and faces printing workbench

Open `src/examples/printing/frame-and-faces/workbench.scad` to experiment with
the frame-and-faces print model. The workbench specimen is defined directly in
that file, currently as the dual of a `{7/3}` prism. Change the `poly` assignment
there when you want to work with a different polyhedron; the saved size profiles
do not select or construct the polyhedron.

The adjacent `workbench.json` contains `compact`, `standard`, and `large` size
profiles. Each profile records the frame, plate, mount, seam, socket, projection,
and overall scale dimensions in millimetres. `WB_SCALE` scales the complete
assembly, including the face plate's internal skin, pillow, and clearance
dimensions. The JSON does not select output or face indices: those remain
workbench controls in the SCAD file (`WB_OUTPUT` and `WB_FACE_INDICES`).

Choose a size profile in the Customizer parameter set selector, or load it from
the command line:

```sh
openscad -p src/examples/printing/frame-and-faces/workbench.json \
    -P standard \
    -o frame.stl \
    src/examples/printing/frame-and-faces/workbench.scad
```

The default output is the frame and its sockets. To export selected plates,
change `WB_OUTPUT` to `selected_faces` and set `WB_FACE_INDICES` in the
Customizer. Use `assembly` to preview the frame with all plates.
`WB_DEBUG_SHOW_SOURCE` overlays the source polyhedron during preview and does
not add it to the exported print geometry.

The `{7/4}` antiprism preview previously took about 12 minutes, so use a smaller
test first when changing the specimen or its transforms.
