# Vertex figures and realization rules

PolySymmetrica separates a vertex figure into two things:

1. An abstract figure: the cyclic incidence around a source vertex, including
   which source edge corresponds to each figure point.
2. A realization rule: the geometric plane, scale, and 3D point on each
   corresponding edge line.

This distinction matters for transforms. The realization rule controls where
the required vertex figure lies; it does not choose topology and never adds
faces to repair planarity. Faces remain the topology authority.

The terminology follows [Guy Inchbald's vertex-figure
classification](https://www.steelpillow.com/polyhedra/vertex_figures/VertexFigures.html).
The public API currently spells the realization selector `cap_mode`; it is a
geometric rule, not a cap topology or styling mode.

## The supported rules

| API rule | Inchbald category | `t=1` reference | Planarity |
| --- | --- | --- | --- |
| `edge_fraction` | Project-specific edge-dependent figure | Each finite incident edge endpoint (`t=0.5` is half-edge) | Raw points; may be skew |
| `edge_intrinsic` | Intrinsic edge-intrinsic figure | `reference_distance` along every incident edge ray | Raw points; may be skew |
| `unit_edge` | Intrinsic unit-edge special case | Distance `1` along every incident edge ray | Raw points; may be skew |
| `centric` | Intrinsic centric figure | `reference_distance` along the local centric plane | Planar when defined |
| `radial` | Dependent radial figure | `reference_distance` along the parent-centre radial plane | Planar when defined |
| `polar` | Polar figure | The explicit reciprocation sphere's polar plane | Planar when defined |

`edge_fraction` is not Inchbald's edge-intrinsic or unit-edge figure. It uses
the same fraction of each finite source edge, so unequal edge lengths can
produce a skew loop. `edge_intrinsic` and `unit_edge` similarly place points
independently on edge rays and do not project them into a plane.

The other three rules choose a plane first and intersect every corresponding
edge line with it. They therefore produce a planar figure when the selected
plane and all intersections are defined. A parallel edge line, an undefined
local or radial normal, or a degenerate polar construction is an explicit
failure; it does not trigger projection or topology repair.

## `t` and the reference plane

`t=0` places every realized point at the source vertex. `t=1` means the rule's
reference figure, not a universal geometric distance. Negative and extended
values are signed continuations of the same construction and are useful for
anti- and hyper-truncation where the transform permits them.

For plane-first rules, if `P` is the source vertex, `n` is the unit normal,
and `r` is the signed normal offset at `t=1`, the selected plane is:

```text
n · (x - P) = t r
```

The realization record retains the absolute `t=1` plane as `[n, h]`, meaning
`n · x = h`, even when `t=0` makes all current points coincident. This keeps
the rule's orientation and reference geometry available to callers.

## Pure realization API

Get the abstract correspondence first, then realize it:

```scad
edges = poly_edges(poly);
edge_faces = ps_edge_faces_table(poly_faces(poly), edges);
figure = ps_vertex_figure(poly, vertex_idx, edges, edge_faces);
neighbors = [
    for (ni = ps_vertex_figure_neighbors_idx(figure))
        poly_verts(poly)[ni]
];

realization = ps_vertex_figure_realize(
    figure,
    poly_verts(poly)[vertex_idx],
    neighbors,
    t = 0.4,
    rule = "radial",
    parent_center = [0, 0, 0], // replace with the model's explicit centre
    reference_distance = 1
);

points = ps_vertex_realization_points(realization);
status = ps_vertex_realization_status(realization);
plane = ps_vertex_realization_t1_plane(realization);
```

Use `ps_vertex_realization_t1_points(realization)` when the reference figure
itself is needed. For a raw rule, `plane` and `normal` are undefined when the
reference loop is skew; inspect `status` rather than inventing a best-fit
normal.

For a polar rule, supply the metric authority explicitly for irregular or
off-centre geometry:

```scad
sphere = ps_reciprocation_sphere([0.1, 0, 0], 1);
realization = ps_vertex_figure_realize(
    figure,
    poly_verts(poly)[vertex_idx],
    neighbors,
    t = 0.4,
    rule = "polar",
    reciprocation = sphere
);
```

`reciprocation="auto"` (or omitted where supported by the high-level helper)
requires an exact common edge-tangent sphere. Provide an explicit sphere when
the model is irregular, asymmetric, or intentionally off-centre. Keep the
sphere, source vertices, and polar planes in the same coordinate system.

## Transform usage and topology

`poly_truncate(..., cap_mode=...)` consumes realized points while retaining
its direct source-face and source-vertex cycles. A rule cannot add connector,
belt, infill, or duplicate faces to make a cap planar. `poly_rectify(...)`
remains classical shared-midpoint rectification; it is not a planarization
style and does not split shared edge sites.

The same invariant applies to the other direct-incidence transforms. Their
face families and source correspondence are part of the operation; a vertex
realization rule only supplies geometry for the sites the operation already
requires. Use `poly_valid(..., "star_ok")` for supported self-crossing raw
figures rather than treating skew or self-crossing geometry as a request for
implicit repair.

## Fixtures and visual diagnostics

The reusable experimental fixtures are in
[`vertex_realization_fixtures.scad`](../../src/examples/experiments/vertex_figures/vertex_realization_fixtures.scad):

- the 4x1x2 cuboid exposes unequal finite edge lengths;
- its centered dual supplies simple valence-4 topology;
- the dual of an off-centre cuboidal cuboctahedron supplies a distorted
  rhombic-dodecahedron case where raw valence-4 figures can visibly skew.

The visual regression case
[`vertex_figure_realizations.scad`](../../src/tests/regression/cases/placement/vertex_figure_realizations.scad)
shows the actual 3D points, source-edge rays, selected planes, and normal
cylinders. It is a diagnostic view: the rendered lines and markers are not
additional polyhedron topology.

See also the generated [vertex API](../api/index.md) and the
[vertex-figure design note](../design/vertex_figures.md) for record details
and implementation constraints.
