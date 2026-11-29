# Cantitruncation Notes

This document captures current cantitruncation behavior, parameterization, and the non‑grid (trig) solvers. It is a working note, not final user documentation. Solver implementations live in `core/solvers.scad`.

## Parameterization

`poly_cantitruncate(poly, t=undef, c=undef, profile=undef, cleanup=false, style="strict", cap_mode=undef, eps=1e-8, len_eps=1e-6, cleanup_eps=1e-8)`

- **t** controls edge‑point placement along each original edge.
  - `t=0` at original vertices, `t=0.5` at mid‑edge.
  - `t<0` / `t>1` are allowed (anti/hyper).
- **c** controls the chamfer-stage face-plane shift (`d_f = -c * ir`). The
  implementation converts that offset to the equivalent per-face chamfer
  fraction; the chamfered edge structures then provide the edge expansion part
  of the composition.
If both `t` and `c` are `undef`, the trig solver is used **only for regular bases** (single face size + single edge length). Otherwise it falls back to `_ps_truncate_default_t(poly)` and `c=0`.

Both `style="strict"` and `style="planarized"` now use the same composition:

1. Chamfer the source polyhedron.
2. Use private provenance to identify the retained original source vertices.
3. Apply `poly_truncate` only at those vertices, using the selected cap mode.

The intermediate source-face and edge-face cycles are preserved. No corrective
or connector faces are added to make a cap planar; all final topology is
induced by the composed transform operators.

## Components & Current Limitations

The output face arities follow the composition rather than the old combined
site builder: source faces retain their arity, chamfer edge faces retain their
intermediate arity, and selected source vertices receive truncation caps.
Faces and edges remain derived from the final face cycles.

Current limitations:
- `style` is retained for migration and is currently a no-op.
- Edge-scoped `c/de` profile rows are not mapped by the composed operator and
  are reported as unsupported. Face and vertex profile rows are supported.
- Collapsed, crossing, and impossible retained-vertex intersections still need
  explicit policy and diagnostics for anti-/hyper-/quasi-truncation cases.
- The dominant-edge solver still produces legacy edge profile rows; those rows
  are currently ignored by `poly_cantitruncate` while this API is being
  redesigned.

## Trig Solver (regular bases)

`solve_cantitruncate_trig(poly, face_idx=0, edge_idx=undef)` returns `[t, c]` directly:

- Let **φ** be the interior angle of the selected face.
- Let **α** be the angle between outward normals of two adjacent faces.
- Let **a** be the original edge length.

Closed‑form:

```
t = 1 / (2 * (1 + sin(φ/2)))
d_f = (1 - 2t) * a / (2 * sin(α/2))
c = |d_f| / ir
```

This avoids any grid search for regular bases (cube, dodecahedron).

## Dominant‑Family Solver (mixed face sizes)

For bases with multiple face families (e.g. cuboctahedron), one global `c` cannot keep all vertex faces planar. Use the dominant‑family path:

- `solve_cantitruncate_dominant(poly, dominant_size)`
  - returns `[t, c_by_size]`
  - `c_by_size` is a list of `[face_size, c]` pairs.

- `solve_cantitruncate_dominant_edges(poly, dominant_size)`
  - returns `[t, c_by_size, c_edge_by_pair]` for the legacy solver path.

- `solve_cantitruncate_dominant_edges_profile_rows(poly, dominant_size)`
  - returns legacy `profile` rows (no tuple), including:
    - one global vertex row for `"t"`
    - face rows for family `"c"`
    - edge rows for pair-family `"c"` (currently unsupported by the composed
      cantitruncate operator)
  - use with the operator only when the returned rows are filtered to face and
    vertex rows.

## Inspecting Planarity

Use `poly_describe(poly, detail=3)` to echo `max_plane_err` per face. This is the max distance of a face’s vertices from its best‑fit plane (0 means perfectly planar).

## Example (cuboctahedron)

```
base = poly_rectify(octahedron()); // cuboctahedron
sol = solve_cantitruncate_dominant_edges(base, 4); // squares dominate
rows = ps_cantitruncate_profile_rows(base, sol[1], 0, sol[2]);
p = poly_cantitruncate(base, t=sol[0], c=0, profile=rows);
```

## Usage Examples

### Regular base (trig solver)
```
p = poly_cantitruncate(hexahedron()); // defaults to trig solver for regular bases
```

### Dominant family (mixed faces)
```
base = poly_rectify(octahedron()); // cuboctahedron
rows = ps_cantitruncate_profile_rows(base, [[4, 0.2]], 0.05); // face rows only
p = poly_cantitruncate(base, t=0, c=0, profile=rows);
```

### Source-vertex caps
```
p = poly_cantitruncate(tetrakis_hexahedron(), t=0.2, c=0.1, style="planarized");
```

### Per-vertex cap mode
```
p = poly_cantitruncate(
    tetrakis_hexahedron(),
    t=0.2,
    c=0.1,
    profile=[["vert", "id", 0, ["cap_mode", "edge_fraction"]]]
);
```

### Inspect planarity
```
poly_describe(p, detail=3); // shows max_plane_err per face
```

See also `profile.md` for the shared family-parameter schema used across operators.
