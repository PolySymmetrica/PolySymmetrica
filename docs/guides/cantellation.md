# Cantellation Notes

`poly_cantellate` is the direct shared-incidence cantellation operator. It
does not expose a style or cap mode that inserts extra faces to planarize a
source vertex figure.

## API

```scad
poly_cantellate(
    poly,
    df=undef,
    c=undef,
    df_max=undef,
    steps=16,
    profile=undef,
    cleanup=false,
    eps=1e-8,
    len_eps=1e-6,
    cleanup_eps=1e-8
)
```

- `df` is the face-plane offset. `c` is the normalized control used to derive
  it when `df` is absent.
- `df_max` and `steps` control the scalar mapping used for `c`.
- `profile` supports face `df`/`c` overrides. Unsupported rows are reported
  and ignored; see `profile.md`.
- `cleanup` and `cleanup_eps` request structural cleanup.

## Topology and geometry

The operator creates shared face-incidence sites, face cycles, edge cycles,
and direct source-vertex cycles. A source vertex of valence `n` receives an
`n`-gon from those shared sites. On irregular inputs that figure can be skew;
the operator keeps the figure and its topology rather than adding a cap loop,
connector strip, or infill face.

```scad
q = poly_cantellate(icosahedron(), df=0.05);
poly_describe(q, detail=3);
```

The future vertex-figure realization API will define how a rule chooses a
figure plane and reference `t=1`. That geometric choice is separate from this
operator's topology.
