/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../../polysymmetrica/core/funcs.scad>
use <../../../polysymmetrica/core/placement.scad>
use <../../../polysymmetrica/core/duals.scad>
use <../../../polysymmetrica/core/truncation.scad>
use <../../../polysymmetrica/core/render.scad>
use <../../../polysymmetrica/core/classify.scad>
use <../../../polysymmetrica/core/prisms.scad>
use <../../../polysymmetrica/core/construction.scad>
use <../../../polysymmetrica/core/face_regions.scad>

use <../../../polysymmetrica/models/platonics_all.scad>
use <../../../polysymmetrica/models/archimedians_all.scad>
use <../../../polysymmetrica/models/johnsons_all.scad>

use <edge_seg.scad>
use <face_plate.scad>

SC = 1;
//IR = 15 * SC;
//IR = 10 * SC;
IR = 7 * SC;

//p = (tetrahedron());
//p = poly_truncate(dodecahedron());
//p = (dodecahedron());
//base = icosahedron();
//sol = solve_cantitruncate_trig(base);
//s = poly_cantellate_norm(base, 0.5);
//p = poly_dual(great_rhombicuboctahedron());
//p = poly_truncate(poly_dual(poly_truncate(dodecahedron())), t=0, profile=[["vert", "id", [0,1,2,3,4,5], ["t",0.5001]]]);
//p = poly_truncate(poly_dual(poly_truncate(hexahedron())), t=0, profile=[["vert", "id", [0,1,2,3,4], ["t",0.5001]]]);
//p = poly_attach(octahedron(), icosahedron(), f1=[0,7]);
//p = poly_attach(octahedron(), icosahedron(), f1=[0,1,2,3,4,5,6,7]);
//p = poly_attach(p1, icosahedron(), f1=0);

//AP_CANT_ROWS = [
//    ["face", "family", 0, ["df", 0.30]],
//    ["face", "family", 1, ["df", 0.30]]
//];

//p = poly_cantellate(poly_antiprism(6), profile=AP_CANT_ROWS);
//p = poly_prism(7);
//p = poly_antiprism(5);
//p = poly_prism(n=5, p=2);
//p = poly_antiprism(n=5, p=2, angle = 0);
//p = poly_antiprism(n=5, p=2, angle = 15);
//p = poly_antiprism(n=5, p=3, angle = 0);
//p = poly_antiprism(n=7, p=3, angle = 0);
//p = poly_antiprism(n=7, p=3, angle = 15);
//p = poly_antiprism(n=7, p=4, angle = 0); // (12 min)
//p = poly_antiprism(n=7, p=2, angle = 180, height=0.8);


//p = poly_dual(poly_prism(5, 1)); // r4.2 - SM (IR=10)
//p = poly_dual(poly_prism(5, 2)); // r3 - SM (IR=10)
//p = poly_dual(poly_prism(6, 1)); // r4.2 - SM (IR=10)
//p = poly_dual(poly_prism(7, 1)); // r4.2 - SM (IR=10)
//p = poly_dual(poly_prism(7, 2)); // r4
//p = poly_dual(poly_prism(7, 3)); // r4 - SM (IR=7)
//p = poly_dual(poly_antiprism(5, 1)); // r4.2 - SM (IR=10)
//p = poly_dual(poly_antiprism(5, 2)); // 3.1
//p = poly_dual(poly_antiprism(6, 1)); // r4.2 - SM (IR=10)
//p = poly_dual(poly_antiprism(7, 1)); // r4.2 - SM (IR=10)
//p = poly_dual(poly_antiprism(7, 2)); //r3
//p = poly_dual(poly_antiprism(7, 3)); //r3

//p = poly_prism(6, 2); // OK
//p = poly_antiprism(6, 2); // not yet
//p = poly_dual(poly_prism(6, 2)); 
//p = poly_dual(poly_antiprism(6, 2));

//p = poly_prism(7, 3); // OK
//p = poly_antiprism(7, 3); // OK
p = poly_dual(poly_prism(7, 3)); 
//p = poly_dual(poly_antiprism(7, 3));

//p = poly_antiprism(7, 4);


//p = poly_truncate(tetrahedron(), t=-0.5);

//p = j1_square_pyramid();
//p = poly_dual(j2_pentagonal_pyramid());


EDGE_T = 3.0 * SC; // 3.5
FACE_T = 1.4 * SC; // 1.6 * SC;
INSET = 1.0 * SC;  // 1.1 * SC
FACET_BASE_T = 1;
FACET_BASE_W = 2.2;
BASE_Z = -FACE_T / 4;
SEAM_SUPPORT_T = EDGE_T;




// Module: model_1()
// Usage:
//   model_1(show_faces, clear_airspace);
// Description:
//   Generate skeletal frame: show_faces = undef; Generate single face, eg face#8: show_faces = [8]; and place '!' Generate multiple faces, eg face#0,#9, and #23: show_faces = [0, 9, 23]; and place '!'
module model_1(show_faces = undef, clear_airspace = true) {
    difference() {
        union() {
            // Constructs the edge-based frame
            color("gray")
            place_on_edges(p, IR) {
                edge_seg($ps_edge_pts_local, $ps_poly_center_local, edge_t = EDGE_T);
            }

            // mounting plate - the edge frame isn't quite substantial enough
            color("blue")
            place_on_faces(p, IR) {
                face_mounting_plate(
                        face_thk = FACE_T, base_z = BASE_Z,
                        mount_thk = FACET_BASE_T, mount_width = FACET_BASE_W,
                        max_project = 10);
            }

            // Supports for classified printable seam candidates.
            color("darkorange")
            place_on_faces(p, IR) {
                face_seam_supports(support_t = SEAM_SUPPORT_T, top_z = BASE_Z, extend = SEAM_SUPPORT_T * 0.25);
            }
        }
        // Constructs faces, removes them from frame to create face-fitting sockets.
        place_on_faces(p, IR) {
            // add '!' here to force faces-only:
            if (is_undef(show_faces) || len(search($ps_face_idx, [for (i=show_faces) i])) > 0) {
                face_plate(face_thk = FACE_T, base_z = BASE_Z, max_project = 10,
                        clear_space = clear_airspace, clear_height = 0.6);
            }
        }
    }
}

//model_1();
//poly_render(p, 20);

SEAM_Z = 1;
SEAM_INSET = 0.0;

module demo_edge() {
    edge_seg($ps_edge_pts_local, $ps_poly_center_local, edge_t = EDGE_T, fin_t = 0);
}

// In a place_on_faces() context, this places the seam support shape onto the face.
module demo_full_seam_supports() {
    face_seam_supports(support_t = SEAM_SUPPORT_T, top_z = SEAM_Z, extend = -2.2,
            include_boundary = false, include_foreign = true);
}

module model_2_f(faces_to_print = undef, clear_height = 0) {
    place_on_faces(p, IR, indices = faces_to_print) {
        face_plate_with_proxies(FACE_T, BASE_Z, INSET, EDGE_T, SEAM_SUPPORT_T,
            seam_top_z = SEAM_Z, seam_clearance = SEAM_INSET, clear_height = clear_height);
    }
}

module model_2(faces_to_print = undef) {
    if (is_undef(F)) {
        // Frame mode selected
        difference() {
            // edge framework
            union() {
                // normal full polyhedral edges
                color("gray") place_on_edges(p, IR) {
                    demo_edge();
                }
                // seam supports
                place_on_faces(p, IR) {
                    color("darkorange")
                        demo_full_seam_supports();
                    
                    // mounting plate - the edge frame isn't quite substantial enough
                    color("skyblue")
                        face_mounting_plate(face_thk = FACE_T, base_z = BASE_Z,
                                mount_thk = FACET_BASE_T, mount_width = FACET_BASE_W, boundary_inset = INSET, max_project = 10);
                }
            }
            // faces to be subtracted from frame, with clearance space
            model_2_f(clear_height = EDGE_T/2);
        }
    } else {
        // Face mode selected
        model_2_f(faces_to_print);
    }
}


//F = [2];
if (is_undef(F)) {
    model_2();
//    model_2_f(undef); // Shows body with faces too
} else {
    model_2(F);
}
