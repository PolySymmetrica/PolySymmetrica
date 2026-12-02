/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

// Experimental fixture constructors for vertex-figure design and regression
// probes. These are intentionally outside the user-facing models directory.

use <../../../polysymmetrica/core/duals.scad>
use <../../../polysymmetrica/core/funcs.scad>
use <../../../polysymmetrica/core/vertex.scad>

// Function: ps_fixture_rectangular_prism()
// Usage:
//   result = ps_fixture_rectangular_prism(width, depth, height);
// Description:
//   Return a centered rectangular prism with the supplied full dimensions.
//   This is an experimental fixture, not a named-solid model.
// Arguments:
//   width = full dimension along X.
//   depth = full dimension along Y.
//   height = full dimension along Z.
function ps_fixture_rectangular_prism(width=4, depth=1, height=2) =
    let(
        _width_ok = assert(width > 0, "ps_fixture_rectangular_prism: width must be positive"),
        _depth_ok = assert(depth > 0, "ps_fixture_rectangular_prism: depth must be positive"),
        _height_ok = assert(height > 0, "ps_fixture_rectangular_prism: height must be positive"),
        x = width / 2,
        y = depth / 2,
        z = height / 2,
        verts = [
            [-x, -y, -z], [x, -y, -z], [x, y, -z], [-x, y, -z],
            [-x, -y, z], [x, -y, z], [x, y, z], [-x, y, z]
        ],
        faces_raw = [
            [0, 1, 2, 3],
            [4, 7, 6, 5],
            [0, 4, 5, 1],
            [1, 5, 6, 2],
            [2, 6, 7, 3],
            [3, 7, 4, 0]
        ],
        faces = ps_orient_all_faces_outward(verts, faces_raw)
    )
    poly_make(verts, faces);

// Function: ps_fixture_cuboid_4x1x2()
// Usage:
//   result = ps_fixture_cuboid_4x1x2();
// Description:
//   Return the canonical asymmetric 4x1x2 cuboid fixture.
function ps_fixture_cuboid_4x1x2() = ps_fixture_rectangular_prism(4, 1, 2);

// Function: ps_fixture_cuboid_4x1x2_dual()
// Usage:
//   result = ps_fixture_cuboid_4x1x2_dual();
// Description:
//   Return the centered polar dual of the 4x1x2 cuboid fixture.
//   The result has octahedral topology and valence-four vertices.
function ps_fixture_cuboid_4x1x2_dual() = poly_dual(ps_fixture_cuboid_4x1x2());

function _ps_fixture_edge_site(verts, edge, t) =
    verts[edge[0]] + t * (verts[edge[1]] - verts[edge[0]]);

function _ps_fixture_face_edge_sites(face, edges) =
    [
        for (i = [0:1:len(face)-1])
            let(ei = ps_find_edge_index(edges, face[i], face[(i+1)%len(face)]))
            assert(ei >= 0, "_ps_fixture_face_edge_sites: missing source edge")
            ei
    ];

function _ps_fixture_off_center_rectification(poly, t) =
    let(
        _t_ok = assert(is_num(t) && t > 0 && t < 1, "off-centre rectification t must be between 0 and 1"),
        verts = poly_verts(poly),
        faces = poly_faces(poly),
        edges = poly_edges(poly),
        edge_faces = ps_edge_faces_table(faces, edges),
        sites = [for (edge = edges) _ps_fixture_edge_site(verts, edge, t)],
        face_cycles = [
            for (face = faces)
                _ps_fixture_face_edge_sites(face, edges)
        ],
        vertex_cycles = [
            for (vi = [0:1:len(verts)-1])
                ps_vertex_figure_edges_idx(ps_vertex_figure(poly, vi, edges, edge_faces))
        ],
        faces_oriented = ps_orient_all_faces_outward(sites, concat(face_cycles, vertex_cycles))
    )
    poly_make(sites, faces_oriented);

// Function: ps_fixture_off_center_cuboidal_cuboctahedron()
// Usage:
//   result = ps_fixture_off_center_cuboidal_cuboctahedron(t);
// Description:
//   Return an experimental cuboidal cuboctahedron made by placing one site on
//   each 4x1x2 cuboid edge. Edge endpoints are oriented by the deterministic
//   source edge order, so reversing that convention changes `t` to `1-t`.
//   `t=1/2` is the symmetric midpoint construction; other values are
//   intentionally off-centre.
// Arguments:
//   t = signed source-edge site fraction, strictly between 0 and 1
function ps_fixture_off_center_cuboidal_cuboctahedron(t=1/3) =
    _ps_fixture_off_center_rectification(ps_fixture_cuboid_4x1x2(), t);

// Function: ps_fixture_off_center_cuboidal_cuboctahedron_dual()
// Usage:
//   result = ps_fixture_off_center_cuboidal_cuboctahedron_dual(t);
// Description:
//   Return the polar dual of the experimental off-centre cuboidal
//   cuboctahedron. This is a distorted rhombic-dodecahedron topology fixture
//   whose selected valence-four vertex figures expose planarity differences.
// Arguments:
//   t = source-edge site fraction used by the cuboidal cuboctahedron
function ps_fixture_off_center_cuboidal_cuboctahedron_dual(t=1/3) =
    poly_dual(ps_fixture_off_center_cuboidal_cuboctahedron(t));
