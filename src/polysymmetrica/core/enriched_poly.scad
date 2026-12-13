/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

// LibFile: polysymmetrica/core/enriched_poly.scad
//
// Private derived-facts record for core polyhedral operations.  This first
// layer defines the stable record boundary; individual fact collections are
// populated by later enrichment work.

use <funcs.scad>

// Function: _ps_enriched_poly_record()
// Usage:
//   result = _ps_enriched_poly_record(poly, edges, edge_faces, face_edges, vertex_faces, vertex_edges, face_geometry, edge_geometry, vertex_geometry, crossings);
// Description:
//   Build the private enriched-poly record with named derived-fact fields.
//   The source poly remains the sole authority for vertices, face cycles, and
//   scale.  Edges and all other fields are derived or reserved fact collections.
//   .
//   - Returns: immutable enriched-poly record
// Arguments:
//   poly = source poly descriptor
//   edges = canonical undirected edges derived from face cycles
//   edge_faces = face indices incident to each edge
//   face_edges = edge indices used by each face cycle
//   vertex_faces = face indices incident to each vertex
//   vertex_edges = edge indices incident to each vertex
//   face_geometry = per-face intrinsic geometry facts
//   edge_geometry = per-edge intrinsic geometry facts
//   vertex_geometry = per-vertex intrinsic geometry facts
//   crossings = raw geometric face-crossing events
function _ps_enriched_poly_record(
    poly,
    edges=undef,
    edge_faces=undef,
    face_edges=undef,
    vertex_faces=undef,
    vertex_edges=undef,
    face_geometry=undef,
    edge_geometry=undef,
    vertex_geometry=undef,
    crossings=undef
) =
    let(
        _poly_ok = assert(is_object(poly), "_ps_enriched_poly_record: poly must be an object")
    )
    object(
        record_kind="enriched_poly",
        poly=poly,
        verts=poly_verts(poly),
        faces=poly_faces(poly),
        e_over_ir=poly_e_over_ir(poly),
        face_component_ids=poly_face_component_ids(poly),
        edges=edges,
        edge_faces=edge_faces,
        face_edges=face_edges,
        vertex_faces=vertex_faces,
        vertex_edges=vertex_edges,
        face_geometry=face_geometry,
        edge_geometry=edge_geometry,
        vertex_geometry=vertex_geometry,
        crossings=crossings
    );

// Function: _ps_enriched_poly()
// Usage:
//   result = _ps_enriched_poly(poly);
// Description:
//   Create an empty private enriched-poly snapshot for a source poly.
//   Derived fact collections are populated by the staged enrichment work.
//   .
//   - Returns: enriched-poly record
// Arguments:
//   poly = source poly descriptor
function _ps_enriched_poly(poly) =
    _ps_enriched_poly_record(poly);

// Function: _ps_enriched_poly_is_record()
// Usage:
//   result = _ps_enriched_poly_is_record(enriched);
// Description:
//   Test whether a value is a private enriched-poly record.
// Arguments:
//   enriched = candidate record
function _ps_enriched_poly_is_record(enriched) =
    is_object(enriched) && enriched["record_kind"] == "enriched_poly";

// Function: _ps_enriched_poly_poly()
// Usage:
//   result = _ps_enriched_poly_poly(enriched);
// Description:
//   Return the source poly descriptor.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_poly(enriched) = enriched["poly"];

// Function: _ps_enriched_poly_verts()
// Usage:
//   result = _ps_enriched_poly_verts(enriched);
// Description:
//   Return source vertices in the poly's intrinsic coordinate system.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_verts(enriched) = enriched["verts"];

// Function: _ps_enriched_poly_faces()
// Usage:
//   result = _ps_enriched_poly_faces(enriched);
// Description:
//   Return source face cycles; these remain the topology authority.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_faces(enriched) = enriched["faces"];

// Function: _ps_enriched_poly_e_over_ir()
// Usage:
//   result = _ps_enriched_poly_e_over_ir(enriched);
// Description:
//   Return the source poly scale ratio.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_e_over_ir(enriched) = enriched["e_over_ir"];

// Function: _ps_enriched_poly_face_component_ids()
// Usage:
//   result = _ps_enriched_poly_face_component_ids(enriched);
// Description:
//   Return source-component ids aligned with the source face cycles.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_face_component_ids(enriched) = enriched["face_component_ids"];

// Function: _ps_enriched_poly_edges()
// Usage:
//   result = _ps_enriched_poly_edges(enriched);
// Description:
//   Return canonical undirected edges, when the topology fact collection has
//   been populated; otherwise return undef.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_edges(enriched) = enriched["edges"];

// Function: _ps_enriched_poly_edge_faces()
// Usage:
//   result = _ps_enriched_poly_edge_faces(enriched);
// Description:
//   Return edge-to-face incidence facts.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_edge_faces(enriched) = enriched["edge_faces"];

// Function: _ps_enriched_poly_face_edges()
// Usage:
//   result = _ps_enriched_poly_face_edges(enriched);
// Description:
//   Return face-to-edge indices in face-cycle order.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_face_edges(enriched) = enriched["face_edges"];

// Function: _ps_enriched_poly_vertex_faces()
// Usage:
//   result = _ps_enriched_poly_vertex_faces(enriched);
// Description:
//   Return vertex-to-face incidence facts.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_vertex_faces(enriched) = enriched["vertex_faces"];

// Function: _ps_enriched_poly_vertex_edges()
// Usage:
//   result = _ps_enriched_poly_vertex_edges(enriched);
// Description:
//   Return vertex-to-edge incidence facts.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_vertex_edges(enriched) = enriched["vertex_edges"];

// Function: _ps_enriched_poly_face_geometry()
// Usage:
//   result = _ps_enriched_poly_face_geometry(enriched);
// Description:
//   Return per-face intrinsic geometry facts.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_face_geometry(enriched) = enriched["face_geometry"];

// Function: _ps_enriched_poly_edge_geometry()
// Usage:
//   result = _ps_enriched_poly_edge_geometry(enriched);
// Description:
//   Return per-edge intrinsic geometry facts.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_edge_geometry(enriched) = enriched["edge_geometry"];

// Function: _ps_enriched_poly_vertex_geometry()
// Usage:
//   result = _ps_enriched_poly_vertex_geometry(enriched);
// Description:
//   Return per-vertex intrinsic geometry facts.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_vertex_geometry(enriched) = enriched["vertex_geometry"];

// Function: _ps_enriched_poly_crossings()
// Usage:
//   result = _ps_enriched_poly_crossings(enriched);
// Description:
//   Return raw geometric face-crossing events.
//   Crossings are not topology edges or adjacency relationships by default.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_crossings(enriched) = enriched["crossings"];
