# Private enriched-poly derived facts

Poly descriptors remain the public data model: immutable objects with `verts`,
`faces`, and `e_over_ir`. Faces are the topology authority; edges and other
relationships are derived from face cycles.

`src/polysymmetrica/core/enriched_poly.scad` provides a private immutable
snapshot of reusable facts for one descriptor. It is an implementation record,
not a second public poly descriptor and not a provenance/history system.

## What the snapshot contains

The intrinsic layer currently carries:

- source vertices and faces, plus outward-oriented face cycles for geometric
  consumers;
- canonical edges, edge-to-face incidence, face-to-edge indices, and
  vertex-to-face/edge incidence;
- face groups and per-face group labels derived from indexed face/vertex
  topology;
- per-face, per-edge, and per-vertex intrinsic geometry facts;
- geometric face-crossing events when a consumer has populated them.

The snapshot also carries a deliberately small `structural_facts` bundle:

- face-cycle arities and whether each cycle repeats an index;
- exact edge-to-face incidence counts;
- the edge indices with one incident face (boundary candidates) or more than
  two incident faces (overfull candidates).

These are facts about the indexed record and do not take an epsilon or a
validation mode. They are safe to reuse, but they are not complete validity
verdicts: an operation must still decide what an incidence count means for
its policy. In particular, a closed result requires more than every edge
having two incident faces.

The per-face `planarity_error` and `self_intersection_count` values remain
diagnostic geometric measurements made with the enrichment tolerances. They
must not be turned into unconditional `planar` or `simple` flags.

Crossing events remain geometric observations. A consumer decides whether an
event is a foreign intrusion, seam, support, visibility boundary, or volume
feature. A crossing does not become an edge, vertex, or adjacency relationship
automatically.

## Transform contexts

Transform operators may wrap an enriched snapshot in a private transform
context. The context combines the shared facts with the oriented faces,
coordinate-preserving `poly0`, face normals, and the other views needed by that
operator. Internal helpers receive the same context instead of rebuilding the
same topology and vertex-fan facts.

The context is scoped to one operation chain:

```text
public poly operation
  -> build context for the input descriptor
  -> reuse it through internal helpers and parameter solvers
  -> return an ordinary public poly descriptor
```

Whenever an operation changes vertices, faces, or their index mapping, the old
context is stale and must not be reused. The next operation must rebuild it for
the new descriptor. Public descriptors must not acquire hidden mutable caches.

The current transform migration covers truncation, rectification,
cantellation, cantitruncation, and snub solving. Chamfer currently performs one
base preparation and has no repeated matching consumer, so adding an eager
enrichment there would add cost without reducing work.

## Boundaries and open semantics

The unconditional intrinsic snapshot does not contain placement-scale values,
transform parameters, cap/rule results, visibility or shell results,
classification results whose meaning depends on options or tolerance, or
validation verdicts whose meaning depends on mode or epsilon.

Current component groups are derived from indexed face/vertex topology. They
are operation-local facts: geometric crossings do not join groups, and a
self-crossing face remains one group. Component labels are not stored on
public descriptors and do not represent historical provenance. The derivation
and its placement consumers are tracked in [#356](https://github.com/PolySymmetrica/PolySymmetrica/issues/356).

Construction helpers are deliberately selective about enrichment. The #357
audit found no current migration that justifies paying for the full intrinsic
snapshot:

| Helper family | Repeated work | Decision |
| --- | --- | --- |
| `poly_boundary_loops`, `poly_delete_faces`, `poly_cap_loops` | Directed boundary-edge matching and immediate face-list changes | Keep direct; the boundary calculation is operation-specific and the old snapshot is stale as soon as faces are deleted or caps are added. |
| `poly_slice` | One clipping pass over each input face | Keep direct; enrichment would calculate unrelated vertex/edge facts before producing a new topology. |
| `poly_attach` | Selected-face frames and mean edge lengths, plus per-copy scaled frames | Keep direct; the per-copy scale still requires fresh frames, and a full snapshot does not replace the lightweight attachment calculations. A small frame cache could be revisited if profiling identifies this as a hotspot. |
| `poly_elongate`, `poly_gyroelongate`, `poly_rotunda` | One selected-face measurement, followed by a generated belt or slice | Keep direct; the input is consumed once and the result has new topology. |
| `poly_pyramid`, `poly_cupola` and similar parameterized constructors | No source poly to enrich | No enrichment applies. |

The general rule is: enrich when several consumers reuse the same intrinsic
facts within one operation chain; do not enrich merely because a helper accepts
a poly. Every construction result must be enriched afresh if a later operation
needs those facts. The audit and decision are recorded in
[#357](https://github.com/PolySymmetrica/PolySymmetrica/issues/357).

Validation continues to respect the caller's mode and tolerances. The #358
audit found that the structural incidence bundle above is the useful reusable
subset; the validator itself should not consume a cached mode verdict. The
following remain policy-dependent and are intentionally recomputed by direct
validation: non-zero edge lengths, planarity, self-intersection, winding,
outward orientation, convexity, and the combined `struct`, `closed`,
`star_ok`, and `convex` results. This audit is tracked in
[#358](https://github.com/PolySymmetrica/PolySymmetrica/issues/358).

## Stellations

The model must remain usable for self-crossing and stellated geometry:

- an ordered face cycle is not necessarily its realized boundary;
- multiple source cycles/components must retain source identity;
- multiple face crossings must remain separate events;
- broad-phase optimizations must preserve the complete event set;
- local arrangements may promote crossings into nodes, spans, cells, or
  supports only as an explicit realization step.

These constraints are why enrichment is a shared facts layer, not a shortcut
that silently turns geometric intersections into topology.
