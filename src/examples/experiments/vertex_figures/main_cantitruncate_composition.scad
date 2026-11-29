/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

// Experimental probe for issue #297. The explicit composition is retained as
// a small fixture for comparing the public operator with its component path.

use <../../../polysymmetrica/core/funcs.scad>
use <../../../polysymmetrica/core/render.scad>
use <../../../polysymmetrica/core/truncation.scad>
use <vertex_realization_fixtures.scad>

IR = 18;
CHAMFER_T = 0.08;
TRUNCATE_T = 0.14;

function _max_face_planarity(poly) =
    max([
        for (f = poly_faces(poly))
            _ps_face_planarity_err(poly_verts(poly), f)
    ]);

// Compose chamfer and selective truncation using private/WIP provenance
// lineage to identify the retained source vertices.
function _composed_cantitruncate(poly, chamfer_t, truncate_t, cap_mode) =
    let(
        chamfered = poly_chamfer(poly, t = chamfer_t),
        source_vertices = poly_source_vertex_indices(chamfered)
    )
    poly_truncate(
        chamfered,
        t = truncate_t,
        cap_mode = cap_mode,
        selected_vertices = source_vertices
    );

module _panel(poly, x, y, label) {
    translate([x, y, 0]) {
        color("gainsboro") poly_render(poly, IR, triangulate = "auto");
        echo(str(
            label,
            " verts=", len(poly_verts(poly)),
            " faces=", len(poly_faces(poly)),
            " edges=", len(poly_edges(poly)),
            " max_planarity_err=", _max_face_planarity(poly),
            " history=", poly_has_provenance(poly) ? poly_provenance_history(poly) : []
        ));
    }
}

module _compare(poly, label, y) {
    direct = poly_cantitruncate(
        poly,
        t = TRUNCATE_T,
        c = CHAMFER_T,
        style = "strict"
    );
    composed = _composed_cantitruncate(
        poly,
        CHAMFER_T,
        TRUNCATE_T,
        "planar_edge_fraction"
    );

    _panel(direct, -32, y, str(label, " public"));
    _panel(composed, 32, y, str(label, " chamfer+selected-truncate"));
}

_compare(ps_fixture_cuboid_4x1x2(), "4x1x2 cuboid", 0);
_compare(ps_fixture_cuboid_4x1x2_dual(), "dual", 32);
