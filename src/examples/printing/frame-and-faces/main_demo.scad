/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../../polysymmetrica/core/duals.scad>
use <../../../polysymmetrica/core/prisms.scad>
use <../../../polysymmetrica/core/truncation.scad>
use <../../../polysymmetrica/models/hexahedron.scad>
use <../../../polysymmetrica/models/tetrahedron.scad>
use <frame_face_model.scad>

/* [Choose a polyhedron] */
QS_MODEL = "cube"; // [cube:Cube, atut:Truncated tetrahedron (atut), dual_heptagram_prism:Dual of {7/3} prism]

/* [Choose what to print] */
QS_OUTPUT = "frame"; // [frame:Frame with sockets, face_0:Face plate 0]

/* [Print size] */
QS_SCALE = 1; // [0.5:0.1:2]

function _quickstart_poly(model) =
    model == "cube" ? hexahedron() :
    model == "atut" ? poly_truncate(tetrahedron(), t = -0.5) :
    model == "dual_heptagram_prism" ? poly_dual(poly_prism(7, p = 3)) :
    assert(false, str("Unknown QS_MODEL: ", model));

poly = _quickstart_poly(QS_MODEL);
assert(QS_OUTPUT == "frame" || QS_OUTPUT == "face_0",
    str("Unknown QS_OUTPUT: ", QS_OUTPUT));
assert(QS_SCALE > 0, "QS_SCALE must be > 0");

scale([QS_SCALE, QS_SCALE, QS_SCALE])
    frame_face_model(
        poly,
        inter_radius = 7,
        face_indices = QS_OUTPUT == "frame" ? undef : [0],
        edge_t = 3,
        face_thk = 1.4,
        boundary_inset = 1,
        mount_thk = 1,
        mount_width = 2.2,
        base_z = -0.35,
        seam_support_t = 3,
        seam_top_z = 1,
        seam_extend = -2.2,
        seam_clearance = 0,
        socket_clear_height = 1.5
    );
