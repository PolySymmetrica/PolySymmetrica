/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../polysymmetrica/core/enriched_poly.scad>
use <../../polysymmetrica/core/funcs.scad>
use <../../polysymmetrica/models/platonics_all.scad>
use <../testing_util.scad>

module test_enriched_poly_record_schema() {
    source = hexahedron();
    enriched = _ps_enriched_poly(source);

    assert(_ps_enriched_poly_is_record(enriched), "enriched-poly record kind");
    assert(_ps_enriched_poly_poly(enriched) == source, "source poly preserved");
    assert(_ps_enriched_poly_verts(enriched) == poly_verts(source), "vertices accessor");
    assert(_ps_enriched_poly_faces(enriched) == poly_faces(source), "faces accessor");
    assert(_ps_enriched_poly_e_over_ir(enriched) == poly_e_over_ir(source), "scale accessor");
    assert(_ps_enriched_poly_face_component_ids(enriched) == poly_face_component_ids(source), "component accessor");

    assert(is_undef(_ps_enriched_poly_edges(enriched)), "empty edges are not guessed");
    assert(is_undef(_ps_enriched_poly_edge_faces(enriched)), "empty edge incidence is not guessed");
    assert(is_undef(_ps_enriched_poly_face_edges(enriched)), "empty face incidence is not guessed");
    assert(is_undef(_ps_enriched_poly_vertex_faces(enriched)), "empty vertex incidence is not guessed");
    assert(is_undef(_ps_enriched_poly_vertex_edges(enriched)), "empty vertex edge incidence is not guessed");
    assert(is_undef(_ps_enriched_poly_face_geometry(enriched)), "empty face geometry is not guessed");
    assert(is_undef(_ps_enriched_poly_edge_geometry(enriched)), "empty edge geometry is not guessed");
    assert(is_undef(_ps_enriched_poly_vertex_geometry(enriched)), "empty vertex geometry is not guessed");
    assert(is_undef(_ps_enriched_poly_crossings(enriched)), "empty crossings are not guessed");
}

module test_enriched_poly_record_named_fact_fields() {
    source = tetrahedron();
    edges = [[0, 1], [1, 2]];
    edge_faces = [[0], [1, 2]];
    face_edges = [[0, 1], [1]];
    vertex_faces = [[0, 1], [1, 2]];
    vertex_edges = [[0], [0, 1]];
    face_geometry = [["face-0"]];
    edge_geometry = [["edge-0"]];
    vertex_geometry = [["vertex-0"]];
    crossings = [["crossing-0"]];
    enriched = _ps_enriched_poly_record(
        source,
        edges,
        edge_faces,
        face_edges,
        vertex_faces,
        vertex_edges,
        face_geometry,
        edge_geometry,
        vertex_geometry,
        crossings
    );

    assert(_ps_enriched_poly_edges(enriched) == edges, "named edges field");
    assert(_ps_enriched_poly_edge_faces(enriched) == edge_faces, "named edge faces field");
    assert(_ps_enriched_poly_face_edges(enriched) == face_edges, "named face edges field");
    assert(_ps_enriched_poly_vertex_faces(enriched) == vertex_faces, "named vertex faces field");
    assert(_ps_enriched_poly_vertex_edges(enriched) == vertex_edges, "named vertex edges field");
    assert(_ps_enriched_poly_face_geometry(enriched) == face_geometry, "named face geometry field");
    assert(_ps_enriched_poly_edge_geometry(enriched) == edge_geometry, "named edge geometry field");
    assert(_ps_enriched_poly_vertex_geometry(enriched) == vertex_geometry, "named vertex geometry field");
    assert(_ps_enriched_poly_crossings(enriched) == crossings, "named crossings field");
}

module run_TestEnrichedPoly() {
    test_enriched_poly_record_schema();
    test_enriched_poly_record_named_fact_fields();
}

run_TestEnrichedPoly();
