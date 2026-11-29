# Vertex-figure realization and topology

This is an internal design note for the vertex-realization work tracked by
[#295](https://github.com/PolySymmetrica/PolySymmetrica/issues/295).

## Governing invariant

Faces are semantic topology. A face creates edges, vertices, placement targets,
and provenance events. Therefore a planarity or vertex-figure option must not
add corrective or infill faces merely to make another generated face planar.

A transform may create the faces required by its mathematical operation. A
vertex-figure option may choose the geometric realization of those generated
vertices, after which the existing face cycles determine the resulting edges
and faces.

If the requested geometric constraints cannot be satisfied by that topology,
the implementation must either retain the named skew realization or fail
clearly. It must not silently introduce a second layer of topology.

## Abstract figure versus realization

The incident faces and edges around a source vertex provide an abstract cyclic
incidence structure. A realization then assigns geometry to that structure.
These are separate decisions:

- edge-intrinsic realizations follow incident edge rays and may be skew;
- planar edge realizations derive a plane and intersect the incident rays;
- centric realizations use a plane normal derived from the local figure;
- radial or poly-centroidal realizations use a source-polyhedron direction;
- dependent half-edge realizations use edge-dependent points such as
  midpoints.

The names and supported set are provisional. Existing `cap_mode` names are
local implementation vocabulary, not a stable public API, and may be removed
or renamed as this design settles.

The conceptual distinction follows Guy Inchbald's discussion of intrinsic,
dependent, polar, abstract, and morphic vertex figures:

<https://www.steelpillow.com/polyhedra/vertex_figures/VertexFigures.html>

## Parameters and intersections

For a realization based on a source vertex and incident rays, `t` or its
operator equivalent should determine the signed position of the realization
plane or figure along those rays. The actual cap vertices are intersections of
that realization with the relevant edge lines or face-plane constraints.

This naturally permits anti-, hyper-, and quasi-truncation when the signed
intersections remain meaningful. Degenerate intersections, parallel rays,
crossed point order, and collapsed cycles require explicit geometric policy;
they must not be disguised by adding connector facets.

## Test fixture

The 4x1x2 cuboid is a compact asymmetric source with three unequal incident
edge lengths at each vertex. Its centered polar dual has octahedral topology
and irregular valence-4 vertices. These two shapes make complementary fixtures:

- the cuboid tests unequal edge-dependent geometry;
- the dual tests polar-coherent planar behavior at irregular valence four;
- both have simple planar source faces and are easy to render consistently.

The experimental constructors live beside the visualization in
`src/examples/experiments/vertex_figures/vertex_realization_fixtures.scad`.
They are not registered in the public model aggregates.
