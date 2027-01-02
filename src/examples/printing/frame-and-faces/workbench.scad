/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../../polysymmetrica/core/render.scad>
use <../../../polysymmetrica/core/truncation.scad>
use <../../../polysymmetrica/models/tetrahedron.scad>
use <frame_face_model.scad>
use <printing_model_catalog.scad>

/* [Polyhedron] */
// Add custom entries here; workbench.json stores size profiles only.
// Entry format is [selector_id, label, factory, feel_factor]. These append to
// the shared catalogue as family 4 (Others), with type IDs assigned in order.
WB_OTHER_MODELS = [
    ["wb_atut", "Truncated tetrahedron (atut)", function() poly_truncate(tetrahedron(), t = -0.5), 1]
];
WB_CATALOG = ps_printing_model_catalog(WB_OTHER_MODELS);
WB_MODEL = "";
WB_DUAL = false;

/* [Output] */
WB_OUTPUT = "source"; // [source, frame, selected_faces, assembly]
WB_FACE_INDICES = [0]; // [0:1:100]
WB_DEBUG_SHOW_SOURCE = false; // [false:true]

/* [Frame and plate dimensions (mm)] */
WB_SCALE = 1; // [0.1:0.01:10]
WB_INTER_RADIUS = 20.0;  // [0.1:0.1:]
WB_EDGE_T = 3.6; // [0.1:0.1:5]
WB_FACE_T = 1.6; // [0.1:0.01:3]
WB_BOUNDARY_INSET = 1.0; // [0.1:0.01:3]
WB_MOUNT_T = 1.0; // [0.1:0.01:3]
WB_MOUNT_WIDTH = 2.2; // [0.1:0.01:3]
WB_BASE_Z = -WB_FACE_T / 4; // [0.1:0.01:3]
WB_SEAM_SUPPORT_T = 3.0; // [0.1:0.1:5]
WB_SEAM_TOP_Z = 1.0; // [0.1:0.01:3]
WB_SEAM_EXTEND = -2.2; // [-3:0.01:3]
WB_SEAM_CLEARANCE = 0.0; // [0:0.01:3]
WB_SOCKET_CLEAR_HEIGHT = 1.5; // [0:0.1:3]
WB_MAX_PROJECT = 10;

WB_MODEL_VALID = !is_undef(WB_MODEL) && WB_MODEL != "";

if (!WB_MODEL_VALID) {
    echo("Available WB_MODEL values:");
    for (entry = WB_CATALOG)
        echo(str("  ", entry[2], " = ", entry[3]));
    assert(WB_MODEL_VALID, "Set WB_MODEL to one of the catalog values above");
}

WB_MODEL_ENTRY = WB_MODEL_VALID ? ps_printing_model_entry(WB_MODEL, catalog = WB_CATALOG) : undef;
poly = WB_MODEL_VALID ? ps_printing_model_from_entry(WB_MODEL_ENTRY, WB_DUAL) : undef;

assert(WB_SCALE > 0, "WB_SCALE must be > 0");
assert(WB_OUTPUT == "source" || WB_OUTPUT == "frame" || WB_OUTPUT == "selected_faces" || WB_OUTPUT == "assembly",
    str("Unknown WB_OUTPUT: ", WB_OUTPUT));

module _workbench_emit(face_indices) {
    frame_face_model(
        poly, WB_INTER_RADIUS, face_indices,
        edge_t = WB_EDGE_T,
        face_thk = WB_FACE_T,
        boundary_inset = WB_BOUNDARY_INSET,
        mount_thk = WB_MOUNT_T,
        mount_width = WB_MOUNT_WIDTH,
        base_z = WB_BASE_Z,
        seam_support_t = WB_SEAM_SUPPORT_T,
        seam_top_z = WB_SEAM_TOP_Z,
        seam_extend = WB_SEAM_EXTEND,
        seam_clearance = WB_SEAM_CLEARANCE,
        socket_clear_height = WB_SOCKET_CLEAR_HEIGHT,
        max_project = WB_MAX_PROJECT
    );
}

if (WB_MODEL_VALID) scale([WB_SCALE, WB_SCALE, WB_SCALE]) {
    if (WB_OUTPUT == "source") {
        poly_render(poly, WB_INTER_RADIUS, triangulate = "auto");
    } else if (WB_OUTPUT == "frame") {
        _workbench_emit(undef);
    } else if (WB_OUTPUT == "selected_faces") {
        _workbench_emit(WB_FACE_INDICES);
    } else {
        union() {
            _workbench_emit(undef);
            _workbench_emit([for (i = [0:len(poly.faces) - 1]) i]);
        }
    }

    if (WB_OUTPUT != "source" && $preview && WB_DEBUG_SHOW_SOURCE)
        color("gainsboro", 0.22)
            poly_render(poly, WB_INTER_RADIUS, triangulate = "auto");
}

// Recipe notes from the printing workbench
// - Edit the poly assignment above to change the workbench specimen.
// - The dual of a {7/3} prism is the active demo at IR 7. A {7/4} antiprism
//   preview previously took about 12 minutes, so use a smaller test first.
// - WB_DEBUG_SHOW_SOURCE overlays the source polyhedron during frame preview.
