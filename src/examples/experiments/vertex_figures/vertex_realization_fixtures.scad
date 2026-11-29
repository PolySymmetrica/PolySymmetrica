/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

// Experimental fixture constructors for vertex-figure design and regression
// probes. These are intentionally outside the user-facing models directory.

use <../../../polysymmetrica/core/duals.scad>
use <../../../polysymmetrica/core/funcs.scad>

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
