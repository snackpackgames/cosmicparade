# A parade passing is one ordered call

Decided on map [#249](https://github.com/snackpackgames/cosmicparade/issues/249), in
[#251](https://github.com/snackpackgames/cosmicparade/issues/251), as amended by
[#257](https://github.com/snackpackgames/cosmicparade/issues/257). Builds on `adr/0009`.

`Realm.pass_parade()` is one ordered call. It is never a signal, because a signal's listeners
have no guaranteed order. In order:

1. **Summons count down.** Each summoned spirit's remaining parades drop by 1, and one reaching 0
   has *ended*. Every spirit's gift flag and lustres used reset.
2. **Spirits are judged**, all against one snapshot of the zones as the player left them
   (boons included), in roster order, visiting shrines in hex order. Visitors stay or leave,
   ended summons become visitors or leave, unmet and away spirits arrive, and outlines are set.
3. **Offerings count down.** Each held offering loses a parade, and one reaching 0 empties its
   vessel.

- There is **no `SignalBus` event**: nothing outside the realm needs to hear a tick.
- Until M5's Parade action exists, a debug key fires it: `debug_pass_parade` on `=`, in a debug
  build only.

## Considered options

- **A `parade_passed` signal on the bus.** Rejected for the ordering reason above.

## Consequences

Order is a property of one function and is tested there. M5's Parade action calls the same
function.

## Amendment, 2026-12-22

Amended by [#350](https://github.com/snackpackgames/cosmicparade/issues/350). The parade is called on the return trip, before the rewards land, and
the `=` debug key is gone. The text above stands as the original decision.
