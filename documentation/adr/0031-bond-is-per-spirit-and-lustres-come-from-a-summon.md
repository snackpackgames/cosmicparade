# Bond is per spirit and lustres come from a summon

Decided on map [#249](https://github.com/snackpackgames/cosmicparade/issues/249), in
[#255](https://github.com/snackpackgames/cosmicparade/issues/255) and
[#257](https://github.com/snackpackgames/cosmicparade/issues/257). Builds on `adr/0007` and
`adr/0025`.

- **Bond is per spirit**, on a ladder and with gift values shared by all spirits: placeholder
  tiers at 0, 100 and 300 points, and gifts worth neutral 10, liked 25 and loved 50.
- **Tastes are discovered by giving.** Each spirit can receive one gift per parade.
- **Each spirit's lustre list holds 3 lustres**, one per tier.
- **Only a summoned spirit lustres**, at most its bond tier's worth of tiles per parade, and free
  of materials.
- `Kiln.bond_tier` gives way to per-spirit bond.

## Considered options

- **A single realm-wide bond tier.** Rejected because it makes spirits interchangeable and
  removes the reason to befriend any one of them.
- **Lustring that spends the summon.** Rejected: a tier-limited allowance per parade lets bond
  grow the yield without a second currency.

## Consequences

A lustred tile is precious: it needs a met spirit, an arrangement, and a bond tier. Numbers
are placeholders in `data/spirits/spirit_rules/default.tres`.
