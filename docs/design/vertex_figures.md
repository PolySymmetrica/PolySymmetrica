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

The initial implementation supports only the raw `edge_fraction` rule. It
does not infer a best-fit plane for skew points, project points onto a plane,
or change topology. In particular, status is evaluated from the `t=1`
reference loop, so `t=0` correctly produces coincident source points without
losing the figure's geometric classification. Negative `t` is retained as a
signed extension of the same rule.

The current cleanup exposes only raw `edge_fraction` realization. Centric,
radial, edge-intrinsic, and polar rules will return only after their definitions
and reference planes are explicit.

## Test fixtures

The 4x1x2 cuboid exposes unequal finite edge lengths. Its centered dual has
octahedral topology and valence-4 vertices. Use the cuboid for edge-dependent
geometry and the dual for valence-4 topology/planarity checks. Add a deliberately
skew valence-4 fixture when those two shapes cannot distinguish rules.

The reusable constructors live in
`src/examples/experiments/vertex_figures/vertex_realization_fixtures.scad`.
