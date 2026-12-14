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
- optional descriptor `face_component_ids`, retained only as an explicit
  constructor hint and exposed on face facts as `component_id`;
- geometric face-crossing events when a consumer has populated them.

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
self-crossing face remains one group. A descriptor may still carry explicit
`face_component_ids` as a constructor hint where topology does not express an
intentional grouping, but transforms must not treat those values as historical
provenance. The audit and remaining cleanup are tracked in [#356](https://github.com/PolySymmetrica/PolySymmetrica/issues/356).

Construction helpers are likewise not required to enrich every input: many
constructors create a new topology, and attach/slice operations combine or
clip source polys. Their selective use of derived facts is tracked in
[#357](https://github.com/PolySymmetrica/PolySymmetrica/issues/357).

Validation must continue to respect the caller's mode and tolerances. Only
facts that are genuinely tolerance-independent should move into the
unconditional snapshot; this audit is tracked in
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
