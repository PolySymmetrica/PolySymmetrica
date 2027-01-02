/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../../polysymmetrica/core/duals.scad>
use <../../../polysymmetrica/core/prisms.scad>
use <../../../polysymmetrica/models/archimedians_all.scad>
use <../../../polysymmetrica/models/platonics_all.scad>

// A catalogue row is [family_id, type_id, selector_id, label, factory, feel_factor].
// The feel factor is an entrypoint-level scale adjustment for models whose
// bounding envelopes feel unusually large or small at the same nominal scale.
function _ps_printing_named_entries(family_id, entries) = [
    for (i = [0:len(entries) - 1])
        [family_id, i, str("f", family_id, "_", entries[i][0]), entries[i][0], entries[i][1], 1]
];

function _ps_printing_np_specs() = [
    // Odd n includes retrograde steps as well as the usual lower half-step range.
    for (n = [5:12], p = [1:(n % 2 == 1 ? n - 1 : floor((n - 1) / 2))]) [n, p]
];

function _ps_printing_np_entries(family_id, kind, specs) = [
    for (i = [0:len(specs) - 1])
        let(
            n = specs[i][0], p = specs[i][1], symbol = str("{", n, "/", p, "}"),
            // At this threshold the directed half-step has no positive regular height.
            extreme = kind == "antiprism" && 3 * p >= 2 * n
        )
        [
            family_id,
            i,
            str("f", family_id, "_", n, "_", p),
            str(
                symbol, " ", kind,
                (2 * p > n ? " (retrograde)" : ""),
                (extreme ? " (extreme, height=edge)" : "")
            ),
            kind == "prism"
                ? function() poly_prism(n, p = p)
                : function() poly_antiprism(n, p = p, edge = 1, height = extreme ? 1 : undef),
            1
        ]
];

function ps_printing_model_catalog(other_models = []) = concat(
    _ps_printing_named_entries(0, platonics_all()),
    _ps_printing_named_entries(1, archimedians_all()),
    _ps_printing_np_entries(2, "prism", _ps_printing_np_specs()),
    _ps_printing_np_entries(3, "antiprism", _ps_printing_np_specs()),
    len(other_models) == 0 ? [] : [
        for (i = [0:len(other_models) - 1])
            [4, i, other_models[i][0], other_models[i][1], other_models[i][2], other_models[i][3]]
    ]
);

function ps_printing_model_entry(selector_id, i = 0, catalog = ps_printing_model_catalog()) =
    i >= len(catalog) ? undef :
    catalog[i][2] == selector_id ? catalog[i] :
    ps_printing_model_entry(selector_id, i + 1, catalog);

function ps_printing_model_family_entry(family_id, type_id, i = 0, catalog = ps_printing_model_catalog()) =
    i >= len(catalog) ? undef :
    catalog[i][0] == family_id && catalog[i][1] == type_id ? catalog[i] :
    ps_printing_model_family_entry(family_id, type_id, i + 1, catalog);

function ps_printing_model_from_entry(entry, dual = false) =
    assert(!is_undef(entry), "Unknown printing model entry")
    dual ? poly_dual(entry[4]()) : entry[4]();

function ps_printing_model(selector_id, dual = false) =
    ps_printing_model_from_entry(ps_printing_model_entry(selector_id), dual);
