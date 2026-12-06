# Transforms

[Prev: Boolean print patterns](05_boolean_patterns.md) | [Index](index.md) | [Next: Prisms and antiprisms](07_prisms_antiprisms.md)

Transforms take an existing polyhedron descriptor and return a new descriptor.
The placement and printing modules from earlier chapters can then be reused on
the transformed result.

![A dodecahedron and five transformed variants](../images/generated/tutorial_06_transforms.png)

Source: [`docs/examples/tutorial_06_transforms.scad`](../examples/tutorial_06_transforms.scad)

The example starts with one base descriptor:

```scad
base = dodecahedron();
```

Each transform is a small, direct function call:

```scad
poly_truncate(base);
poly_rectify(base);
poly_chamfer(base);
poly_cantellate(base);
poly_dual(base);
```

The gallery renders those calls explicitly:

```scad
show_poly(base, -spacing, spacing / 2, "gainsboro");
show_poly(poly_truncate(base), 0, spacing / 2, "tomato");
show_poly(poly_rectify(base), spacing, spacing / 2, "gold");

show_poly(poly_chamfer(base), -spacing, -spacing / 2, "mediumseagreen");
show_poly(poly_cantellate(base), 0, -spacing / 2, "dodgerblue");
show_poly(poly_dual(base), spacing, -spacing / 2, "orchid");
```

The important habit is to keep transforms separate from placed geometry. Build
or transform the descriptor first, then pass the result into `place_on_faces`,
`place_on_edges`, `place_on_vertices`, or `poly_render`.

For the full vertex-figure vocabulary and realization-record API, see the
[vertex-figure guide](../guides/vertex_figures.md).

For star or otherwise self-crossing inputs, `poly_truncate(...)` and
`poly_rectify(...)` build vertex caps from the source vertex figure. Those caps
can legitimately be self-crossing faces. Use `poly_valid(p, "star_ok")` for
that class of output rather than convex/closed validation.

For vertices with valence greater than 3, raw same-fraction edge cuts can make
non-planar vertex caps when the incident edge lengths or directions vary.
`poly_truncate(...)` deliberately retains those raw 3D points: a realization
rule does not add faces merely to make the cap planar. Its current
`cap_mode="edge_fraction"` is a project-specific edge-dependent fractional
rule; `t=0.5` reaches half-edge points and `t=1` reaches whole-edge endpoints.
`cap_mode="edge_intrinsic"` uses a fixed distance along each incident edge
line, controlled by `edge_intrinsic_distance`, while `cap_mode="unit_edge"`
uses distance 1. Both retain actual 3D points and may produce skew
valence-greater-than-3 caps. The mode can be overridden per vertex through
`profile`.

`cap_mode="centric"` is the first plane-first rule. It chooses a normal from
the mean of the local unit-edge directions, chooses the `t=1` plane at the
requested `reference_distance`, and intersects that plane with every incident
edge line. Its cap is therefore planar when the local centre and all line
intersections are defined; it does not add corrective faces. In all modes,
`t` scales the selected reference realization from the source vertex, so
`t=0` is the degenerate source point and `t=1` is the rule's reference figure.

`cap_mode="radial"` is the dependent plane-first counterpart. It requires an
explicit parent-polyhedron centre, chooses the normal along the line from the
source vertex toward that centre, and applies the same plane/intersection
construction. It is deliberately distinct from `centric`: on an elongated or
otherwise asymmetric polyhedron, the parent-centre radial and local figure
centre directions need not agree.

`cap_mode="polar"` is driven by a reciprocation sphere. For ordinary solids,
the strict automatic choice is convenient:

```scad
poly_truncate(poly, t=0.4, cap_mode="polar");
```

For an irregular or asymmetric model, provide the sphere explicitly:

```scad
sphere = ps_reciprocation_sphere([0, 0, 0], radius);
poly_truncate(poly, t=0.4, cap_mode="polar", reciprocation=sphere);
```

The sphere drives the polar plane and the corresponding reciprocal dual. An
explicit `[normal, offset]` plane through `polar_planes_by_vert` remains a
low-level escape hatch for already-resolved geometry. `poly_dual(poly)` keeps
its default unit-edge normalization; `poly_dual(poly,
reciprocation=sphere)` preserves the sphere-defined reciprocal scale unless
`normalize=true` is requested.

Truncation overlap checks use the realized distances along each source edge,
not the raw `t` parameter. A crossing is retained as hyper-truncation only
when both endpoint cuts lie beyond the edge midpoint; a mixed crossing is
rejected because the canonical edge topology cannot represent it consistently.

`poly_rectify(...)` is classical shared-midpoint rectification, equivalent to
edge-fraction truncation at `t=0.5`. On irregular valence-greater-than-3
sources its vertex caps may be non-planar; no alternate topology-changing
style is exposed.

## API Catalogue

The deployed API docs are the catalogue view:

- [Models API](https://polysymmetrica.github.io/PolySymmetrica/dev/models/index.html)
- [Transform APIs](https://polysymmetrica.github.io/PolySymmetrica/dev/core/truncation.scad.html)
- [Dual APIs](https://polysymmetrica.github.io/PolySymmetrica/dev/core/duals.scad.html)

Transform defaults work well for regular examples. Later chapters show how
classification and profiles give finer control over mixed-family models.

[Prev: Boolean print patterns](05_boolean_patterns.md) | [Index](index.md) | [Next: Prisms and antiprisms](07_prisms_antiprisms.md)
