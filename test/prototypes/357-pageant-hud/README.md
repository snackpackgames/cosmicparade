# Prototype #357 — the pageant's camera and HUD

**Throwaway.** Evidence for [Decide what the pageant's camera and HUD look like](https://github.com/snackpackgames/cosmicparade/issues/357) on map #345. Lives on this research branch only.

A mock solo pageant on the radius-3 3.4.6.4 ground (37 hexes), playable, under three HUD layouts:

- **A, Frame:** round, cleanse meter and score along the top; demands, objective and the blight's next step down the left; the draw of 3 along the bottom with the bag count; Withdraw top right, Pass bottom right.
- **B, Sidebar:** everything in one right-hand panel, and the camera shifted so the ground sits left of centre.
- **C, Minimal:** a cleanse ring with round pips, a big score with demand chips, the objective as a tag, and the draw as a fan.

All three share:
- the carry preview (the shapes a placement would light and the hexes it would cleanse, in white);
- the blight's next step (red-tinted hexes; B toggles it);
- "+N demand" popups rising off the shapes that pay;
- the results panel.

The camera cycles with C: fixed angled, fixed top-down, or orbit (Q/E, wheel).

The rules are simplified from the map's decisions. In particular, fusion here reads tiles only, and projection only wards. Only the presentation is on trial.

## Run

```
source .env; "$GODOT" --path test/prototypes/357-pageant-hud
```

Pass a directory after `--` to write screenshots and quit.
