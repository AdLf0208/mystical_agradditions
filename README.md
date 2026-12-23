# Mystical Agradditions for Horizon

A clean-room Rust port of **Mystical Agradditions 1.21.1-8.0.15**
(`BlakeBr0/MysticalAgradditions`, MIT), an add-on of Mystical Agriculture, for
Horizon 26.3 on the campaign pin `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`
with horizon-mixins `e59da909…`. Version **0.2.13**.

What it implements:

- the **six tier-6 crops**: nether star, dragon egg, gaia spirit, awakened
  draconium, neutronium and nitro crystal, each with its seeds, its essence and a
  crux block, plus insanium essence and insanium farmland. A crop grows through
  the wheat template's ages 0..7 on random ticks **only while its own crux stands
  two blocks below it**, bone meal is refused on it, and a harvest drops the
  jar's counts — one seed below age 7, one essence plus one seed at age 7;
- the **Wither drop** (`MobDropsHandler`): a killed Wither leaves a
  `withering_soul` on the jar's 35 % chance, and the `mob_drops` gamerule off
  leaves none. The **Ender Dragon's** eight `dragon_scale` are blocked at this
  pin (its death sequence never tells `living_drops`), so `dragon_scale` stays a
  recipe item without an acquisition path;
- the **six essence apples** (`EssenceAppleItem`/`EssenceAppleTier`): always
  edible food (nutrition 6/8/10/12/16/20) that applies its tier's effects at
  level II for the jar's 180 seconds, **added** to the duration the effect
  already had, and grants the absorption effect's hearts with it (8 points at
  level II = 4 hearts; the status alone draws none). Their consume effect is
  our own kind, handled by the `consume_effect` hook; `insanium_apple` is the
  one apple recipe carried (the other five need the parent's tier essences);
- the **six essence coals and their coal blocks** (`EssenceCoalItem`,
  `EssenceCoalBlockItem`): furnace fuels carrying the jar's own burn times,
  2400 for inferium doubling to 76800 for insanium, with each block item
  burning nine times its coal. The 26.3 `minecraft:cooking_fuel` component is
  what makes the furnace read them. Every coal block crafts from nine coals and
  uncrafts back; `insanium_coal` crafts from coal and two insanium essences (the
  other five coal recipes need the parent's tier essences);
- the **six paxels** (`EssencePaxelItem`, `ModItemTier`): inferium, prudentium,
  tertium, imperium, supremium and awakened supremium (the jar has no insanium
  paxel), each a pickaxe, axe and shovel in one carrying its tier's mining
  speed on all three mineable tags, its durability (half again the tier's, or
  unbreakable at the top two), its attack bonus and its enchantability as 26.3
  item components, plus the axe block transformer — a paxel strips a log like an
  axe (the shovel half is a gap: the component names one transformer);
- the **six molten fluids and their buckets** (`ModFluids`, `ModFluidTypes`):
  `molten_<tier>` for inferium, prudentium, tertium, imperium, supremium and
  soulium are world fluids carrying the jar's own tint over one shared
  still/flowing sprite, with a `molten_<tier>_bucket` item each. A bucket pours
  a source into the world and an empty bucket fills back from it; the fluid
  block is the pin's water-shaped world block, so it flows as water where the
  jar's block copies lava's properties (a recorded deviation);
- the **four nether/end ores** (`ModBlocks`): `nether_inferium_ore`,
  `nether_prosperity_ore`, `end_inferium_ore` and `end_prosperity_ore`, each with
  its 26.3 configured and placed feature (a `minecraft:ore` vein of 8 in
  netherrack or end stone, 16 or 12 tries per chunk at y 10..100) and the biome
  modifier that adds it to the nether or end biomes. Silk touch keeps the ore
  block; the essence the table names is the parent's item.
- the **creative tab** (`ModCreativeModeTabs.CREATIVE_TAB`): one tab titled
  "Mystical Agradditions" with the insanium-essence icon, listing every item
  this package registers in the jar's family order (blocks, then items, then
  the molten buckets). The pin's content API expresses it as one declaration
  under `data/mysticalagradditions/horizon/creative_tab/`;
- the **common config** (`config/ModConfigs.java`): `register_configs` declares
  `config/mysticalagradditions-common.toml`, which the game writes with the
  jar's defaults (`witheringSoulChance` 0.35, `dragonScalesAmount` 8,
  `fertilizableTier6Crops` false, `essenceAppleDuration` 180 and the four
  worldgen toggles true), and `config_loading`/`config_reloading` read it back.
  The soul chance, the dragon-scale amount and the apple duration drive the
  hooks live, so an edit applies without a relaunch; `fertilizableTier6Crops`
  is the tier flag the parent's fertilizer items read (not carried, and bone
  meal is not gated by it) and the worldgen toggles cannot switch the static
  biome modifiers off at this pin: both are recorded.
- the **infused farmland's block tint** (`client/handler/ColorHandler`): the
  `register_block_tint_sources` hook registers one tint layer for
  `insanium_farmland`, tier six's `0x40005E` (the model's faces carry
  `tintindex` 0). The six crops carry none: `Crop.getFlowerColor` is 0 for each
  of them, which is exactly the parent's condition for skipping a crop, so the
  flower faces stay the raw texture;
- the **item tints** (`ColorHandler.onItemColors`): the `register_item_tint_sources`
  hook adds two sources, `mysticalagradditions:farmland` and
  `mysticalagradditions:molten_bucket`, and `item_tint_source` answers them from
  the stack's item id: the farmland item gets the same tier-six colour (with an
  opaque alpha, which the item renderer reads), and each `molten_<tier>_bucket`
  gets its fluid's tint. The bucket icons are two shared layers (the fluid under
  the bucket), so the six buckets differ only by that tint.

The rest of the mod is a recorded gap list with the reason for each family
(`notes.md`, "Coverage").

## One package (the SDK format)

```text
mysticalagradditions.hmod        # the deliverable, built by `cargo horizon-mod build`
  horizon-mod.toml               # the only manifest: id/version/api/side + [native] pins
  Cargo.toml                     # one crate; depends on horizon-mod-api from .horizon/sdk/
  src/lib.rs                     # the one impl Hooks: register + loot_drops + living_drops + consume_effect + configs + block/item tints
  src/support.rs                 # the crops' BlockPart, the loot/mob-drop/consume-effect glue, the live config and the tints
  src/runtime.rs                 # the pure rules (49 tests): crops, harvest, config, mob drops, apples, coal, fluids, paxels, ores, creative tab, tints
  assets/mysticalagradditions/   # models, textures, blockstates, item definitions, lang
  data/mysticalagradditions/     # block/item declarations, loot tables, recipes, tags
  LICENSE, LICENSE-NOTICE.md, README.md
  uses.json                      # generated by the build: the API surface it uses
```

The carried files come from the exact ATM10 jar through
[`tools/carry_content.py`](tools/carry_content.py) (`--check` proves the tree
still matches; the shared crop-stage models come from the parent's MIT jar).
Local-only until publishing is approved (ARCHITECTURE.md §8).

## Build and check

The whole ladder runs GitHub-hosted (Tier G primary) on the author repo's
`test/github-actions-mysticalagradditions` branch: fmt, unit tests, clippy, the
package built twice byte-identical with `cargo horizon-mod check`/`fits`, and the
full in-game e2e with the inverted `SELFTEST` leg. No local cargo runs.

```sh
ports/tools/gh-slice.sh prepare mysticalagradditions   # exact slice bytes + workflow
ports/tools/gh-slice.sh dispatch mysticalagradditions  # ROUTE_DECISION, RUN_ID
ports/tools/gh-slice.sh mirror mysticalagradditions <run-id>  # logs + delivered .hmod
```

The carried content still matches the jar with
`python3 tools/carry_content.py --check`. `tools/e2e.sh` is the in-game scenario
the workflow runs; it honours `SELFTEST=1` (the growth inversion), `SELFTEST=apple`
(the apples' inversion), `SELFTEST=item-tint` (the item tints' inversion) and
`NEGATIVE=1` (the harvest inversion), each of which must exit non-zero. See
`notes.md` for the approach, the slice history,
deviations, gaps and the verification tables, and `FINDINGS.md` for the upstream
behaviour read.
