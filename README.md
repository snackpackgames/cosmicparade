# The Cosmic Parade

*Our Divine Pageantry, or: How I Woke Up as a Godling and Used Fruit to Make Friends with Spirits to Defeat the Darkness.*

You wake as a nascent god with no memory of what earned your ascendance. You have a
floating rock, a few sticks of furniture, some fruit, and four tiles. The cosmic
expanse is rotting from neglect. You are going to fix it by gardening, befriending
spirits, and throwing the most compelling parade anyone has ever seen.

> **Status:** design document. The Godot project is bootstrapped but no gameplay
> system exists — see `CLAUDE.md → Status` and `CONTRIBUTING.md → Repo setup`.
> Nothing below is implemented.

## Genre

Mosaic deckbuilding · pet management · cozy sandbox room decorator · crafting.

Two halves that feed each other: a **cozy realm-tending half** where you decorate,
grow, cook, and befriend, and a **competitive tile-laying half** where the things you
made become a bag you play against other gods for influence and loot.

## Influences

- **Sonic Chao Garden** — spirits you raise, gift, and watch wander
- **Viva Piñata** — a garden whose arrangement determines who shows up
- **Pokémon** — collection and bonding
- **Spelljammer (D&D)** — cosmic sailing ships, floating rock realms
- **Magic: The Gathering** — tile effects that fuse and combo

## Art Direction

Pixel art **in the style of mosaics** — a higher pixel count per sprite than
classic pixel art, but still styled so everything reads as laid tile. Your realm is
a cluster of floating rocks against a shifting skybox of cosmic dust and plasma, its
style and palette set by your chosen avatar.

Neon magical gnomes in space. Very groovy. Science, tech, and magic meet in high
fantasy.

**This is a 3D game.** The pixel-mosaic look sits on 3D geometry: the hex board has
real dimension, and **terrain grows up out of it**. Tiles are volumes, not flat
sprites on a plane.

## The Core Loop

```
          ┌──────────────────────── REALM ────────────────────────┐
          │                                                       │
   arrange furniture ──► domain influence zones ──► fused biomes & terrain
          │                         │                             │
          │                         ▼                             ▼
          │                    fruit & flowers ──► offerings,  gifts
          │                         │              cooking
          │                         ▼
          │                  shrines (offer fruit)
          │                         │
          │                         ▼
          │                  spirits arrive, wander, bond
          │                         │
          │                         ▼
          │              Altar: SUMMON spirits / FIRE tiles /
          │              LUSTRE a tile
          │                         │   (a bonded spirit lustres a tile,
          │                         │    lending their effect + presence)
          │                         ▼
          │                  tiles ──► cabinet ──► bags
          │                         │
          └─────────────────────────┼───────────────────────────────┘
                                    ▼
                        Shipyard Mooring: PARADE
                                    │
          ┌───────────────── COSMIC PARADE ──────────────────┐
          │  play a PAGEANT on the parade grounds:           │
          │  draw from bag, place a tile, tiles interact,     │
          │  flip, fuse, score attention                      │
          │  ──► adherents, materials, furniture designs      │
          └───────────────────┬──────────────────────────────┘
                              ▼
                    Swell the realm, unlock recipes,
                    attract stronger spirits ──► loop
```

Progression pressure comes from the top end: stronger spirits demand better
offerings, which demand more specific fused domains, which demand more furniture and
a bigger realm, which demands more pageant winnings.

## Terminology

These words are easy to confuse and they will end up as class names, so they are
pinned here.

| Term | Meaning |
|---|---|
| **Realm** | Your own floating-rock plane. The sandbox/decorator scene. |
| **Parade** | The *act of travelling* — sailing your ship out of the realm into the cosmic expanse. Also the unit of time that offerings and visits are measured in. |
| **Cosmic Parade** | The scene you arrive in after parading. |
| **Pageant** | A single match played on a parade ground. 1 player (vs. the blight) or 2–4 players. |
| **Parade ground** | The board a pageant is played on. Its space layout varies by player count. |
| **Tile** | The single playable unit, and the only one. Crafted in the realm, kept in the cabinet, listed in bags, played in pageants. Two-faced. Tiles fill the role cards play in a deckbuilder — there is no separate card object. |
| **Cabinet** | Everything you own: every fired tile, kept as counts per tile, with no capacity (`adr/0026`). |
| **Inventory** | The menu of everything you own, one tab per store: Storeroom, Cabinet and Pantry. Not a store itself. It opens full-screen and pins as a tray or a drawer. |
| **Storeroom** | Your furniture and shrines that are not on the board, kept as counts per piece, with no capacity. You lift from it into a carry, and stowed, cancelled and displaced pieces go back to it. The Altar never enters it. |
| **Pantry** | The Inventory tab for fruit. Not built yet. |
| **Bag** | A named loadout that lists tiles from the cabinet, picked before a pageant. Tiles are drawn from a bag during a pageant. |
| **Domain** | One of six themed influence types: Forest, Grassland, Wetland, Stone, Flame, Gale. Projected as an area. |
| **Avatar** | The player's chosen look and skybox palette. Purely cosmetic. |
| **Kit** | A starting loadout, one per domain: typed furniture and designs, fruit, seeds, early reward weighting. Chosen separately from the avatar. |
| **Domain influence** | The area a furniture piece, shrine, or tile projects its domain over. Always qualified as *domain* influence to keep it distinct from the pageant currency. |
| **Influence effect** | What projected domain influence makes a hex show — an authored, purely visual effect (a shader or particle effect), read from a lookup table keyed by the domains covering the hex. `adr/0004`'s "fusion look" is an influence effect. |
| **Meld** | What happens when *different* domain influences overlap — produces an authored influence effect, not a new mechanical type. |
| **Burgeon** | What happens when the *same* domain influence overlaps itself — it intensifies. The counterpart to Meld. |
| **Swell** | Spending adherents to enlarge your realm and raise its shrine capacity, granting a shrine per point raised. |
| **Adherents** | The currency. The audience a pageant wins you, spent on Swell. |
| **Spirit** | A spirit you attract with offerings, befriend with gifts, summon at the Altar, and who lustres your tiles. |
| **Clay** | A tile's body. Sets its domain (one or two) and, on the bare back face, its intrinsic effect and trigger. |
| **Glaze** | A tile's mineral coating. Sets the front face's effect and trigger. Carries no domain. Not to be confused with the realm's lid-glaze influence layer, which is purely visual. |
| **Atmosphere** | Oxidation or reduction: what a firing's fuel produces, and which of a glaze's two variants comes out. |
| **Lustre** | An ability a summoned spirit imparts into a finished tile in a separate lustring at the Altar, drawn from its bond-gated list: an iridescent sheen over the glaze. It carries the spirit's presence as well as its effect, and acts only while the glazed face is up. |
| **Biome** | The interior of any domain-influence region, clipped to the board. An area. |
| **Feature** | A distinct terrain object — waterfall, arch, geyser — spawning on a domain *boundary* where its conditions are met. An event, not an area. |
| **Viewer demand** | A structure a pageant's audience rewards (a meld, a chain, a burgeon stack). Domain-agnostic. The source of all points. |
| **Blight** | In solo play, a board condition that spreads each round and is pushed back by placing tiles. Not an opponent. |

## Scenes

The game is structured as these scenes:

### Title

- **New Awakening** → Character Creation
- **Load Realm** → load save state, open Realm
- **Settings** → tabs for sound and controls
- **Quit**

### Character Creation

Two independent picks: **who you look like** and **what you start with**.

#### Avatar — purely visual

Pick the one whose art you like. An avatar sets your appearance and the style and
colour of your realm's skybox, and nothing else. There is no mechanical reason to
prefer one, and no wrong choice.

| Avatar | Base look |
|---|---|
| Nurture | Gnome |
| Meander | Cat |
| Saturate | Frog / slime / salamander |
| Storm | Nuthatch / woodpecker |
| Tide | Octopus / cephalopod |
| Bogle | Shapeshifter / fox |
| Crest | Sheep / ram |
| Sunder | Elephant / rhino |
| Song | Whale |
| Wander | Horse / ox |
| Hibernate | Bear / wolf |
| Scorch | Lizard |

#### Starting kit — one of six domains

Chosen separately from a small set, one per domain. A kit gives typed starting
furniture and its designs, starting fruit and seeds, and a weighting on early reward
rolls.

| Kit | Domain |
|---|---|
| Forest | woodland, canopy, boreal |
| Grassland | plains, steppe, scrubland |
| Wetland | bog, tidepool, marsh, open water |
| Stone | rock, mountain, scree |
| Flame | desert, ember, ash |
| Gale | wind, storm, high air |

A starting kit **seeds the first few hours; it is not a class.** Nothing locks a
player to their opening domain — bags, furniture and friends can be steered wherever
they like, and a Forest start is a beginning, not an identity.

Twelve avatars against six kits gives 72 distinct openings from very little content.

### Realm

A floating rock, starting as a **radial hexagon of radius 3 — 37 hex spaces, 7
across** — centred on the board's origin, with a **shrine capacity of 2**. The board is
generated from its radius rather than stored as a list of spaces, so growth is a
matter of one number and an ordered set of wings (`adr/0015`).

**Shrines** — pieces you own and keep in the **Storeroom** until you place them. **Shrine
capacity** limits how many stand on the realm at once, and each may stand anywhere so long
as no two footprints collide; a Swell that raises capacity by one also grants a shrine.
Fruit placed in a shrine's **offering vessel** produces an effect, and a shrine whose vessel is empty projects nothing at all. An
offering sits there for a set number of parades and is then consumed. Offerings may be
pulled out and swapped early; a partly-consumed offering can be replaced later.

**Swell** — spend adherents accrued from pageants to grow the realm's size and raise
its shrine capacity. Growth has **three phases**. The first two Swells each add a
whole ring, taking the core to **radius 5 — 91 spaces** (where the original "10×10"
lands on a hex lattice) and the shrine capacity to **4**; the core never grows
concentrically again and the capacity never rises again. The next four each attach a
**wing** — one figure from a closed vocabulary of four, six or seven spaces each —
which the player sites anywhere edge-adjacent to the board and turns as they like.
Past the fourth wing a Swell grants nothing realm-side, so the realm's permanent
maximum is **115–119 spaces**. A wing is just more board: same lattice, no seam, no
rule knows a space is on one. Wings may be picked up and reattached with their
contents.

**Furniture** — each piece occupies a **footprint** of one to three spaces from a
closed set of five, turns in six 60° steps, and projects one **zone of domain
influence** grown from every space it occupies. Furniture is **carried** onto the
board: lift, aim, place, cancel, with the piece riding one targeted space and the
ground previewing what it would do. A placement must satisfy all of the piece's
**criteria** — drawn from five gate types (height, level footprint, domain influence
count, clearance, board position) — on **every** space of the footprint (`adr/0016`).
These zones affect shrines, and where zones overlap they either **meld** (different
types → a new type) or **burgeon** (same type → greater strength).

**Altar** — every realm must have one. It occupies a **triangle-three footprint** and
stands at the centre of a new realm. It asks for one thing of where it stands, **level
ground** under every space of that footprint, and it projects **no influence of its
own**. It is moved by the same **carry** verb furniture uses, and nothing else — there
is no second verb and nowhere to stow it. Unlike furniture, the Altar is affected by
the influence of **shrines**, which further shapes the outcome of everything done
here. Selecting it raises an **action ring** of its verbs, with **Carry** among them, so
opening it and lifting it never collide. Three actions:

- **Summon** — burn a flower arrangement to summon a met spirit for 3 parades; it
  lustres tiles while it stays (`adr/0029`).
- **Fire** — load a clay, a glaze and a fuel into the great grail to create a new tile,
  immediately. Shrines reaching the Altar gate which clays can be fired (`adr/0025`).
- **Lustre** — a bonded spirit imparts both an effect and its own presence into a
  finished tile, consenting to a future summoning in exchange for a place in the
  pageantry (`adr/0025`).

**Shipyard Mooring** — a five-hex pier wing every realm has from the start, where you
build and customise your Spelljammer-style ship and manage bag loadouts. It is the one
wing a rule knows about (`adr/0027`).

- **Parade** → transition animation of your ship leaving the realm for the expanse,
  then the Cosmic Parade scene.
- **Bags** → manage which loadouts are available to choose from on arrival.

### Cosmic Parade

Where bags of crafted tiles are played in pageants for crafting materials,
influence, and adherents.

Each parade ground has its own pattern of spaces. **Space shapes need not be equal in
size or shape within a ground** — a 4-player map might use a repeating
octagon-and-diamond combination, while a 2-player map uses plain repeating hexes.
Shapes should generally be regular and the layout pattern should repeat.

Whether grounds are plain hex or a mixed-polygon tiling is still undecided; see open
questions.

When the pageant ends, each player rolls dice — a number of dice determined by the
goals they achieved — for their rewards. Reward weighting comes from the arena, final
tile influence, and any effects granted by tiles.

## Pageant Rules

- A pageant is played by up to the maximum number of players the parade ground allows.
- Players take turns placing tiles, in **rounds**. A round is one turn per player and
  ends once every player has taken their turn.
- **Each turn:** draw tiles from your bag, choose one, place it in a valid position on
  the parade ground.
- Every tile states plainly what effect it has on the board and the **trigger state
  that flips it**.
- Tiles are two-faced. **After a tile flips twice** — back to its starting face — it
  is removed from the board and returned to the **bag** in play, unless the tile says
  otherwise.
- **Player interaction happens through tiles, never through combat.** Spirits do not
  fight each other. Choose a tile to advance your own goal, to create interactions
  with tiles on the board (including opponents'), or to disrupt an opponent's plan.
- The pageant ends once at least one player's **game end condition** triggers. End
  conditions are secret goals, drafted from a selection of options at the start of the
  pageant.

### Single player

A **blight** is spreading through the cosmic expanse, causing realms to decay. You
overcome its influence by playing tiles that cast spells and summon friendly
spirits. Summoned spirits act as **seeds**, affecting the landscape in
predetermined ways — you are building a mosaic.

The interest is in how lingering effects **fuse and influence each other** to create
new biomes and types, which in turn unlock new tile recipes. Tiles also flip when
their criteria are met.

### Multiplayer (2–4)

Realms are balanced to the intended player count. Each player holds a hidden
objective that triggers the game end.

The conflict is not combat — it is **competing for the appeal of a distant audience**
in a bid to win new adherents. Play is **not strictly zero-sum**: some tiles are
synergistic and a fusion can improve *both* players' scores. Scoring reflects this:

- Bonus score to the winning player.
- A separate award for the **percentage of a player's points that were earned through
  interaction with another player's tiles**.
- Total points represent **attention captured from different types of viewers**. The
  higher the table's total, the better everyone's rolls on crafting materials and loot
  tables.

So players are pushed to tangle their mosaics together even while racing secret goals.

## Systems

### Domain Influence

The central mechanic of *both* halves of the game: the area an object projects its
influence over.

In the realm, players should be **incentivised to rearrange** the furniture they have
collected. Influence creates a biome; fused with other influence, the domain
**generates terrain** from the overlap. For example, a mountain domain + a river
valley domain + an air domain might generate a **waterfall** in that area.

The goal is a cosmically-influenced garden where terrain is *grown* and customisable,
so that players want to decorate their realm and hang out in it. Because the realm is
3D, generated terrain has real height — it grows up out of the hex board rather than
recolouring it.

### Cosmic Fruits and Seeds

Feeding and offering fruit to spirits is how you attract them into your realm
through shrines.

- Fruit-bearing flora **grows from seeds**, provided the realm currently has the
  domain influences that plant requires.
- A spirit is drawn **per shrine**: the fruit offered picks the pool of spirits, and the
  influence on the shrine's hex picks within it (`adr/0029`). **Cooking** may later turn
  ingredients into the specific food a spirit prefers.
- **Flowers** grow too, on biome ground, and are picked. They are a realm-only material
  and never go into a tile. Their expected role is **divine gifts** that raise bond,
  with **flower arranging** as the way to make a better gift (`adr/0022`).

### Clay and Tile Firing

Tiles are fired from materials gathered in your realm and won as pageant rewards. A
tile is **clay + glaze + fuel**, with an optional **lustre** (`adr/0022`):

- **Clay** sets the tile's domain. It is dug from domain terrain, and the rare
  two-domain clays come only from melded biomes.
- **Glaze** is made from minerals deposited by terrain features (cobalt silt below a
  waterfall, for example) and sets the tile's effect.
- **Fuel** is consumed. It sets the kiln's atmosphere, oxidation or reduction, which
  decides which of the glaze's two variants comes out. It never makes a tile stronger.
- **Lustre** is a bonded spirit's ability, imparted in a separate lustring at the Altar
  as a sheen over the glaze. A tile carries at most one, permanently (`adr/0025`).

Firing is **deterministic and immediate**: one clay, glaze and fuel make one tile and are
all consumed. **Shrines gate clays** — a clay needs at least one shrine of each of its
domains reaching the Altar — and never change the tile (`adr/0025`). Tile rules come from
a closed vocabulary that describes itself (`adr/0024`).

Like a real tile, the front is glazed and the back is bare clay (`adr/0023`). Each face
has its own effect and its own flip trigger: the glaze's on the front, the clay's on the
back. Lustre acts only while the front is up, and only a lustre can keep a tile on the
board after its second flip.

### Spirits and Bonds

You can see your spirit friends roaming the garden and interact with them. **Divine
gifts** grow your bond with each spirit, unlocking new abilities and attracting new
spirit friends who see the effort and want to contribute to your growing cosmic
influence.

A spirit is unmet, visiting, summoned or away (`adr/0029`). A visitor stays while its
shrine still holds its fruit, and leaves a parting seed when it goes. While it is
present it lends a **boon** of ordinary influence. Bond is per spirit, rises by gifts
(one a parade, tastes discovered by giving), and a summoned spirit lustres tiles, at
most its bond tier per parade (`adr/0031`).

## First-Pass Scope

Called out explicitly in the design: **only one arena / parade ground is needed for
the first pass.**

## Settled Decisions

Decided; the document above reflects them. These are ADR candidates.

- **3D.** The pixel-mosaic art style sits on 3D geometry. The hex board has real
  dimension and terrain grows up out of it, so board spaces and tiles are volumes —
  `Node3D`/`Area3D` territory, and the repo's 3D skill set and
  `[layer_names] 3d_physics/*` conventions apply as written.
- **Tiles are the only playable object.** There is no separate card class. Tiles
  *occupy the role* cards play in the deckbuilding genre — drafted, drawn, acquired,
  combined — but everything is a tile. The four starting items are tiles. "Card" is
  retired as a noun in this project, and so is "deck": you own tiles in
  the **cabinet** and list them in **bags** (`adr/0026`).
- **"Influence" means domain projection, not currency.** The area a furniture piece,
  shrine, or tile projects over is *domain influence*, and keeps the name.
- **The currency is Adherents** — the audience a pageant wins you. It is what Swell
  costs.
- **Meld and Burgeon are the two overlap mechanics.** Different domain influences
  overlapping **meld** into a new type; the same domain influence overlapping itself
  **burgeons**, intensifying. These are the project's words for the pair.
- **Swell** remains the name for spending adherents to enlarge the realm.
- **Scoring is continuous and visible, with no printed tile values.** A tile has no
  intrinsic number; points come from what its *placement* achieves. The running score
  per player is shown and ticks up as tiles land, so players always have feedback on
  how a strategy is going. What stays secret is the drafted **objective**, not the
  score.
- **Viewer demands are domain-agnostic.** Each pageant's audience wants *structures* —
  a meld of any two domains, a chain of four, a burgeon stack of three, a flip
  triggered off a rival's tile — never a named domain. This is deliberate: a player's
  bag can never be locked out of scoring, which matters most early, when they hold
  only their avatar's starting domain. Domain-specific demands may layer on later as a
  bonus, once collections are wide enough to support them.
- **Fusion looks are authored, not computed.** Each domain combination gets a
  hand-picked **influence effect** (colour and animated glaze pattern) from a lookup table — never an
  arithmetic colour blend. Arithmetic mixing muddies precisely where the game needs
  clarity (a three-way overlap averages to brown), and flat bounded colour is what the
  mosaic art style is made of. The table is `.tres`-shaped, matching the project's
  data-in-Resources convention. The table is sparse and ordered, matching is greedy
  and consuming (largest authored subset first, ties on file order), a one-domain
  entry is the fallback, and depth amplifies an effect rather than selecting one
  (`adr/0004`, `adr/0017`).
- **A lustre comes from a bond-gated ability list per spirit.** Each spirit owns a
  tiered list of lustres; giving gifts raises bond and unlocks the higher tiers, and
  the player chooses which unlocked lustre to apply when firing (`adr/0007`, renamed by
  `adr/0022`). This follows the
  design's own line that gifts "grow their power and your bond, unlocking new
  abilities" — plural and bond-tied — and it keeps spirits characterful individuals
  rather than interchangeable reagents, which the pet-raising pillar needs. The cost
  is content: an ability list per spirit.
- **Tiles are assembled from slots, not from a recipe list.** A tile *is* its
  components: **clay** sets the domain, a mineral **glaze** sets the effect, **fuel**
  sets the atmosphere that picks the glaze's variant, and an optional **lustre** adds
  the bonded spirit's ability and presence. There is no authored recipe table, and a
  tile's parts are readable as its rules. Progression unlocks **new clays and glazes**,
  not recipes — so the word
  *recipe* should be retired from the design, since nothing looks one up. Discovery
  lives in the realm, where growing new biomes yields new materials; the kiln is where
  plans are executed, not where surprises happen.
- **Tile rules are a closed vocabulary that describes itself.** Where, whose, event and
  action, with an optional *for each* tally. `describe()` is the only rule text, places are
  adjacency-graph places never directions, no action grants points, and there is no target
  count or choice (`adr/0024`).
- **Firing and lustring are two Altar actions.** Firing is deterministic, immediate and
  one tile at a time; shrines gate clays by domain. Lustring is separate, free in M3,
  permanent, one per tile, and bond-gated (`adr/0025`).
- **The cabinet holds tiles and bags are loadouts.** The cabinet counts tiles with no
  capacity; a bag is a named list of 12 to 20 of them, at most 3 copies of a base tile,
  and is never edited automatically (`adr/0026`).
- **The Mooring is the one wing a rule knows.** A five-hex pier every realm starts with,
  outside Swell's four wings (`adr/0027`).
- **A tile is glazed on the front and bare clay on the back**, as real tiles are. Each
  face carries its own effect and its own flip trigger: the glaze's on the front, the
  clay's intrinsic one on the back. So the face that is showing always states what it
  does and what flips it. A lustre acts only while the front is up and never changes a
  trigger. Only a lustre can keep a tile on the board after its second flip, letting it
  manifest its spirit as a zone of influence, and it is never spent doing so. The tile
  counts as its clay's domain on both faces (`adr/0023`).
- **Furniture: pageants teach, the realm builds.** Pageant rewards drop *designs* for
  new furniture; the pieces themselves are built from realm materials — wood from the
  fruit trees you grow, clay, dye. Once a design is known it can be built again
  freely. This keeps the cozy half self-sufficient, since furniture is what projects
  domain influence and gating it behind wins would stall the whole realm, while
  parading still governs how much *variety* you have access to. It also closes the
  orchard loop: the trees grown for offerings supply the wood for the furniture that
  grows the trees. A name for "design" is still open — *cartoon* is the real
  mosaicist's term for a preparatory drawing and fits the craft, though *pattern* is
  the safer read.
- **Biomes are areas; features are events on edges.** Where domain influences overlap,
  the **interior** of the overlap becomes fused biome ground — walkable, planted,
  the new terrain type. Distinct **features** — a waterfall, an arch, a geyser — spawn
  only where a *boundary* meets that feature's conditions, which for a waterfall
  includes a height drop. This separates area from event the way real terrain reads,
  gives the waterfall its edge and its fall, and keeps blocking geometry out of zone
  interiors so a decorated garden stays walkable. Per-feature spawn conditions are
  authoring work still to be done.
- **The parade is the only unit of time.** Offerings last a number of parades, spirit
  visits last a number of parades, plants grow over parades. **Nothing advances while
  the player is in their realm** — decorating, rearranging, replanting and watching
  your friends are all free, and the clock ticks only when you choose to sail out.
  This protects the activity the game is built to encourage: a realm you want to hang
  around in cannot also punish you for hanging around. *Day* is retired as a unit.
  Note that this removes idle **decay**, not idle **motion** — the shifting skybox and
  roaming spirits animate continuously as cosmetic life, decoupled from the clock.
- **The blight is a spreading board condition, not an opponent.** A solo parade ground
  starts blighted and the rot creeps outward each round by a fixed rule; your tiles
  cleanse and claim it back. **No AI opponent is written** — which matters, because an
  AI that plays a spatial mosaic deckbuilder competently with hidden objectives is one
  of the hardest things this design could ask for, and a bad one would feel worse than
  none. Difficulty tunes through the spread rate. Failing a cleansing means
  withdrawing with a weak reward, not a game over; the blight presses without
  punishing, which the cozy framing needs.
- **Shrine capacity: how many shrines may stand at once, freely placed, footprints must not
  collide.** You own as many shrines as the capacity — two at the start, four after both ring
  Swells and never more — keep the unplaced ones in the Storeroom, and may put each anywhere
  on the realm while capacity allows. Only the shrines themselves may not collide; their **projected influence overlaps
  freely**, and overlapping shrine influence is a tool rather than a violation. Fruit goes
  in a shrine's **offering vessel**, one offering to a vessel, and an empty vessel projects
  nothing at all — no domain, no zone, nothing for the overlap tally to see.
- **Avatar and starting domain are separate choices.** The avatar is **purely
  visual** — a look and a skybox palette, picked because you like the art, with no
  mechanical weight whatsoever. The starting **kit** is a separate pick from a small
  set and carries the typed furniture, designs, fruit and seeds. This makes "mostly
  cosmetic" literally true instead of nearly true, and it dissolves the Bogle problem:
  a shapeshifter fox needs no special rule once avatars carry no rules.
- **Six domains: Forest, Grassland, Wetland, Stone, Flame, Gale** (working names).
  The original twelve collapsed — Forest absorbed Boreal Forest, Grassland absorbed
  Steppe and Scrubland, Wetland absorbed Bog, Tidepools and Deep Ocean. Six is driven
  by the authored-fusion decision: six domains make **every** possible overlap
  authorable, from 15 pairs through 20 triples to a single six-way, 57 combinations in
  all, against 286 for twelve domains counting only pairs and triples. It also matches
  the hex's six sides. All twelve avatars survive as art.
- **A starting kit seeds the opening hours; it is not a class.** Players steer their
  bags, furniture and friendships wherever they want. Nothing is locked to the domain
  you began with.
- **Burgeon raises the ground.** The same domain's influence overlapping itself lifts the
  hexes it covers, one discrete riser per overlap past the first, to a ceiling of four. A
  hex's height is derived from the influence on it, so removing furniture lowers the ground
  it raised.
- **The realm grows by rings, then wings.** The board is a radial hexagon generated from a
  radius — 37 spaces at the start — because a radial board has no privileged direction and
  reads as an island rather than a cut-out of graph paper. Two ring Swells take the core to
  91 and it never grows concentrically again; the next four Swells each attach a wing from a
  closed vocabulary of four figures, sited and turned by the player, edge-adjacent to any
  space the board already has. A wing is just more board — same lattice, no seam, relocatable
  with its contents — and the origin never moves, so nothing placed ever shifts.
- **Furniture is carried onto gated spaces.** A piece occupies one of five footprints at one
  of six orientations and projects exactly one influence zone, grown from every space it
  occupies; footprints never overlap, influence does. Placement is a **gate**: five criterion
  types, all of which must pass on every space of the footprint, and none of which may change
  what the piece projects. The verb is carry rather than drag, because the targeting state is
  where the arrangement puzzle actually happens and a held button would make studying the
  board cost the player their hand.
- **Swell is a ladder of six, priced 10 / 20 / 40 / 70 / 110 / 160.** Two ring Swells, each
  granting a ring of board and a point of shrine capacity, then four wing Swells granting
  board alone, then nothing realm-side — so the action simply becomes unavailable rather
  than ruinously expensive. 410 adherents buys the complete ladder, which is the anchor the
  pageant economy has to honour or revise deliberately. Affordability gates *entering* a
  Swell, the geometry is performed, and only a board that actually changed is charged for.
- **The Altar reads a per-domain count of the shrines reaching it.** For each domain, how
  many shrine zones cover at least one space of its triangle-three footprint, each shrine
  counted once however many of the three it reaches — so the footprint is a reach advantage
  and never a multiplier. **Shrines only:** furniture influence is not read. The range is
  0–4, the same ceiling as shrine capacity, and the reading is derived on demand and never
  stored, because an offering lapses between parades.

## Open Design Questions

Unresolved. Do not implement against these — they need decisions first.

**Parade ground geometry — hex, or a mixed-polygon tiling?** *Decision: prototype both
before committing.* Build two static 3D boards — geometry and a camera, no rules, no
tiles, no scoring — and compare whether the pattern reads at a glance, whether grown
terrain occludes neighbours, and whether the small interstitial shapes feel like
*places* or like *gaps*.

The trade-off being tested is player legibility. Plain repeating hexes are instantly
readable, share one grid system with the realm, and only need terrain generation
written once. A repeating pattern of different regular convex polygons gives **small
shapes at regular intervals that can denote fusing of domain influences** — a
dedicated physical home for interaction, which takes load off *communicating domain
influence* below, since fusion would not have to be communicated by tinting the main
spaces. It costs a second grid system: two sets of neighbour math, two
placement-validity systems, terrain generation twice.

**Viewer demand tuning.** The shape of scoring is settled, the numbers are not. How
many demands are active per pageant? Are they revealed on landing, before bag
selection? Are they shared by the table or one per player? Do they refresh mid-match?
Does satisfying a demand consume it, or does it keep paying?

**Communicating domain influence.** How is it shown on parade tiles and in the realm?
The sketch: colours, with fused domains mixing into new colours, plus swirling effects
— moving glaze emulating space dust or the domain's attributes. In 3D this question
also covers how influence reads on terrain that has height and may occlude itself.
The realm half is answered by `adr/0021`; the parade-tile half stays open.

**What ends a solo pageant?** Multiplayer ends when a drafted secret objective
triggers. Solo has no equivalent: options are a cleansing threshold (restore X% of the
board), a round limit, an objective draft of its own, or the blight being fully pushed
off the board. Related: does the blight spread purely deterministically, or react to
where the player has been strongest? And is there a campaign structure across
successive polluted realms, or are solo pageants standalone?

### Parked

Deferred, not blocking. Recorded so the reasoning is not lost.

**The four starting tiles** — *Meld, Evolve, Extend, Burgeon*, where the Meld tile was
meant to **force a meld to happen**. Named for the overlap mechanics they trigger, so
the set is a coherent pattern rather than a collision, but whether it is *interesting*
is unsettled and Evolve and Extend name no mechanic in this document yet.

The question underneath it is **where meld and burgeon fire**. In the realm they
happen automatically from how you arrange furniture — that is the whole arrangement
puzzle, and nothing needs forcing. A tile that forces a meld only earns its slot if
melding also happens **on the parade ground**, where you do not control adjacency and
an opponent may have placed the neighbour you need. Scoring settles part of this:
viewer demands reward melds and burgeon stacks on the parade ground, so overlap
mechanics **do** fire there, and a tile that forces one has something to do.

Lustring then largely settles the rest. Bond-gated lustres can include effects like
*meld without adjacency* — forcing a meld becomes something a player **earns by
bonding with a spirit**, which is a better home for it than a tile everyone starts
with. That points at retiring the Meld starting tile rather than defining it.

## Related Docs

- `CLAUDE.md` — repo conventions and tooling. Its *Project Overview*, *Architecture*,
  and *3D Physics Layers* sections are still TODO and should be filled from this
  document.
- `CONTRIBUTING.md` — branching, PR, and commit conventions.
- `documentation/adr/` — architecture decision records. Every entry under *Settled
  Decisions* that was hard to reverse, surprising without context, and the result of a
  real trade-off has one; the pure naming decisions do not, since renaming is
  mechanical. Open questions should graduate into ADRs as they are decided.

  | ADR | Decision |
  |---|---|
  | 0001 | 3D geometry with a pixel-mosaic art style |
  | 0002 | Tiles are the only playable object |
  | 0003 | Scoring is positional, continuous, and demand-driven |
  | 0004 | Fusion looks are authored, not computed |
  | 0005 | Six domains |
  | 0006 | Tiles are assembled from slots, not from recipes |
  | 0007 | Glazes come from bond-gated per-spirit ability lists (renamed lustre by 0022) |
  | 0008 | Biomes fill interiors; features spawn on boundaries |
  | 0009 | The parade is the only unit of time |
  | 0010 | The blight is a board condition, not an AI opponent |
  | 0011 | Furniture: pageants teach, the realm builds |
  | 0012 | Avatar and starting kit are separate choices |
  | 0013 | Repo layout follows the area labels |
  | 0014 | Burgeon raises the ground |
  | 0015 | The realm grows by rings, then wings |
  | 0016 | Furniture is carried onto gated spaces |
  | 0017 | Influence effects are matched greedily from a sparse table |
  | 0021 | Terrain grows from clipped regions |
  | 0022 | Tiles are clay, glaze and lustre, fired in an atmosphere |
  | 0023 | A tile is glazed on the front and bare clay on the back |
  | 0024 | Tile rules are a closed vocabulary that describes itself |
  | 0025 | Firing and lustring are two actions at the Altar |
  | 0026 | The cabinet holds tiles, and bags are loadouts |
  | 0027 | The Mooring is the one wing a rule knows |
  | 0028 | Spirit replaces Entity |
  | 0029 | Spirits are drawn by fruit and called by Summon |
  | 0030 | A parade passing is one ordered call |
  | 0031 | Bond is per spirit and lustres come from a summon |
- `documentation/plans/` — implementation plans for features in progress.
- `notes/` — working material. Not authoritative.
