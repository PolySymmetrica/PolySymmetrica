# Face Rendering Pipeline

This note describes the supported face-local path used by the frame-and-faces
printing example. It starts after a poly descriptor has been constructed and
does not alter its topology. Face arrangements, visibility, anti-interference
shells, and proxy replay are rendering data and geometry.

## Supported Path

```text
poly descriptor
  -> place_on_faces() local context
  -> face arrangement and filled boundary
  -> positive anti-interference face region
  -> seam clearance and support sites
  -> replay caller-supplied foreign proxy geometry
```

1. `place_on_faces(...)` establishes the target face's local frame and exposes
   topology and geometry needed by the face helpers.
2. `ps_face_arrangement(...)` splits the face loop at its crossings.
   `ps_face_boundary_model(...)` derives the non-zero filled boundary, and
   `ps_face_segments(...)` returns its filled simple cells.
3. `ps_face_region_loop_shells(...)` projects filled boundary spans using
   adjacent-face geometry. These positive shells constrain face plates and
   mounting geometry through intersection.
4. `ps_face_seam_clearance_loops(...)` and
   `ps_face_seam_clearance_volume(...)` remove buried crossing regions from a
   plate. `ps_face_seam_segment_sites(...)` provides edge-like sites for
   support geometry.
5. For arbitrary caller-authored CAD, `place_on_face_foreign_proxy_sites(...)`
   replays candidate foreign face, edge, and vertex sites. The caller supplies
   the closed proxy bodies and subtracts them in its own `difference()`.
   Intrusion segments alone cannot describe arbitrary geometry after it has
   been rendered.

The integrated example is `src/examples/printing/frame-and-faces/face_plate.scad`.
It builds a face plate from positive region shells, subtracts seam-clearance
shells, then subtracts caller-supplied proxy bodies. See
[face regions](face_regions.md) and [proxy interaction](proxy_interaction.md)
for the detailed contracts.

## Helper Roles

| Role | Helpers | Meaning |
| --- | --- | --- |
| Face analysis foundation | `ps_face_arrangement`, `ps_face_boundary_model`, `ps_face_segments`, `ps_face_filled_boundary_source_edges` | Analyze a face loop and preserve filled-boundary lineage. These do not perform arbitrary 3D clipping. |
| Cut and visibility analysis | `ps_face_geom_cut_entries`, `ps_face_foreign_intrusion_records`, `ps_face_visible_segments` | Report face-plane cuts and visible face-local cells. These are useful for inspection and specialized 2D work; they do not stand in for proxy replay. |
| Active rendering helpers | `ps_face_region_loop_shells`, seam-clearance APIs, seam-site iterators | Build positive admissible regions, clear buried material, and place seam supports. |
| Active proxy layer | `ps_face_foreign_proxy_replay_sites`, `place_on_face_foreign_proxy_sites` | Identify and replay source contexts. The caller still owns the proxy geometry and boolean operation. |
| Diagnostics and experiments | `main_segments.scad`, `main_boundary_model.scad`, `main_star_face_render.scad`, `examples/experiments/face_interference/` | Compare data products and demonstrate limited constructions; these examples do not define the general punch-through contract. |

The strip cutter used by `main_star_face_render.scad` and the visible-cell mask
used by the face-interference probe are now example-local helpers. They remain
useful for comparing 2D segment constructions, but are not core punch-through
APIs.

## Separate `poly_render(...)` Path

`poly_render(...)` triangulates the structural descriptor for display. It uses
face segmentation for simple and concave faces. For self-intersecting faces,
automatic triangulation first tries the non-zero filled cells. It accepts that
mesh only when its indexed edges remain two-sided. If the semantic cells do
not form a closed edge-manifold mesh, rendering falls back to centroid fans to
preserve the source shell boundary. For example, this gives semantic triangles
for the anti-truncated tetrahedron while retaining the boundary fan for the
`{5/2}` antiprism, whose semantic cap cells create three-sided edges where
they meet the side faces. This rendering limitation is tracked in #170 and
requires a 3D face-region realization to remove safely; it does not change the
supported face-plate and proxy-replay path above.

## Scope Limits

- The face arrangement and boundary model describe 2D face regions; they do not
  regularize a 3D compound into a solid union.
- A proxy site is a replay context, not a generated collision volume.
- The caller's proxy geometry must be closed and sized for the intended
  clearance.
- Self-crossing faces do not yet receive source-vertex fan clipping in the
  anti-interference shell builder.
- Compound and indeterminate exposure cases remain governed by the explicit
  material policy in the seam-clearance APIs.
