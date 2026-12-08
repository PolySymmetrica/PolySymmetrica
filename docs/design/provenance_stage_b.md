# Provenance Stage B: propagation contract and operator inventory

This note defines the next provenance phase without making provenance public or
turning it into a second topology model. It is an implementation planning note
for [#291](https://github.com/PolySymmetrica/PolySymmetrica/issues/291), with
the initial inventory tracked by [#333](https://github.com/PolySymmetrica/PolySymmetrica/issues/333).

## Boundary and non-goals

Provenance remains private and WIP. It answers where current vertices and faces
came from and which semantic operation produced them. The face cycles remain
the sole topology authority; edges are always derived from current face cycles.

Stage B does not:

- define or repair geometry;
- add faces, edges, or other topology merely to preserve lineage;
- expose the private record layout as an application ABI;
- make internal construction steps into public operation history;
- use provenance to infer arbitrary geometric identity after a compound merge.

An operator that cannot yet preserve a provenance-bearing input must reject it
with an explicit operator-specific assertion. Silently dropping lineage is not
an acceptable intermediate state.

## Current descriptor contract

Library-produced poly descriptors have a `provenance` member. It is an object
for provenance-bearing descriptors and `undef` for raw descriptors. The
envelope contains aligned current vertex and face records plus semantic
history. Current indices are not persistent identities; root references and
derivation events carry ancestry across remapping.

The current Stage-A record vocabulary and access boundary are documented in the
[provenance data model](../reference/provenance_data_model.md).

## Minimum propagation contract

Every topology-changing operator that accepts provenance must produce aligned
records for exactly the output vertices and faces:

1. Every output vertex receives the merged lineage of the construction inputs
   that define it, plus a private derivation event. An unchanged source vertex
   retains its source record.
2. Every output face receives the merged lineage of the current elements in
   its output cycle, plus a private face event. Removed faces have no output
   record; split faces inherit the source record and receive a split event.
3. Vertex deduplication, face filtering, face splitting, vertex compaction,
   and winding normalization remap the aligned records in lockstep with the
   geometry.
4. Derived edge queries continue to use current face cycles and endpoint/face
   lineage. No edge record table is introduced.
5. A public transform contributes one semantic history record. Internal site
   construction remains element lineage, not additional public history.

Where an output element has multiple geometric contributors, multiple roots and
events are valid. Provenance must not assume a one-to-one source/current map.

## Operator inventory

| Operator/family | Current behavior | Stage-B requirement | Priority |
| --- | --- | --- | --- |
| `poly_chamfer`, `poly_truncate`, `poly_rectify` | Stage-A aware; site transform kernel preserves vertex/face lineage and history | Maintain coverage while the shared contract evolves | Regression guard |
| `poly_cantellate`, `poly_cantitruncate`, `poly_snub` | Stage-A aware; direct site topology and operation-specific face remapping are implemented | Audit event vocabulary and edge/face cases; no composition-based semantics | Regression guard |
| `poly_cleanup`, `poly_fix_winding`, `ps_finalize_poly` | Preserve and remap aligned records through merges, filtering, triangulation, compaction, and winding | Make the remapping contract reusable by all new operators | Regression guard |
| `poly_dual` | Explicitly rejects provenance-bearing input | Map source faces to dual vertices and source vertices to dual faces; preserve roots/history and the explicit reciprocal coordinate system | First implementation |
| `poly_cap_loops` | Explicitly rejects provenance-bearing input | Add cap-face lineage from the boundary and record the cap operation without inventing source topology | First implementation |
| `poly_delete_faces` | Explicitly rejects provenance-bearing input | Drop selected face records; preserve remaining face/vertex records; delegate optional caps through the supported cap mapping | First implementation |
| `poly_slice` | Explicitly rejects provenance-bearing input | Map retained faces and generated cut vertices/faces from crossing source elements; define cap/slice events | First implementation |
| `poly_attach` | Explicitly rejects provenance on both inputs | Introduce source namespaces/compound roots and define attachment history before propagation | Separate compound design |
| `poly_make`, `poly_cleanup` helpers, transform kernel | Already accept explicit aligned provenance and validate record counts | Centralize remapping helpers and prevent new ad hoc record construction | Infrastructure |
| constructors (`poly_prism`, `poly_pyramid`, etc.) | Create new raw geometry; no source poly is supplied | Remain raw roots unless a future explicit source/provenance parameter is added | Not Stage B |
| solver/preparation helpers | May rebuild temporary raw descriptors internally; they do not return transformed polys | Do not treat temporary solver descriptors as propagation boundaries; preserve provenance if a helper later returns a poly | Audit only |
| queries (`poly_boundary_loops`, classification, face frames, rendering) | Read geometry/topology and do not return topology-changing polys | No propagation required; do not add provenance dependencies without a semantic use case | Not Stage B |

## Compound namespaces

Current root references use local source labels such as `['vertex', index]` and
`['face', index]`. This is sufficient for a single source poly but ambiguous
when two independent inputs are combined. Before implementing `poly_attach`,
define a private source token with an explicit namespace, for example a stable
operation-local input identifier plus element kind and index. The namespace
must be opaque to callers and must not rely on current array positions alone.

Attachment must also specify whether coincident geometry from different input
namespaces merges into one current element with multiple roots, or remains
distinct because the output topology keeps it distinct. Geometry decides the
merge; provenance records the resulting multiple ancestry.

## Test matrix

The implementation tickets should add focused tests in this order:

### Contract and infrastructure

- raw descriptors remain lazy (`provenance=undef`);
- aligned record counts are rejected by `poly_make`;
- vertex/face compaction and winding remapping preserve record alignment;
- merged vertices carry all contributing roots and a merge event;
- removed and triangulated faces carry the documented lineage;
- unsupported operators assert by name rather than dropping provenance.

### Dual

- cube with provenance: source faces become dual-vertex roots and source
  vertices become dual-face roots;
- irregular/off-centre reciprocal input preserves the explicit coordinate
  system and provenance independently of normalization;
- dual-derived edge queries use the resulting face cycles, not a stored edge
  map;
- semantic history contains one `dual` operation.

### Open-mesh and slicing operations

- deleting faces preserves surviving face/vertex records;
- capping records the new cap face as derived from its boundary sources;
- slicing maps crossing vertices to both incident source endpoints/faces and
  records generated cut faces;
- cleanup after each operation preserves the same lineage.

### Compound attachment

- each input receives a distinct source namespace;
- same-index vertices/faces from independent inputs do not collide in lineage;
- geometric coincidence may merge current vertices while retaining both roots;
- attachment contributes one semantic history record and does not expose the
  internal alignment construction as separate public operations.

Existing Stage-A transform tests remain the regression baseline throughout.

## Proposed implementation order

1. Extract and test reusable remapping helpers around the existing transform
   and cleanup paths.
2. Implement dual mapping, since its face/vertex reversal is a distinct and
   well-bounded contract.
3. Implement deletion/capping and slicing, sharing boundary/cut lineage
   helpers where their semantics genuinely overlap.
4. Design and implement namespaced compound provenance for attachment.
5. Expand read-only queries only after the preceding lineage semantics are
   stable and have concrete consumers.

Each step should have its own focused issue and must keep raw descriptors and
the existing Stage-A behavior unchanged.
