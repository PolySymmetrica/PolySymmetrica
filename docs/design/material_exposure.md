# Material exposure for multi-shell polyhedra

Material exposure is a local question about a face-region cell and one side of
that cell. It is not the same as face winding, topology, or the existence of a
single global outside. A simple face boundary can belong to an immersed shell,
and a face region can have a different material relationship from another
region of the same indexed face.

## Poly geometry and rendering geometry

Poly transforms produce descriptors that become input to later transforms.
Their vertices, face cycles, and topology must therefore remain geometrically
and topologically correct at the model level. A tolerance must not silently
change a poly transform into a different topology merely to make a render
easier.

Rendering helpers answer a different question. They partition faces, construct
clearance shells, and place proxy geometry so the result is practical to
render or print. Those operations may simplify features that collapse at their
working tolerance, provided the simplification is deterministic and does not
claim that the source poly itself was changed. They should handle such
degeneracies cleanly rather than fail on ordinary offsets.

The API does not assume a universal physical scale. Model coordinates may
describe centimetre-scale objects with sub-millimetre details or metre-scale
objects with larger features. Geometry-level tolerances govern numerical
validity. Rendering and clearance tolerances govern the practical detail that
their derived geometry can preserve. Keep those roles explicit at each
consumer, and do not use a rendering tolerance to rewrite a reusable poly.

## Current implementation boundary

The material-aware face partition in `segments.scad` uses oriented ray winding
when all of these conditions hold:

- the faces form one edge-connected component;
- the shared edges have coherent winding;
- every face is planar within the caller's tolerance.

For a target cell, the winding on the two sides is classified as follows:

| Winding on the two sides | Current meaning |
| --- | --- |
| `0`, non-zero | material is exposed on the target's positive side |
| non-zero, `0` | material is exposed on the target's negative side |
| non-zero, non-zero | the target is buried or immersed on both sides |
| `0`, `0` or indeterminate | no exposure decision |

When the preconditions are not met, callers retain their directional or
geometric fallback. This is intentional. The fallback must not silently turn a
compound or an immersed descriptor into one solid with one guessed outside.

## Policy vocabulary

The next implementation should distinguish these policies instead of hiding
them behind one boolean material rule.

### Signed-shell occupancy

Each closed coherent shell contributes its oriented winding. The total winding
is non-zero for material and zero for empty space. Reversing a whole shell
reverses its sign but preserves the material boundary. Reversing a nested inner
shell therefore represents a cavity when it cancels the outer shell.

This is the natural policy for a descriptor that represents oriented shells,
including an outer shell with a reversed inner cavity shell. It is also the
closest extension of the current single-component classifier.

### Union occupancy

Each shell contributes occupied space independently of its orientation. A point
is material when it is inside at least one shell. This is the natural policy
for a boolean union of disjoint or overlapping solids, but it cannot represent
a cavity merely by reversing an inner shell.

### Raw compound occupancy

Components remain independent objects. There is no single material result for
the aggregate, and consumers retain component-local or directional behavior.
This is the safe policy for intentional compounds such as `poly_prism(6, 2)`
while their seam and proxy behavior remains part of the public examples.

## Reference fixtures

These fixtures define the questions the implementation and tests must answer.

| Fixture | Signed-shell expectation | Union expectation | Initial consumer policy |
| --- | --- | --- | --- |
| Two disjoint closed cubes | Each cube has its own outside; unrelated cells remain empty | Same local result | Either policy is equivalent locally; retain signed-shell facts per component |
| Overlapping closed cubes | Oriented winding identifies cells covered by one or both shells; cancellation must be explicit | Any covered cell is occupied | Require an explicit choice; do not infer union from topology |
| `poly_prism(6, 2)` | No single shell interpretation is promised by the compound descriptor | A union would change intentional compound seams | Raw compound behavior remains available |
| Outer cube plus reversed inner cube | Inner volume is a cavity where the signed windings cancel | Inner shell is still occupied | Signed-shell for cavity-aware consumers; union only when explicitly requested |

The fixtures are deliberately stronger than a cap-shape test. The `{6/2}`
compound demonstrates that topology and material interpretation are separate,
while the nested shells demonstrate that winding orientation carries semantic
information for cavity-aware use.

## Proposed implementation boundary

The enrichment layer now provides per-edge-connected-component incidence,
closure, source/prepared winding coherence, per-face planarity, and signed
volume facts. A material classifier can use these facts rather than rebuilding
component membership from raw face lists.

The next implementation step should add the corresponding geometric
intersection facts and support signed-shell occupancy for several coherent
closed components without changing the default behavior of intentional
compounds. Union occupancy and explicit raw-compound handling should remain
separate policy choices. Touching, coincident, or unresolved ray hits must be
reported as indeterminate rather than resolved by an arbitrary fallback.

The seam-clearance and seam-segment APIs now accept an explicit
`material_policy` at their final optional argument:

- `"single_shell"` is the default and retains the existing one-component
  material rule;
- `"signed_shell"` permits several closed, coherent, planar edge components
  and evaluates their aggregate oriented winding;
- `"raw_compound"` disables material winding so the caller retains the
  directional/raw-compound fallback.

The signed-shell policy is intentionally narrow. It does not perform a mesh
union, classify a touching or coincident surface as material, or change proxy
replay topology. Those decisions require the inter-component geometric facts
and ambiguity statuses described above.

This document does not define a printable boolean-union operation. It defines
the semantic boundary needed by placement, seam-support, proxy, and visibility
consumers before such an operation could be considered.

## Clearance offset collapse

Clearance shells are derived rendering geometry and can simplify features at
their working tolerance. For a strictly convex hole, if inward offsetting
collapses a short boundary edge, the shell builder prunes that edge and
rebuilds the offset loop. If the whole loop collapses, the hole is omitted
from both cap and wall construction. These choices do not alter the source
poly or its topology.
