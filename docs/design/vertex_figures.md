# Vertex figures and realization rules

This is an internal design note for the vertex-realization work tracked by
[#302](https://github.com/PolySymmetrica/PolySymmetrica/issues/302).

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
- a `t=1` plane `[normal, d]` when those reference points are planar, together
  with the normal and `"planar"` status; otherwise it reports `"skew"` and
  leaves the normal and plane undefined.

The implementation supports raw `edge_fraction`, fixed-distance
`edge_intrinsic`, and its fixed-distance-one alias `unit_edge`. It does not
infer a best-fit plane for skew points, project points onto a plane, or change
topology. In particular, status is evaluated from the `t=1` reference loop,
so `t=0` correctly produces coincident source points without losing the
figure's geometric classification. Negative `t` is retained as a signed
extension of each rule.

The current cleanup exposes no centric, radial, or polar rule yet; those will
return only after their definitions and reference planes are explicit.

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

The fixture constructor and pure realization assertions belong with this
contract work in #304. A rendered `poly_truncate(...)` regression should wait
for the transform-consumer work in #303: otherwise the snapshot would merely
cement the current raw non-planar cap behavior before the new plane-selection
rules are wired in. A temporary visual probe is still useful now to validate
the geometry and camera choice.

The reusable constructors live in
`src/examples/experiments/vertex_figures/vertex_realization_fixtures.scad`.
