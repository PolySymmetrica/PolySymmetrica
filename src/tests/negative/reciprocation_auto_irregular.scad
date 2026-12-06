use <../../polysymmetrica/core/reciprocation.scad>
use <../../examples/experiments/vertex_figures/vertex_realization_fixtures.scad>

// The 4x1x2 cuboid has no common edge-tangent sphere about its natural centre.
// Automatic reciprocation must require an explicit sphere instead of guessing.
echo(ps_reciprocation_sphere_auto(ps_fixture_cuboid_4x1x2()));
