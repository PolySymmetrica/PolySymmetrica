# Private enriched-poly derived facts

Poly descriptors remain the public data model: immutable objects with `verts`,
`faces`, and `e_over_ir`. Faces are the topology authority; edges and other
relationships are derived from face cycles.

`src/polysymmetrica/core/enriched_poly.scad` provides a private immutable
snapshot of reusable facts for one descriptor. It is an implementation record,
not a second public poly descriptor and not a provenance/history system.

## What the snapshot contains

The intrinsic layer currently carries:

- source vertices and face cycles, plus the prepared cycle views described
  below;
- canonical edges, edge-to-face incidence, face-to-edge indices, and
  vertex-to-face/edge incidence;
- face groups and per-face group labels derived from indexed face/vertex
  topology;
- edge-connected shell components with face/edge membership, closure, source
  and prepared winding coherence, per-face planarity, and signed-volume facts;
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

## Winding and face character

Constructors own the winding of the cycles they create. For an ordinary
embedded shell this means coherent cycles with OpenSCAD's clockwise outward
winding. A crossed antiprism seeds each component from its lower cap and
propagates across shared edges. `poly_make()` preserves the supplied cycle
order. Explicit `poly_fix_winding()` preserves the seed of each edge-connected
component and checks all edge constraints after propagation. It allows open
boundaries and rejects inconsistent or overfull edges.

Placement and transform preparation use `faces_oriented` and its cached
frames. Their geometric convention follows those prepared cycles. The
enrichment builder uses seed-coherent cycles for inputs with detected
self-crossing face boundaries or where the source-side heuristic applies.
For other inputs it uses the embedded-shell orientation helper. Use the
source face cycle with `ps_face_frame()` when the supplied traversal itself is
the reference. A placement frame's local +Z follows the prepared cycle and
can disagree with the exposed material side of an immersed face region.

`faces_material` retains the supplied cycles when the source-side heuristic
accepts them. The heuristic compares face normals with the direction from the
poly centre. It is used for cases such as negative truncation where the source
sides and the coherent topology have different uses. Region exposure and
one-sided seam or proxy decisions use the local arrangement and shell
intersections. They can vary within one face.

Keep face character as independent derived facts. Arity and index incidence
are exact. Planarity, proper boundary crossings and convex or reflex turns
have a tolerance and a projection. A simple convex cap can belong to an
immersed shell. A star outline can be simple and concave, while a star polygon
can cross itself. A bow-tie's signed area can cancel even when it encloses
regions. Retrograde describes a signed traversal step relative to a reference
ordering. The face's cycle geometry and its shell relationships answer
different questions.

### Orientation caller audit

| Consumer | Required winding or geometry | Current boundary |
| --- | --- | --- |
| Transform preparation and cantitruncate solvers | Same cycles, edge IDs and face-frame normals | Both use the operation context. The solver measures its reference inter-radius about the edge-midpoint centre. |
| Dual | Face planes for poles, coherent vertex fans for dual cycles | Pole coordinates are invariant under reversing a planar source cycle because the normal and signed distance reverse together. The dual constructs new cycles and still uses the global output orientation helper. |
| Attach and slice | Attach needs mating surfaces with a meaningful outside. Slice clips directed cycles and caps boundary loops | Attach explicitly orients its inputs. Open slice output preserves the repaired seed. A completed cap introduces new cycles that may need orientation. |
| Transform output, including snub | Consistent cycles for a newly assembled shell, or source-side conventions for specifically immersed operations | Global output orientation uses a coherent per-face origin result when available, then signed volume for closed coherent components. The separate semantic branch remains a per-face origin heuristic. |
| Render triangulation | Directed triangle mesh preserving face boundaries | Auto mode checks planarity, projected boundary self-crossings and mixed turns. It prefers semantic filled-cell triangles when the complete mesh remains edge-manifold; otherwise star centroid fans preserve the indexed boundary. Output orientation is a display path, and its result is insufficient to determine printable material regions. |
| Validation | Check the supplied descriptor according to the requested mode | `closed` checks edge incidence and winding plus proper self-crossings within a face. It does not test foreign-face intersections or establish that the shell is embedded. `star_ok` allows inconsistent winding. The convex check's current volume sign is aggregate, so it cannot certify every disconnected component's orientation. |

The global orientation helper uses the signed volume of each closed,
coherently wound edge component as a fallback. Coherence is necessary for
that calculation and does not establish embedding. For example, the
cap-seeded {7/4} antiprism has positive algebraic volume in the right-hand
convention, so applying the helper would reverse it. The {7/6} antiprism
can pass the current `closed` check because its caps have simple boundaries.

### Shared boundary crossing query

Face-frame side selection, validation, and the face arrangement share a
proper boundary crossing test. The test accepts intersections of
nonadjacent edges strictly inside both segments. It uses a relative
tolerance for the sine of the crossing angle and for the fraction of each
edge excluded near its endpoints. Vertex touches and collinear overlaps
are separate cases. The indexed query uses an orthogonal projection onto
the supplied normal's plane. The arrangement already has face-local XY
coordinates and adds a separate length tolerance when merging nodes.

Enrichment counts crossings on the source boundary once at its intrinsic
tolerance and uses the result for both orientation preparation and
`face_geometry.self_intersection_count`. A reversal does not change the
number of crossings. On a skew face the count describes the projection.
Validation's distance from the first vertex's plane and placement's
distance from a mean plane in rendered units remain distinct measurements.

Keep arrangements and foreign-face intersections on demand. Consumers
can reuse a projected crossing or turn fact when their reference plane and
tolerance agree. `poly_classify()` family grouping is independent of these
geometry predicates.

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

Truncation, rectification, cantellation, cantitruncation and snub solving
share this preparation path. Chamfer builds the same context once for its
base preparation so it follows the same cycle and frame contract.

## Boundaries and open semantics

The unconditional intrinsic snapshot does not contain placement-scale values,
transform parameters, cap/rule results, visibility or shell results,
family classifications, or validation verdicts whose meaning depends on mode
or epsilon.

Current topology component groups are derived from indexed face/vertex
incidence. The separate edge-connected shell component groups are derived from
shared indexed edges and include closure and winding facts. Both are
operation-local facts: geometric crossings do not join groups, and a
self-crossing face remains one group. Component labels are not stored on
public descriptors and do not represent historical provenance. A material
consumer must choose which component relation it needs rather than treating
these two groupings as interchangeable. The derivation and its placement
consumers are tracked in [#356](https://github.com/PolySymmetrica/PolySymmetrica/issues/356)
and [#378](https://github.com/PolySymmetrica/PolySymmetrica/issues/378).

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
