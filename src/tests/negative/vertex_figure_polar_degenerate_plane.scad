use <../../polysymmetrica/core/funcs.scad>
use <../../polysymmetrica/core/vertex.scad>
use <../../polysymmetrica/core/vertex_realization.scad>
use <../../examples/experiments/vertex_figures/vertex_realization_fixtures.scad>

p = ps_fixture_cuboid_4x1x2();
verts = poly_verts(p);
fig = ps_vertex_figure(p, 0);
neighbors = [for (ni = ps_vertex_figure_neighbors_idx(fig)) verts[ni]];
realization = ps_vertex_figure_realize(
    fig,
    verts[0],
    neighbors,
    rule="polar",
    polar_plane=[[0, 0, 0], 1]
);
echo(realization);
