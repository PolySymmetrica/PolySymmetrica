/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../../polysymmetrica/core/duals.scad>
use <../../../polysymmetrica/core/prisms.scad>
use <frame_face_model.scad>

SC = 1;
IR = 7 * SC;
p = poly_dual(poly_prism(7, 3));

EDGE_T = 3.0 * SC;
FACE_T = 1.4 * SC;
INSET = 1.0 * SC;
FACET_BASE_T = 1;
FACET_BASE_W = 2.2;
BASE_Z = -FACE_T / 4;
SEAM_SUPPORT_T = EDGE_T;
SEAM_Z = 1;
SEAM_INSET = 0;
SEAM_EXTEND = -2.2;

// Set F to a list of face indices to emit selected plates instead of the frame.
F = undef;

frame_face_model(
    p, IR, F,
    edge_t = EDGE_T,
    face_thk = FACE_T,
    boundary_inset = INSET,
    mount_thk = FACET_BASE_T,
    mount_width = FACET_BASE_W,
    base_z = BASE_Z,
    seam_support_t = SEAM_SUPPORT_T,
    seam_top_z = SEAM_Z,
    seam_extend = SEAM_EXTEND,
    seam_clearance = SEAM_INSET,
    socket_clear_height = EDGE_T / 2
);
