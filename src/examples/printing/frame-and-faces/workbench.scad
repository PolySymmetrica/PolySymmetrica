/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../../polysymmetrica/core/duals.scad>
use <../../../polysymmetrica/core/prisms.scad>
use <../../../polysymmetrica/core/render.scad>
use <frame_face_model.scad>

/* [Model] */
WB_MODEL = "dual_prism"; // [prism, antiprism, dual_prism, dual_antiprism]
WB_N = 7; // [3:1:12]
WB_STEP = 3; // [1:1:6]
WB_SCALE = 1;
WB_OUTPUT = "frame"; // [frame, selected_faces, assembly]
WB_FACE_INDICES = [0]; // [0:1:100]
WB_DEBUG_SHOW_SOURCE = false; // [false:true]

/* [Frame and plate dimensions (mm)] */
WB_INTER_RADIUS = 7;
WB_EDGE_T = 3;
WB_FACE_T = 1.4;
WB_BOUNDARY_INSET = 1;
WB_MOUNT_T = 1;
WB_MOUNT_WIDTH = 2.2;
WB_BASE_Z = -0.35;
WB_SEAM_SUPPORT_T = 3;
WB_SEAM_TOP_Z = 1;
WB_SEAM_EXTEND = -2.2;
WB_SEAM_CLEARANCE = 0;
WB_SOCKET_CLEAR_HEIGHT = 1.5;
WB_MAX_PROJECT = 10;

// Saved configurations should keep these selector values with their dimensions.
function _workbench_poly(model, n, step) =
    model == "prism" ? poly_prism(n, p = step) :
    model == "antiprism" ? poly_antiprism(n, p = step) :
    model == "dual_prism" ? poly_dual(poly_prism(n, p = step)) :
    model == "dual_antiprism" ? poly_dual(poly_antiprism(n, p = step)) :
    assert(false, str("Unknown WB_MODEL: ", model));

poly = _workbench_poly(WB_MODEL, WB_N, WB_STEP);
assert(WB_OUTPUT == "frame" || WB_OUTPUT == "selected_faces" || WB_OUTPUT == "assembly",
    str("Unknown WB_OUTPUT: ", WB_OUTPUT));

module _workbench_emit(face_indices) {
    frame_face_model(
        poly, WB_INTER_RADIUS * WB_SCALE, face_indices,
        edge_t = WB_EDGE_T * WB_SCALE,
        face_thk = WB_FACE_T * WB_SCALE,
        boundary_inset = WB_BOUNDARY_INSET * WB_SCALE,
        mount_thk = WB_MOUNT_T * WB_SCALE,
        mount_width = WB_MOUNT_WIDTH * WB_SCALE,
        base_z = WB_BASE_Z * WB_SCALE,
        seam_support_t = WB_SEAM_SUPPORT_T * WB_SCALE,
        seam_top_z = WB_SEAM_TOP_Z * WB_SCALE,
        seam_extend = WB_SEAM_EXTEND * WB_SCALE,
        seam_clearance = WB_SEAM_CLEARANCE * WB_SCALE,
        socket_clear_height = WB_SOCKET_CLEAR_HEIGHT * WB_SCALE,
        max_project = WB_MAX_PROJECT * WB_SCALE
    );
}

if (WB_OUTPUT == "frame") {
    _workbench_emit(undef);
} else if (WB_OUTPUT == "selected_faces") {
    _workbench_emit(WB_FACE_INDICES);
} else {
    union() {
        _workbench_emit(undef);
        _workbench_emit([for (i = [0:len(poly.faces) - 1]) i]);
    }
}

if ($preview && WB_DEBUG_SHOW_SOURCE)
    color("gainsboro", 0.22)
        poly_render(poly, WB_INTER_RADIUS * WB_SCALE, triangulate = "auto");

// Recipe notes from the printing workbench
// - WB_MODEL, WB_N and WB_STEP select a prism, antiprism, or either dual.
// - For a custom transform, add a branch to _workbench_poly and preserve its
//   constructor and transform parameters in the named preset.
// - Earlier experiments included truncation, attachment, cantellation, and
//   dual constructions. Keep custom recipes with the saved preset JSON.
// - The dual of a {7/3} prism was the active demo at IR 7. A {7/4} antiprism
//   preview previously took about 12 minutes, so use a smaller test first.
// - WB_DEBUG_SHOW_SOURCE overlays the source polyhedron in preview only.
