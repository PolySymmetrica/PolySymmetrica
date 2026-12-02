# Cantitruncation Notes

This is a working note for the direct cantitruncation construction. The
operator preserves shared source incidence: it does not add a separate cap
loop or connector faces to make a vertex figure planar.

## API

```scad
poly_cantitruncate(
    poly,
    t=undef,
    c=undef,
    profile=undef,
    cleanup=false,
    eps=1e-8,
    len_eps=1e-6,
    cleanup_eps=1e-8
)
```

- `t` controls edge-point placement from each original vertex. `t=0` is the
  source vertex and `t=0.5` is the edge midpoint; values outside `[0, 1]`
  provide anti-/hyper-variants.
- `c` controls the face and edge offsets. If both `t` and `c` are `undef`,
  the regular-base trig solver supplies defaults; otherwise the explicit
  controls and profile are used.
- `profile` supports direct face `c`, edge `c`/`de`, and vertex `t`/`c`
  overrides. See `profile.md`.
- `cleanup` and `cleanup_eps` request structural cleanup after construction.

## Topology

The construction has three shared-site families:

1. `2n`-gonal face cycles from face-edge sites.
2. Quadrilateral edge cycles from the same face-edge sites.
3. `2 * valence` vertex cycles from the same sites (a hexagon at a trivalent
   source vertex).

The vertex cycles are the direct source-incidence figures. They may be skew on
irregular inputs. This is intentional: a planarity rule must choose the plane
and then realize the figure without silently changing topology. The current
cleanup slice therefore exposes no alternate planarized style or cap mode.

These vertex cycles are an operator-specific doubled face-incidence figure:
they are not the ordinary source-edge-ray vertex figure used by
`ps_vertex_figure_realize()` for truncation. The two constructions therefore
must not be conflated merely because both produce a face near each source
vertex.

## Solvers

`solve_cantitruncate_trig(poly, face_idx=0, edge_idx=undef)` supplies `[t, c]`
for regular bases. For mixed face families, the dominant-family helpers return
per-face-family and per-edge-family profile rows; they improve a selected
family but do not make every direct vertex cycle planar.

## Example

```scad
base = poly_rectify(octahedron());
rows = solve_cantitruncate_dominant_edges_profile_rows(base, 4);
p = poly_cantitruncate(base, t=0, c=0, profile=rows);
poly_describe(p, detail=3);
```

`poly_describe(..., detail=3)` is useful for inspecting the planarity error of
each resulting face. A non-zero error on an irregular direct vertex cycle is a
geometric property of the shared-site construction, not evidence that hidden
cap faces should be inserted.
