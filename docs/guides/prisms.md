# Prisms And Antiprisms

`core/prisms.scad` provides two generators:

- `poly_prism(n=3, p=1, edge=1, height=undef, height_scale=1)`
- `poly_antiprism(n=3, p=1, edge=1, angle=0, height=undef, height_scale=1)`

Both return a standard PolySymmetrica poly descriptor object with `verts`,
`faces`, and `e_over_ir` members.

## Parameters

### Shared

- `n`: polygon side count (`n >= 3`)
- `p`: polygon step (`1 <= p < n`, and `p != n/2` when `n` is even)
  - `p=1` gives regular n-gon caps
  - `1 < p < n/2` gives star-style cap ordering `{n,p}`
  - `p > n/2` selects the retrograde source cycle. For example, `{7/4}`
    advances by `+4` (equivalently `-3`) and visits
    `[0, 4, 1, 5, 2, 6, 3]`. The finished faces are wound consistently along
    shared edges, so the two caps traverse in opposite directions.
  - non-coprime `n,p` gives a compound: `{6,2}` is represented as two
    triangular cap cycles rather than one repeated six-step loop
- `edge`: target edge length
- `height`: explicit cap-to-cap separation (if `undef`, regular default is solved)
- `height_scale`: multiplier applied to the chosen base height (`height` if supplied, else regular default)

### Antiprism only

- `angle`: additive top-ring twist offset in degrees relative to the regular antiprism twist
  - actual twist = `180*p/n + angle`
  - for `p > n/2`, the default twist uses the midpoint on the longer arc
    between the endpoints of a cap edge. The side triangles cross the
    symmetry axis, and the consistently wound cap normals point toward one
    another. `{7/4}` is the crossed heptagrammic antiprism.

## Regular defaults

### Prism

When `height=undef`, default is `height=edge`, so base edges and vertical edges match.
The rings stay aligned for every step. A `{7/4}` straight prism therefore
occupies the same geometry as `{7/3}` with the source side quads visited in
reverse order. A crossed prism with slanted side faces would require a different
top-to-bottom pairing.

### Antiprism

When `height=undef`, height is solved from:

- base ring radius: `R = edge / (2*sin(180*p/n))`
- twist: `theta = 180*p/n + angle`
- lateral edge condition for two corresponding ring vertices: `edge^2 = 2*R^2*(1-cos(theta)) + h^2`

So:

`h = sqrt(edge^2 - 2*R^2*(1-cos(theta)))`

With the default height and `angle=0`, both sets of lateral edges match `edge`.
An added twist can give the other set a different length. The automatic solve
requires a positive height. At `angle=0`, `{7/4}` has unit-edge height about `0.597408`,
while `{5/4}` cannot have equal edges and positive height. Supply `height`
to build a non-uniform crossed form in such cases.

The axis crossings belong to the source triangles. For an illustration and
reference dimensions, see [McCooey's heptagrammic crossed antiprism](https://dmccooey.com/polyhedra/HeptagrammicCrossedAntiprism.html).

## Usage examples

```scad
use <polysymmetrica/core/prisms.scad>

p0 = poly_prism(6);                  // regular hexagonal prism
p1 = poly_prism(5, height = 0.8);    // explicit height
p2 = poly_prism(5, p = 2);           // pentagrammic prism {5/2}
p3 = poly_prism(7, p = 4);           // retrograde heptagrammic prism {7/4}
p4 = poly_prism(6, p = 2);           // compound: two triangular prisms

ap0 = poly_antiprism(5);                  // regular pentagonal antiprism
ap1 = poly_antiprism(5, angle = 8);       // extra twist
ap2 = poly_antiprism(6, height = 1.0);    // explicit antiprism height
ap3 = poly_antiprism(5, p = 2);           // pentagrammic antiprism {5/2}
ap4 = poly_antiprism(7, p = 4);           // crossed heptagrammic antiprism {7/4}
ap5 = poly_antiprism(5, p = 4, height = 0.8); // non-uniform crossed pentagonal antiprism
```

Example scene:

- `src/examples/basics/main_prisms.scad`

Negative-test runners (expected to fail with assertions):

- `src/tests/negative/prism_bad_p0.scad`
- `src/tests/negative/prism_bad_half.scad`
- `src/tests/negative/prism_bad_p_ge_n.scad`
- `src/tests/negative/antiprism_crossed_no_uniform_height.scad`
- or run all negatives: `src/tests/run_negative_all.sh`

## Known rendering limitation (star faces)

For star caps (`p > 1`), faces are self-intersecting loops in 3D.  
`poly_render(...)` tries the non-zero filled face cells when triangulating. It
uses them only when the complete result has coherent winding and remains
closed; otherwise it falls back to a centroid fan to preserve the indexed
shell boundary. Some star caps, including `{5/2}`, still take the fallback
because their semantic cells do not join the side faces as a closed surface.
OpenSCAD may therefore still show unexpected filled regions for those immersed
star shells. The face-local arrangement data remains available for inspection,
but turning it into a closed semantic surface requires a 3D realization step.

Transforms preserve this topology. In particular, `poly_truncate(...)` and
`poly_rectify(...)` build vertex caps from the abstract vertex figure, so a
star vertex figure can produce a self-intersecting vertex cap. That is valid
for star-poly workflows; check those outputs with `poly_valid(p, "star_ok")`.

For face-local visual/debug output on a fallback case:

- render face-local plates from placement (`$ps_face_pts2d`) via `polygon()`/`linear_extrude`, instead of a single `polyhedron(...)` cap for those faces.

Repro/inspection scene:

- `src/examples/basics/main_star_face_render.scad`
