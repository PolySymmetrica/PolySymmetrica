/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

// Experimental visualization for issue #295. The fixture constructors are
// intentionally not registered in the public model aggregates.

use <../../../polysymmetrica/core/render.scad>
use <../../../polysymmetrica/core/placement.scad>
use <../../../polysymmetrica/core/vertex.scad>
use <vertex_realization_fixtures.scad>

IR = 18;
CAP_T = 0.30;

module _cap(color_name) {
    color(color_name)
        linear_extrude(height = CAP_T, center = true)
            polygon(points = ps_xy(ps_current_vertex_figure_points(t = 0.28, cap_mode = "edge_fraction")));
}

module _fixture_panel(poly, x, label) {
    translate([x, 0, 0]) {
        color("gainsboro")
            poly_render(poly, IR, triangulate = "auto");

        // Keep the panel focused on one vertex so the realization differences
        // remain legible. The selected vertex is part of the fixture contract.
        place_on_vertices(poly, IR, indices = 0) {
            _cap("tomato");
        }

        echo(str(label, " vertex=0: raw edge-dependent fractional figure"));
    }
}

_fixture_panel(ps_fixture_cuboid_4x1x2(), -32, "4x1x2 cuboid");
_fixture_panel(ps_fixture_cuboid_4x1x2_dual(), 32, "dual");
