# Vertex figures and realization rules

This is the implementation design note for the vertex-realization work tracked
by [#302](https://github.com/PolySymmetrica/PolySymmetrica/issues/302). The
user-facing summary is the [vertex-figure guide](../guides/vertex_figures.md).

## Governing invariant

Faces are semantic topology. A face creates edges, vertices, placement targets,
and provenance events. A realization rule therefore chooses geometry for the
required vertex figure; it never adds corrective, connector, belt, or infill
faces.

If the requested geometric constraints cannot be satisfied by the transform's
canonical topology, the implementation retains the named skew realization or
fails clearly. It does not silently introduce a second layer of topology.

## Vocabulary

The incident faces and edges around a source vertex provide an abstract cyclic
vertex figure. A metric realization assigns geometry to that structure.

The intended vocabulary follows Guy Inchbald's classification:

- **abstract vertex figure**: cyclic incidence without metric geometry;
- **intrinsic**: local rules, including edge-intrinsic/unit-edge and centric;
- **dependent**: parent-polyhedron or finite-edge rules, including half-edge,
  whole-edge, and radial;
- **polar**: a rule derived from explicit reciprocal sphere/quadric geometry;
- **skew** and **projected**: properties of a realization or representation,
  not topology-repair modes.

See [Inchbald's Vertex Figures](https://www.steelpillow.com/polyhedra/vertex_figures/VertexFigures.html).

The current raw `edge_fraction` rule is deliberately project-specific: it uses
the same fraction along each finite incident edge, so `t=0.5` reaches the
half-edge points and `t=1` reaches the whole-edge endpoints. It is not the
edge-intrinsic/unit-edge rule and may be skew.

The `edge_intrinsic` rule instead chooses a fixed distance along every
incident edge line. Its `reference_distance` is the distance at `t=1`; `t`
scales that reference figure from the source vertex. `unit_edge` is the fixed
distance-one special case. Neither rule projects or planarizes a skew result.

The `radial` rule is dependent on an explicit parent-polyhedron centre. Its
normal is the centre-to-vertex radial line, oriented from the source vertex
toward the parent centre so positive `t` moves into the parent solid. At
`t=1`, the plane is one `reference_distance` from the source vertex along that
normal, and every incident edge line is intersected with that plane. The
parent centre is retained in the realization record; it is never inferred from
the local vertex figure. A source vertex coincident with the supplied centre
therefore fails clearly rather than falling back to centric or raw geometry.
If the radial line happens to coincide with an incident edge, that is valid:
the selected plane intersects that aligned edge at its signed reference
distance. A line perpendicular to the selected plane is the actual geometric
failure, and is rejected explicitly.

The `polar` rule is defined by a reciprocation sphere, represented by
`ps_reciprocation_sphere(center, radius)`. The sphere is the shared metric
authority for the reciprocal dual and every polar vertex figure. The
high-level `ps_vertex_figure_points(...)` and `poly_truncate(...)` helpers
resolve `reciprocation="auto"` (or omitted reciprocation) strictly when an
exact common edge-tangent sphere exists; irregular models must provide an
explicit sphere. `ps_vertex_figure_polar_plane_from_face(...)` and the raw
`polar_plane` argument remain available for already-resolved low-level
geometry. The plane may be on either signed side of the source vertex, but it
must not pass through the source and no incident edge line may be parallel to
it. `t=1` is exactly the sphere-derived polar plane; intermediate `t` values
interpolate between the source vertex and its edge-line intersections with
that plane.

## Planarity contract

Planarity is not implied merely by choosing a named non-raw rule. The crucial
distinction is whether a rule chooses points independently on the incident
edge lines, or chooses one reference plane first and obtains all points by
intersecting that plane with the lines.

| Rule | Planar by construction? | Construction |
| --- | --- | --- |
| `edge_fraction` | No | Independent equal fractions on the finite edge rays; this is the raw project-specific rule. |
| `edge_intrinsic` / `unit_edge` | No, in general | Independent fixed distances on the edge rays; irregular figures can be skew. |
| `centric` | Yes, when defined | A plane normal is chosen from the local vertex-figure centre, then the plane intersects every incident edge line. |
| `radial` | Yes, when defined | A plane normal is chosen from the parent-centre-to-vertex radial, then the plane intersects every incident edge line. |
| `polar` | Yes, when defined | An explicit reciprocal sphere/quadric supplies the polar plane, which intersects the incident geometry. |

Thus `edge_intrinsic` and `unit_edge` remain valid raw geometric figures, but
they must report `skew` when their points do not share a plane. They must not
invent a normal or silently project the points. A transform that requires a
planar cap must use a plane-first rule or fail clearly.

For a plane-first rule, the realization chooses the signed `t=1` plane before
constructing points. If the source vertex is `P`, the unit normal is `n`, and
the signed normal offset at `t=1` is `r`, the plane at any nonzero `t` is:

```text
n · (x - P) = t r
```

Each ordered point is the intersection of that plane with its corresponding
source-edge line. This makes the resulting vertex figure planar by
construction while retaining the source-edge correspondence. `t=0` is the
degenerate figure at `P`; the rule's normal and reference plane remain part of
the realization record so the geometric classification is not lost. The
record's plane is stored as `[n, h]` for the absolute plane equation
`n · x = h`; at `t=1`, `h = n · P + r`.

The plane-first rules also need explicit failure behavior. A local or radial
normal may be undefined, an incident edge line may be parallel to the chosen
plane, or a polar reciprocal construction may be non-real or degenerate. These
cases assert or return an explicitly documented failure; they do not trigger
projection or topology repair.

## Parameters and intersections

`t=0` is the source vertex. Other values describe signed movement along the
chosen realization, including anti- and hyper-truncation where meaningful.

## Realization contract (#304)

`ps_vertex_figure(...)` returns only the abstract cyclic correspondence. The
metric layer is `ps_vertex_figure_realize(...)` in
`core/vertex_realization.scad`. It returns a named-accessor record containing:

- the rule identity and original abstract figure, including ordered source-edge
  and neighbor correspondence;
- the source point, ordered neighbor points, signed requested `t`, and actual
  3D realization points;
- the exact reference points at `t=1`;
- a `t=1` plane `[normal, h]` using the absolute equation `normal · x = h`
  when those reference points are planar, together
  with the normal and `"planar"` status; otherwise it reports `"skew"` and
  leaves the normal and plane undefined.

The realization is an OpenSCAD object with named members for these values;
callers should use the `ps_vertex_realization_*()` accessors rather than
depending on its private schema. Likewise, `ps_reciprocation_sphere()` returns
an object containing the explicit `center` and `radius`. These records preserve
the metric inputs and outputs without turning points, normals, planes, or edge
pairs into larger record types.

The implementation supports raw `edge_fraction`, fixed-distance
`edge_intrinsic`, its fixed-distance-one alias `unit_edge`, and the
plane-first `centric`, `radial`, and `polar` rules. The radial rule requires an
explicit parent-polyhedron centre; the polar rule accepts an explicit
reciprocation sphere or a precomputed reciprocal plane. It does not infer a
best-fit plane for skew
points, project points onto a plane, or change topology. In particular, status
is evaluated from the `t=1` reference loop, so `t=0` correctly produces
coincident source points without losing the figure's geometric classification.
Negative `t` is retained as a signed extension of each rule.

## Test fixtures

The 4x1x2 cuboid exposes unequal finite edge lengths. Its centered polar dual
has octahedral topology and valence-4 vertices, so it remains useful as a
baseline for correspondence and ordinary edge-dependent geometry. It is not a
strong discriminator for the valence-4 planarity rules: its selected raw
figures can still be planar.

The stronger experimental fixture is the dual of an off-centre rectification
of an asymmetric cuboid: an off-centre cuboidal cuboctahedron produces a
distorted rhombic dodecahedron. At the midpoint (`t=1/2`) the construction
provides the symmetric baseline. At an explicitly oriented `t=1/3` (or the
endpoint-reversed `t=2/3`) the four points around a suitable dual vertex should
form a visibly skew quadrilateral. That makes the raw edge-dependent figure,
the chosen reference plane, and any radial/centric alternative easy to compare.
The edge orientation must be part of the fixture definition; it must not be
inherited accidentally from face winding.

The fixture constructor, pure realization assertions, and rendered diagnostic
case now implement this contract. The regression image is intentionally a
diagnostic view of points, source-edge correspondence, selected planes, and
normals; its markers are not part of the transform topology. Transform-specific
face-count and topology tests remain with the transform work items.

The reusable constructors live in
`src/examples/experiments/vertex_figures/vertex_realization_fixtures.scad`.
