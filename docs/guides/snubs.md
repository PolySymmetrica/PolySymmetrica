# Snub Notes

`poly_snub` is an implementation-focused direct shared-incidence operator.
It does not expose a second topology whose purpose is to planarize source
vertex figures.

## API

```scad
poly_snub(
    poly,
    angle=undef,
    c=undef,
    df=undef,
    de=undef,
    handedness=1,
    eps=1e-8,
    len_eps=1e-6,
    profile=undef,
    cleanup=false,
    cleanup_eps=1e-8,
    verbose=1
)
```

- `angle` is the face-local twist in degrees. `undef` requests solving.
- `df` is the outward face offset; `de` is the edge/vertex inset.
- `c` is the normalized control used to derive defaults when explicit offsets
  are absent.
- `handedness` selects the diagonal split and chirality.
- `profile` supports face `df`/`angle` and vertex `c`/`de` overrides.
- `cleanup`, `cleanup_eps`, and `verbose` control final cleanup and diagnostics.

## Construction

Snub builds transformed face sites, then retains shared face cycles, edge
triangles, and direct source-vertex cycles. The vertex cycles use the same
incidence sites as the other cycles. Consequently, irregular or higher-
valence source vertices can produce skew vertex faces; this is visible output,
not a request to insert cap loops or connector faces.

Automatic defaults are solved when all four geometric controls are omitted.
`ps_snub_default_profile(...)` exposes those defaults as ordinary profile rows.

```scad
q = poly_snub(hexahedron(), c=0.07, angle=16.5);
rows = ps_snub_default_profile(hexahedron(), verbose=0);
q2 = poly_snub(hexahedron(), profile=rows, verbose=0);
```

See `profile.md` for the common row schema. A future vertex-figure revision
may add a rule for choosing the vertex-figure plane; that rule must not be
confused with a topology/style switch.
