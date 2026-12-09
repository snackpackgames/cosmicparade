# Spirits are drawn by fruit and called by Summon

Decided on map [#249](https://github.com/snackpackgames/cosmicparade/issues/249), in
[#250](https://github.com/snackpackgames/cosmicparade/issues/250),
[#254](https://github.com/snackpackgames/cosmicparade/issues/254) and
[#257](https://github.com/snackpackgames/cosmicparade/issues/257), which amends #250 and #254.

A spirit is in one of four states: **unmet**, **visiting**, **summoned** or **away**. It is
*met* in any state but unmet, and *present* when visiting or summoned.

- **Arrival is judged per shrine**, on the fruit the shrine holds plus the domain minimums on the
  shrine's hex. A spirit whose fruit and minimums are both met arrives with certainty, at the
  first such shrine in hex order, and at one shrine at a time.
- **A visitor stays while its own shrine is still placed and holds one of its fruit.** Domain
  minimums are not re-checked. Otherwise it goes away and leaves its **parting seed**.
- **An outline** marks an unmet spirit whose fruit sits in a shrine whose hex does not yet meet
  its minimums, so the player sees what is missing.
- **The boon:** a present spirit lends ordinary influence. A visitor's has reach 1 from its
  shrine's hexes, a summoned spirit's reach 2 from the Altar's. It feeds later arrivals and never
  the Altar's clay gate.
- **Summon** burns one flower arrangement and lasts 3 parades, on any met spirit not already
  summoned. When it ends the spirit visits a shrine holding its fruit, or goes away with no seed.

## Considered options

- **Arrival by combinations of fruit.** Rejected: the fruit picks the pool and the shrine's
  influence picks within it, which needs no recipe table.
- **Chance of arrival.** Rejected because the player should be able to read exactly what draws
  a spirit.

## Consequences

Shrines, fruit and domain influence are what attract spirits, so progression pressure keeps
pointing at more specific fused domains. See `adr/0030` for when judging happens.
