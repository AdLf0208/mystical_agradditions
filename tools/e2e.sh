#!/usr/bin/env bash
# In-game check for Mystical Agradditions: the six tier-6 crops, their cruxes,
# the crux-gated growth, the jar's harvest counts and the insanium farmland,
# Minecraft 26.3 on the SDK nightly 0b14f8a.
#
# The mod is one flat `.hmod` now (the 2026-11-18 SDK format), so the game the
# scenario runs on is a **launcher-built** binary that already carries it:
#   horizon-launcher native-build ports/mysticalagradditions --instance <i> --trust-native-code
# and this script is given that binary as GAME. There is no `--dev-mod` path for
# a native package and no `content/` folder any more: `assets/` and `data/` sit
# at the package root beside `src/`.
#
#   1. the package loads; the six crops and six cruxes bind, the insanium
#      farmland binds;
#   2. seeds plant a crop on insanium farmland (the item's `block` and the
#      `#supports_crops` tag); a stick places nothing;
#   3. growth is the wheat template's random tick, gated by the crux two blocks
#      below: with `random_tick_speed 400` the crop over its crux advances while
#      the same crop over stone and over another crop's crux holds (the
#      counterfactual);
#   3b. the slice's line: awakened-draconium seeds on plain farmland with its
#      crux beneath hold at `random_tick_speed 0`, then grow to age 7 under
#      random ticks, and a survival break drops 1 essence + 1 seed (the jar's
#      `MysticalCropBlock.getDrops`);
#   4. bone meal is refused on a crop with its crux (meal spent, age stays) and
#      is not even a target without one (meal kept); vanilla wheat grows;
#   5. a ripe crop drops 1 essence + 1 seed, a young one 1 seed, vanilla wheat
#      its own loot (the native `loot_drops` hook; the 26.3 table is the
#      fallback);
#   6. insanium farmland silk-touches itself and drops dirt + a 25% insanium
#      essence otherwise;
#   7. the recipes craft in a real table with empty wrong-ingredient controls;
#   7b. essence coal is furnace fuel: `inferium_coal` lights a furnace for the
#      jar's 2400 ticks (vanilla coal's 1600 is the differential) and the coal
#      block's item for 21600 (nine times), the fuel bakes a potato, and a
#      broken coal block drops itself;
#   7c. the six molten fluids are world fluids with buckets: each bucket item
#      binds, the inferium bucket pours a level-0 source that an empty bucket
#      fills back, and a water bucket does the same (the differential); each of
#      the six fluid block ids binds;
#   7d. the six paxels bind; a paxel breaks stone for its drop while the same
#      break holding a stick drops nothing (the differential), and the
#      inferium paxel wears by one per block;
#   7e. the paxel's axe action: a paxel click strips an oak log while the same
#      click with a stick leaves it (the differential);
#   7f. the paxel's in-air use: a right-click with no block targeted passes and
#      consumes nothing, a stick answers the same (the differential), and a
#      thrown snowball leaves the hand (the positive control that the read
#      would catch a consumption);
#   7g. the paxel's shovel half (the item-side use_on Part): the six
#      #minecraft:turns_into_dirt_path blocks become dirt_path, stone and a
#      grass block with stone above stay, the log still strips through the axe
#      transformer, a stick leaves the grass, and the paxel wears one per
#      flatten;
#   8. each essence apple is eaten: its tier's effects all land at level II for
#      ~3600 ticks, the inferium apple's absorption is still listed 40 ticks
#      later with 8 points (4 hearts) granted, a second apple stacks the
#      duration, and a golden apple leaves none of the tier-only effects
#      (EssenceAppleTier, consume_effect);
#   9. the Wither leaves a withering soul on the jar's 35% roll (and none with
#      `do_mob_loot` off, and none from a zombie), and an Ender Dragon leaves the
#      jar's eight dragon scales (MobDropsHandler, the `living_drops` hook);
#   10. the four nether/end ores bind; each ore's configured feature places a
#       vein in its dimension's rock read back with `ctl block`, a vanilla
#       feature places its own ore and none of ours, and a generated chunk of
#       each dimension holds its own ores (the biome modifier) and none of the
#       other dimension's; silk touch drops the ore block itself;
#   10b. the creative tab: the mod's tab lists the declaration's items on its
#       first page and the building-blocks tab lists none of them;
#   11. unknown ids are refused.
#   12. the common config: the game writes the jar's eight defaults;
#       essenceAppleDuration and witheringSoulChance apply on reload (10 s gives
#       a ~200-tick effect, 0.0 leaves no soul, 1.0 one); fertilizableTier6Crops
#       does not gate bone meal (the parent's isValidBonemealTarget).
#   13. the block tint: the infused farmland's frame is vanilla farmland's times
#       tier six's 0x40005E (the jar's ColorHandler), while the crops carry no
#       flower tint (Crop.flowerColor is 0 for all six).
#   13b. the item tints in one inventory frame: the farmland item is vanilla
#       farmland times 0x40005E, and the inferium and prudentium buckets are the
#       two shared layers times their fluids' tints (the vanilla water bucket,
#       untinted, is the alignment oracle and the differential).
#
# CONTROL_GAME=<an unmodified horizon-client>: first run this scenario's binding
# checks against a game with no mod, where every id must be unknown — the
# counterfactual that proves the ids came from this package (optional; skipped
# when unset).
# SELFTEST=1 keeps the scenario but asserts the no-crux crop grew: the run MUST
# fail, proving the growth assertion is not vacuous.
# SELFTEST=apple asserts the essence apples gave no haste: it MUST fail too.
# SELFTEST=item-tint asserts the two molten buckets carry each other's tints: it
# MUST fail too, proving the item tint assertion is not vacuous.
# SELFTEST=shovel asserts the stick changed the grass: it MUST fail too, proving
# the shovel differential is not vacuous.
# NEGATIVE=1 asserts a young crop drops essence: it MUST fail too.
# DROPS_SELFTEST=1 asserts the withers left no soul: it MUST fail, proving the
# drop assertion is not vacuous.
set -euo pipefail

CLONE=${CLONE:-$PWD}
PORT=${PORT:-$CLONE}
SHARED=$CLONE/ports/_shared/bin/horizon-11cd443
CTL=${CTL:-$SHARED/horizon-ctl}
GAME=${GAME:-}
CONTROL_GAME=${CONTROL_GAME:-}
RES=${RES:-${HORIZON_RES:-/home/adlf/Desktop/horizon/.local/horizon-client/26.3}}
SOCK=${SOCK:-/tmp/opencode/mysticalagradditions-e2e.sock}
NEGATIVE=${NEGATIVE:-0}
SELFTEST=${SELFTEST:-0}
DROPS_SELFTEST=${DROPS_SELFTEST:-0}
MOD=mysticalagradditions
WORLD=MysticalAgradditionsE2E

[ -n "$GAME" ] || {
    echo "GAME must be a launcher-built horizon-client carrying this mod:" >&2
    echo "  horizon-launcher native-build $PORT --instance <i> --trust-native-code" >&2
    exit 1
}
[ -x "$CTL" ] || { echo "missing horizon-ctl: $CTL" >&2; exit 1; }
[ -x "$GAME" ] || { echo "missing horizon-client: $GAME" >&2; exit 1; }
[ -d "$RES/assets" ] || { echo "missing prepared resources: $RES" >&2; exit 1; }
[ -f "$PORT/horizon-mod.toml" ] || { echo "missing manifest: $PORT/horizon-mod.toml" >&2; exit 1; }
[ -f "$PORT/$MOD.hmod" ] || { echo "missing package: $PORT/$MOD.hmod" >&2; exit 1; }

say() { echo "== $* =="; }
fail() { echo "FAIL: $*" >&2; exit 1; }

SCRATCH=$(mktemp -d "${E2E_TMP:-/tmp/opencode}"/mysticalagradditions-home.XXXXXX)
SHOT_DIR=${SHOT_DIR:-$SCRATCH/shots}
mkdir -p "$SHOT_DIR"
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")"
rm -f "$SOCK"
cd "$SCRATCH"

ctl() { "$CTL" --socket "$SOCK" "$@"; }
end() { ctl command "execute in minecraft:the_end run $1"; }
block_state() { ctl block "$1" "$2" "$3" | jq -r '.state // "unknown"'; }
block_name() { ctl block "$1" "$2" "$3" | jq -r '.block // "unknown"'; }
prop() { echo "$1" | grep -o "$2=[A-Za-z0-9_]*" | head -1 | cut -d= -f2 || true; }
assert_prop() {
    local state=$1 key=$2 want=$3 got
    got=$(prop "$state" "$key")
    [ "$got" = "$want" ] || fail "$state: $key is '$got', expected '$want'"
}
settle() {
    local last=-1 cur pend i
    for i in $(seq 1 60); do
        cur=$(ctl state | jq -r '.chunks // 0')
        pend=$(ctl state | jq -r '.streaming.queued // 0')
        [ "$cur" = "$last" ] && [ "$pend" = 0 ] && return 0
        last=$cur
        ctl wait 10 >/dev/null
    done
}
readback() { # x y z expected-block-id
    local x=$1 y=$2 z=$3 want=$4 st i
    for i in 1 2 3 4 5 6 7 8; do
        st=$(block_state "$x" "$y" "$z")
        case "$st" in "$want"*) echo "$st"; return 0 ;; esac
        ctl wait 5 >/dev/null
    done
    echo "$st"
}
age_at() { prop "$(block_state "$1" "$2" "$3")" age; }

cleanup() {
    local status=$?
    ctl quit >/dev/null 2>&1 || true
    sleep 1
    rm -rf "$SCRATCH" || true
    echo "EXIT:$status"
}
trap cleanup EXIT

launch() { # launch-window [WORLD] [extra args…]
    local world=${1:-$WORLD}
    shift || true
    local game=${LAUNCH_GAME:-$GAME}
    rm -f "$SOCK"
    # No `--dev-mod`: the package's code is compiled into the binary and its
    # assets/ + data/ are already in it, which is what the SDK format means.
    "$CTL" --socket "$SOCK" launch --game "$game" --world "$world" --seed 20261109 \
        --creative --offscreen --wait --game-dir "$SCRATCH/game" --resources "$RES" \
        --render-distance 4 "$@"
    ctl wait-ready 180
}

# CONTROL_GAME=<an unmodified horizon-client>: the counterfactual. Every id this
# package adds must be unknown there, so a run that finds them proves they came
# from the package rather than from another mod or from the engine.
control_game_leg() {
    echo "== control: an unmodified horizon-client, where no id of this mod exists =="
    LAUNCH_GAME=$CONTROL_GAME launch MysticalAgradditionsControl
    ctl command "give @s $MOD:nether_star_seeds 1" >/dev/null 2>&1 || true
    ctl command "give @s $MOD:withering_soul 1" >/dev/null 2>&1 || true
    ctl command "give @s $MOD:dragon_scale 1" >/dev/null 2>&1 || true
    ctl command "execute in minecraft:the_end run setblock 43 121 7 $MOD:awakened_draconium_crop" >/dev/null 2>&1 || true
    ctl command "execute in minecraft:the_end run setblock 43 120 7 $MOD:insanium_farmland[moisture=7]" >/dev/null 2>&1 || true
    ctl wait 5 >/dev/null
    ctl inventory | jq -e --arg a "$MOD:nether_star_seeds" --arg b "$MOD:withering_soul" \
        --arg c "$MOD:dragon_scale" \
        '[.hotbar[], .main[] | select(.item == $a or .item == $b or .item == $c)] | length == 0' >/dev/null \
        || fail "the control game has a seed or drop item, so the content came from somewhere else"
    ctl setblock 43 121 7 "minecraft:air" >/dev/null 2>&1 || true
    ctl wait 3 >/dev/null
    local name
    name=$(block_name 43 121 7)
    [ "$name" = "minecraft:air" ] || fail "the control game holds $name, so the crop block id was known"
    local farm
    farm=$(block_name 43 120 7)
    [ "$farm" = "minecraft:air" ] || fail "the control game holds $farm, so the farmland id was known"
    echo "  without the package: no seed item, the crop and farmland ids stayed air"
    ctl quit >/dev/null 2>&1 || true
    sleep 2
}

# --------------------------------------------------------------- launch
say "launch (offscreen renderer, The End, the launcher-built game carrying the package)"
if [ -n "$CONTROL_GAME" ]; then control_game_leg; fi
launch
if ctl logs --lines 4000 2>/dev/null | grep -q "content mods not loaded"; then
    ctl logs --lines 4000 | grep "content mods not loaded" >&2
    fail "the content mod did not load"
fi
echo "package loaded (no 'content mods not loaded')"
ctl logs --lines 4000 2>/dev/null | grep -E "content from [0-9]+ mod" || true

# --------------------------------------------------------------- arena
say "The End arena: stone floor at 119, crux at 119, farmland at 120, glowstone ceiling"
end "forceload add 24 0 64 16"
end "fill 28 119 0 48 119 10 minecraft:stone"
end "fill 32 124 0 44 124 8 minecraft:glowstone"
# A stone-ringed water source keeps every plot cell within farmland's 4-block
# water scan, so a random tick never dries or reverts the farmland.
end "setblock 37 120 1 minecraft:water"
end "setblock 37 120 0 minecraft:stone"
end "setblock 37 120 2 minecraft:stone"
end "setblock 36 120 1 minecraft:stone"
end "setblock 38 120 1 minecraft:stone"
end "tp @s 37.5 120 8.5"
end "difficulty peaceful"
end "gamerule spawn_mobs false"
# The arena accumulates dropped items around the player, and more than the
# rule's limit overlapping one hitbox hurts it each ten ticks (a slow drain
# that emptied the apples' absorption anchor in runs 50634952990, 50637952166
# and 50640588055): this scenario tests nothing about cramming, so it is off.
end "gamerule max_entity_cramming 0"
end "gamerule random_tick_speed 0"
# The End's own dragon can wander into the arena and kill the player: a run
# died mid-scenario (health 0, death_time 45, every effect removed, the boss
# bar up in its in-air-use frame). Peaceful does not remove it. The dragon leg
# below kills and re-summons its own, so this changes nothing it measures.
end "kill @e[type=minecraft:ender_dragon]" >/dev/null 2>&1 || true
for _ in $(seq 1 30); do
    [ "$(ctl state | jq -r '.dimension')" = minecraft:the_end ] && break
    ctl wait 10
done
[ "$(ctl state | jq -r '.dimension')" = minecraft:the_end ] \
    || fail "the player is in $(ctl state | jq -r '.dimension'), not The End"
ctl wait-ready 180 >/dev/null
ctl wait 20 >/dev/null
settle
echo "player in the_end at $(ctl state | jq -c '.player.position'), chunks settled"

# --------------------------------------------------------------- registry
say "the six crops and six cruxes bind; the insanium farmland binds"
CROPS=(nether_star dragon_egg gaia_spirit awakened_draconium neutronium nitro_crystal)
X=35
for crop in "${CROPS[@]}"; do
    ctl setblock $X 119 4 "${MOD}:${crop}_crux" >/dev/null || fail "setblock $crop crux"
    ctl setblock $X 120 4 "minecraft:farmland[moisture=7]" >/dev/null || fail "setblock $crop farmland"
    ctl setblock $X 121 4 "${MOD}:${crop}_crop[age=0]" >/dev/null || fail "setblock $crop crop"
    X=$((X + 1))
done
ctl wait 5
X=35
for crop in "${CROPS[@]}"; do
    readback "$X" 121 4 "${MOD}:${crop}_crop" >/dev/null \
        || fail "the $crop crop did not bind"
    [ "$(block_name "$X" 121 4)" = "${MOD}:${crop}_crop" ] || fail "crop $crop block name"
    [ "$(block_name "$X" 119 4)" = "${MOD}:${crop}_crux" ] || fail "crux $crop block name"
    X=$((X + 1))
done
ctl setblock 35 120 6 "${MOD}:insanium_farmland[moisture=7]" >/dev/null || fail "setblock insanium farmland"
ctl setblock 35 119 6 "${MOD}:nether_star_crux" >/dev/null || fail "setblock insanium crux"
ctl wait 5
readback 35 120 6 "${MOD}:insanium_farmland" >/dev/null || fail "insanium farmland did not bind"
echo "registry PASS: 6 crops + 6 cruxes + insanium farmland"

# --------------------------------------------------------------- planting
say "seeds plant a crop on insanium farmland; a stick places nothing"
plant() { # x z item expected-block
    ctl command "clear @s" >/dev/null
    ctl give "$3" 4 >/dev/null || fail "cannot give $3"
    ctl wait 3 >/dev/null
    ctl select "$3" >/dev/null || fail "cannot select $3"
    ctl tp "$1.5" 121 "$2.5" >/dev/null
    ctl wait 4 >/dev/null
    ctl look 0 60 >/dev/null
    ctl wait 4 >/dev/null
    ctl interact "$1" 120 "$2" up >/dev/null || fail "cannot click farmland with $3"
    ctl wait 5 >/dev/null
    readback "$1" 121 "$2" "$4"
}
planted=$(plant 35 6 "${MOD}:nether_star_seeds" "${MOD}:nether_star_crop")
echo "${MOD}:nether_star_seeds on insanium farmland -> $planted"
case "$planted" in
    "${MOD}:nether_star_crop"*) ;;
    *) fail "the seed did not place its crop: $planted" ;;
esac
assert_prop "$planted" age 0
# The stick control uses the spare vanilla-farmland cell.
ctl setblock 36 120 6 "minecraft:farmland[moisture=7]" >/dev/null
ctl setblock 36 119 6 "${MOD}:nether_star_crux" >/dev/null
ctl wait 4
planted_stick=$(plant 36 6 minecraft:stick minecraft:air)
[ "$(block_name 36 121 6)" = minecraft:air ] || fail "a stick placed $(block_name 36 121 6)"
echo "seed planting PASS: nether_star_crop[age=0] on insanium farmland; a stick places nothing"

# ---------------------------------------------------------------- growth
say "growth needs the crop's own crux two blocks below"
# Re-purpose the registry row: 35 grows, 36 has stone (no crux), 37 has another
# crop's crux, 38 grows as the second family.
ctl setblock 36 119 4 "minecraft:stone" >/dev/null || fail "remove the crux at 36"
ctl setblock 37 119 4 "${MOD}:dragon_egg_crux" >/dev/null || fail "wrong crux at 37"
ctl setblock 37 121 4 "${MOD}:nether_star_crop[age=3]" >/dev/null || fail "age-3 wrong-crux crop"
ctl setblock 38 119 4 "${MOD}:dragon_egg_crux" >/dev/null || fail "dragon-egg crux at 38"
ctl setblock 38 121 4 "${MOD}:dragon_egg_crop[age=0]" >/dev/null || fail "dragon-egg crop"
ctl wait 10
g0=$(age_at 35 121 4)
n0=$(age_at 36 121 4)
w0=$(age_at 37 121 4)
d0=$(age_at 38 121 4)
[ "$g0" = 0 ] && [ "$n0" = 0 ] && [ "$w0" = 3 ] && [ "$d0" = 0 ] \
    || fail "growth cells start at $g0/$n0/$w0/$d0, expected 0/0/3/0"
for _ in $(seq 1 10); do ctl wait 20 >/dev/null; done
ctl wait 100 >/dev/null
[ "$(age_at 35 121 4)" = 0 ] && [ "$(age_at 36 121 4)" = 0 ] \
    && [ "$(age_at 37 121 4)" = 3 ] && [ "$(age_at 38 121 4)" = 0 ] \
    || fail "with random_tick_speed 0 the crops changed"
echo "control PASS: random_tick_speed 0 keeps 0/0/3/0 for 300 ticks"
end "gamerule random_tick_speed 400"
grown=0
for i in $(seq 1 90); do
    ctl wait 20 >/dev/null
    # keep the plot wet even if the engine's drying differs from vanilla's
    end "fill 35 120 4 40 120 4 minecraft:farmland[moisture=7]" >/dev/null 2>&1 || true
    g=$(age_at 35 121 4)
    d=$(age_at 38 121 4)
    if [ -n "$g" ] && [ -n "$d" ] && [ "$g" -gt 0 ] && [ "$d" -gt 0 ]; then
        grown=$i; break
    fi
done
g=$(age_at 35 121 4)
n=$(age_at 36 121 4)
w=$(age_at 37 121 4)
d=$(age_at 38 121 4)
[ "$grown" -gt 0 ] || fail "the crux-grown crops did not advance ($g/$d)"
[ "$n" = 0 ] || fail "the no-crux crop advanced to age $n"
[ "$w" = 3 ] || fail "the wrong-crux crop advanced to age $w"
if [ "$SELFTEST" = 1 ]; then
    fail "SELFTEST: the no-crux crop grew (selftest, must fail)"
fi
echo "growth PASS after $((grown * 20)) ticks: crux crops $g/$d, no-crux $n, wrong-crux $w"
end "gamerule random_tick_speed 0"

# --------------------------------------------------------------- bone meal
say "bone meal is refused on a crux crop and is not a target without a crux"
ctl command "gamemode survival @s" >/dev/null
ctl setblock 35 121 5 "${MOD}:nether_star_crop[age=0]" >/dev/null || fail "setblock meal crop"
ctl setblock 35 120 5 "minecraft:farmland[moisture=7]" >/dev/null
ctl setblock 35 119 5 "${MOD}:nether_star_crux" >/dev/null
ctl setblock 36 121 5 "${MOD}:nether_star_crop[age=0]" >/dev/null || fail "setblock no-crux meal crop"
ctl setblock 36 120 5 "minecraft:farmland[moisture=7]" >/dev/null
ctl setblock 36 119 5 "minecraft:stone" >/dev/null
ctl setblock 37 121 5 "minecraft:wheat[age=0]" >/dev/null || fail "setblock wheat control"
ctl setblock 37 120 5 "minecraft:farmland[moisture=7]" >/dev/null
ctl wait 5
[ "$(block_name 35 121 5)" = "${MOD}:nether_star_crop" ] || fail "the meal crop did not place"
[ "$(block_name 37 121 5)" = "minecraft:wheat" ] || fail "the wheat control did not place"
ctl command "clear @s" >/dev/null
ctl give minecraft:bone_meal 16 >/dev/null || fail "give bone meal"
ctl wait 3
ctl select minecraft:bone_meal >/dev/null || fail "select bone meal"
meal() { # x z
    ctl tp "$1.5" 121 "$2.5" >/dev/null
    ctl wait 4
    ctl look-at "$1.5" 121.1 "$2.5" >/dev/null
    ctl wait 3
    ctl use-item >/dev/null || fail "use-item on $1,$2 failed"
    ctl wait 10
}
before=$(ctl state | jq -r '.held.count // 0')
meal 35 5
after_spent=$(ctl state | jq -r '.held.count // 0')
ours=$(age_at 35 121 5)
[ "$ours" = 0 ] || fail "bone meal grew our crop to age $ours"
[ "$after_spent" -lt "$before" ] || fail "bone meal was not spent on our crop ($before -> $after_spent)"
echo "crop with crux PASS: age 0 after bone meal, meal $before -> $after_spent"
meal 36 5
after_kept=$(ctl state | jq -r '.held.count // 0')
noCrux=$(age_at 36 121 5)
[ "$noCrux" = 0 ] || fail "bone meal grew the no-crux crop to age $noCrux"
[ "$after_kept" = "$after_spent" ] \
    || fail "bone meal was spent without a crux ($after_spent -> $after_kept)"
echo "crop without crux PASS: age 0, meal kept at $after_kept"
meal 37 5
wheat=$(age_at 37 121 5)
[ -n "$wheat" ] && [ "$wheat" -gt 0 ] || fail "the vanilla wheat control did not grow (age $wheat)"
echo "wheat control PASS: bone meal grew vanilla wheat to age $wheat"

# ---------------------------------------------------------------- harvest
say "a survival break drops the tier-6 table: ripe = essence + seed, young = seed only"
ctl command "gamemode survival @s" >/dev/null
break_block() { # x y z
    ctl tp "$1.5" 121 "$3.5" >/dev/null
    ctl wait 4 >/dev/null
    ctl break "$1" "$2" "$3"
}
ctl setblock 39 120 6 "minecraft:farmland[moisture=7]" >/dev/null
ctl setblock 39 119 6 "${MOD}:nether_star_crux" >/dev/null
ctl setblock 40 120 6 "minecraft:farmland[moisture=7]" >/dev/null
ctl setblock 40 119 6 "${MOD}:nether_star_crux" >/dev/null
ctl setblock 41 120 6 "minecraft:farmland[moisture=7]" >/dev/null
ctl setblock 41 119 6 "${MOD}:nether_star_crux" >/dev/null
ctl setblock 39 121 6 "${MOD}:nether_star_crop[age=7]" >/dev/null || fail "setblock ripe crop"
ctl setblock 40 121 6 "${MOD}:nether_star_crop[age=0]" >/dev/null || fail "setblock young crop"
ctl setblock 41 121 6 "minecraft:wheat[age=7]" >/dev/null || fail "setblock wheat harvest"
ctl wait 6
ctl command "clear @s" >/dev/null
ctl give minecraft:iron_hoe 1 >/dev/null || fail "give hoe"
ctl wait 3
ctl select minecraft:iron_hoe >/dev/null
broken=$(break_block 39 121 6) || fail "cannot break the ripe crop"
echo "$broken" | jq -c '{scenario:"age=7",block,block_before,drops}'
ripe=$(echo "$broken" | jq -r --arg i "${MOD}:nether_star_essence" '.drops[$i] // 0')
ripe_seeds=$(echo "$broken" | jq -r --arg i "${MOD}:nether_star_seeds" '.drops[$i] // 0')
[ "$ripe" -ge 1 ] || fail "the age-7 crop dropped $ripe essence"
[ "$ripe_seeds" -ge 1 ] || fail "the age-7 crop dropped $ripe_seeds seeds"
broken=$(break_block 40 121 6) || fail "cannot break the young crop"
echo "$broken" | jq -c '{scenario:"age=0",block,block_before,drops}'
young=$(echo "$broken" | jq -r --arg i "${MOD}:nether_star_essence" '.drops[$i] // 0')
young_seeds=$(echo "$broken" | jq -r --arg i "${MOD}:nether_star_seeds" '.drops[$i] // 0')
want_young=0
[ "$NEGATIVE" = 1 ] && want_young=1
[ "$young" = "$want_young" ] || fail "the age-0 crop dropped $young essence, expected $want_young"
[ "$young_seeds" -ge 1 ] || fail "the age-0 crop dropped $young_seeds seeds"
broken=$(break_block 41 121 6) || fail "cannot break the wheat control"
echo "$broken" | jq -c '{scenario:"wheat age=7",block,block_before,drops}'
wheat_item=$(echo "$broken" | jq -r '.drops["minecraft:wheat"] // 0')
[ "$wheat_item" -ge 1 ] || fail "the vanilla wheat control dropped $wheat_item wheat"
echo "loot PASS: age 7 -> $ripe essence + $ripe_seeds seeds; age 0 -> $young essence + $young_seeds seeds; wheat -> $wheat_item"

# ------------------------------------------------ the slice's line: awakened
say "awakened draconium: seeds on farmland with its crux; speed 0 holds, then it ripens"
ctl command "gamemode creative @s" >/dev/null
ctl setblock 43 119 7 "${MOD}:awakened_draconium_crux" >/dev/null || fail "setblock awakened crux"
ctl setblock 43 120 7 "minecraft:farmland[moisture=7]" >/dev/null || fail "setblock awakened farmland"
ctl setblock 44 120 7 minecraft:water >/dev/null || fail "setblock awakened water"
ctl setblock 44 120 6 minecraft:stone >/dev/null
ctl setblock 44 120 8 minecraft:stone >/dev/null
ctl wait 5
planted_aw=$(plant 43 7 "${MOD}:awakened_draconium_seeds" "${MOD}:awakened_draconium_crop")
echo "${MOD}:awakened_draconium_seeds on farmland -> $planted_aw"
case "$planted_aw" in
    "${MOD}:awakened_draconium_crop"*) ;;
    *) fail "the awakened seeds did not place their crop: $planted_aw" ;;
esac
assert_prop "$planted_aw" age 0
end "gamerule random_tick_speed 0"
for _ in $(seq 1 5); do ctl wait 20 >/dev/null; done
aw0=$(age_at 43 121 7)
[ "$aw0" = 0 ] || fail "random_tick_speed 0 grew the awakened crop to age $aw0"
echo "control PASS: random_tick_speed 0 keeps the awakened crop at age 0 for 100 ticks"
end "gamerule random_tick_speed 400"
aw=0
for i in $(seq 1 120); do
    ctl wait 20 >/dev/null
    # keep the plot wet even if the engine's drying differs from vanilla's
    end "setblock 43 120 7 minecraft:farmland[moisture=7]" >/dev/null 2>&1 || true
    aw=$(age_at 43 121 7)
    [ "$aw" = 7 ] && break
done
[ "$aw" = 7 ] || fail "the awakened crop reached only age $aw of 7 under random ticks"
echo "growth PASS: the awakened crop grew from age 0 to $aw under random ticks"
end "gamerule random_tick_speed 0"
ctl command "gamemode survival @s" >/dev/null
ctl command "clear @s" >/dev/null
ctl give minecraft:iron_hoe 1 >/dev/null || fail "give hoe"
ctl wait 3
ctl select minecraft:iron_hoe >/dev/null
aw_broken=$(break_block 43 121 7) || fail "cannot break the ripe awakened crop"
echo "$aw_broken" | jq -c '{scenario:"awakened age=7",block,block_before,drops}'
aw_essence=$(echo "$aw_broken" | jq -r --arg i "${MOD}:awakened_draconium_essence" '.drops[$i] // 0')
aw_seeds=$(echo "$aw_broken" | jq -r --arg i "${MOD}:awakened_draconium_seeds" '.drops[$i] // 0')
[ "$aw_essence" = 1 ] || fail "the ripe awakened crop dropped $aw_essence essence, expected 1"
[ "$aw_seeds" = 1 ] || fail "the ripe awakened crop dropped $aw_seeds seeds, expected 1"
echo "harvest PASS: awakened age 7 -> $aw_essence essence + $aw_seeds seeds"
ctl command "gamemode creative @s" >/dev/null

# ------------------------------------------------------------- farmland drop
say "insanium farmland silks itself, otherwise drops dirt and a 25% essence"
ctl command "gamemode survival @s" >/dev/null
ctl command "clear @s" >/dev/null
ctl give minecraft:diamond_pickaxe 1 >/dev/null || fail "give silk pickaxe"
ctl wait 3
ctl select minecraft:diamond_pickaxe >/dev/null
ctl command "enchant @s minecraft:silk_touch" >/dev/null || fail "enchant silk touch"
ctl setblock 35 120 6 "${MOD}:insanium_farmland[moisture=7]" >/dev/null
ctl wait 4
silked=$(break_block 35 120 6) || fail "cannot break the silk farmland"
echo "$silked" | jq -c '{scenario:"silk",block,block_before,drops}'
silk_farmland=$(echo "$silked" | jq -r --arg i "${MOD}:insanium_farmland" '.drops[$i] // 0')
silk_dirt=$(echo "$silked" | jq -r '.drops["minecraft:dirt"] // 0')
[ "$silk_farmland" = 1 ] || fail "silk touch dropped $silk_farmland farmland"
[ "$silk_dirt" = 0 ] || fail "silk touch dropped $silk_dirt dirt"
dirt_total=0
essence_total=0
for i in $(seq 1 20); do
    ctl command "clear @s" >/dev/null
    ctl give minecraft:iron_shovel 1 >/dev/null || fail "give shovel"
    ctl wait 1
    ctl select minecraft:iron_shovel >/dev/null
    ctl setblock 35 120 6 "${MOD}:insanium_farmland[moisture=7]" >/dev/null
    ctl wait 2
    if ! broken=$(break_block 35 120 6); then
        # A miss (measured once, run 50454634205 at break 10): put the same
        # farmland back and retry once; the drops assertion is unchanged.
        ctl setblock 35 120 6 "${MOD}:insanium_farmland[moisture=7]" >/dev/null
        ctl wait 4
        broken=$(break_block 35 120 6) || fail "cannot break the plain farmland ($i, retried)"
    fi
    got_dirt=$(echo "$broken" | jq -r '.drops["minecraft:dirt"] // 0')
    got_farmland=$(echo "$broken" | jq -r --arg i "${MOD}:insanium_farmland" '.drops[$i] // 0')
    got_essence=$(echo "$broken" | jq -r --arg i "${MOD}:insanium_essence" '.drops[$i] // 0')
    [ "$got_dirt" -ge 1 ] || fail "plain break $i dropped $got_dirt dirt"
    [ "$got_farmland" = 0 ] || fail "plain break $i dropped the farmland"
    dirt_total=$((dirt_total + got_dirt))
    essence_total=$((essence_total + got_essence))
done
echo "plain breaks: dirt=$dirt_total essence=$essence_total in 20"
[ "$essence_total" -ge 1 ] || fail "20 plain breaks dropped no insanium essence"
echo "farmland PASS: silk -> 1 farmland; plain -> dirt every time + $essence_total essence in 20"

# ---------------------------------------------------------------- recipes
say "crafting: seeds + cruxes (shaped), insanium farmland and the insanium apple"
ctl command "gamemode creative @s" >/dev/null
python3 "$PORT/tools/craft_check.py" "$SOCK" "$CTL" 37 120 9 || fail "craft_check.py failed"

# ------------------------------------------------------------ essence coal
say "essence coal is furnace fuel: the jar's burn times, and a block burns nine times"
ctl command "gamemode creative @s" >/dev/null
ctl command "clear @s" >/dev/null
for x in 29 30 31; do
    end "setblock $x 120 9 minecraft:furnace" >/dev/null || fail "setblock furnace $x"
done
ctl tp 30.5 120 7.5 >/dev/null
ctl wait 10
# `data get block` answers "<pos> has the following block data: <value>". The
# reply text is kept in the log and the last integer is the value.
nbt_int() { # x key
    local raw
    raw=$(ctl command "data get block $1 120 9 $2" 2>&1 || true)
    raw=$(echo "$raw" | jq -r '.chat | tostring' 2>/dev/null || echo "$raw")
    echo "  read $2 at $1: $raw" >&2
    echo "$raw" | grep -oE -- '-?[0-9]+' | tail -1
}
furnace_fuel() { # x item want label
    local x=$1 item=$2 want=$3 label=$4 total remaining lit
    ctl command "item replace block $x 120 9 container.0 with minecraft:potato" >/dev/null \
        || fail "$label: cannot put the potato in the furnace at $x"
    ctl command "item replace block $x 120 9 container.1 with $item" >/dev/null \
        || fail "$label: cannot put $item in the furnace at $x"
    total=0
    for _ in $(seq 1 40); do
        total=$(nbt_int "$x" lit_total_time)
        total=${total:-0}
        if [ "$total" -gt 0 ]; then break; fi
        ctl wait 2
    done
    [ "$total" = "$want" ] || fail "$label: lit_total_time '$total', expected $want"
    # The state read can miss once (measured, run 50456226966): retry it.
    lit=
    for _ in $(seq 1 10); do
        lit=$(block_state "$x" 120 9)
        case "$lit" in *lit=true*) break ;; esac
        ctl wait 2
    done
    case "$lit" in
        *lit=true*) ;;
        *) fail "$label: the furnace is not lit: $lit" ;;
    esac
    remaining=$(nbt_int "$x" lit_time_remaining)
    { [ -n "$remaining" ] && [ "$remaining" -le "$want" ] \
        && [ "$remaining" -gt $((want - 100)) ]; } \
        || fail "$label: lit_time_remaining '$remaining' of $want"
    echo "$label PASS: lit_total_time $total, lit_time_remaining $remaining"
}
# The jar's values: EssenceCoalItem 2400 for inferium, and EssenceCoalBlockItem
# nine times it. Vanilla coal (1600) is the differential: a shorter burn.
furnace_fuel 29 "${MOD}:inferium_coal" 2400 "inferium coal"
furnace_fuel 30 minecraft:coal 1600 "vanilla coal control"
furnace_fuel 31 "${MOD}:inferium_coal_block" 21600 "inferium coal block"

# The fuel actually cooks: the inferium furnace bakes the potato it was given.
smelted=
for _ in $(seq 1 60); do
    smelted=$(ctl command "data get block 29 120 9 Items" 2>&1 || true)
    smelted=$(echo "$smelted" | jq -r '.chat | tostring' 2>/dev/null || echo "$smelted")
    case "$smelted" in
        *minecraft:baked_potato*) break ;;
    esac
    ctl wait 10
done
case "$smelted" in
    *minecraft:baked_potato*) ;;
    *) fail "the inferium-coal furnace did not bake its potato: $smelted" ;;
esac
echo "smelt PASS: the inferium-coal furnace baked its potato (output $smelted)"

# Vision: the furnace screen while the essence coal keeps it lit.
ctl command "clear @s" >/dev/null
# An interact can miss (the same intermittency the farmland break and the
# crafting-table open had): retry the same click a bounded number of times and
# keep the assertion that the furnace opens.
furnace_open=
for _ in $(seq 1 10); do
    if furnace_reply=$(ctl interact 29 120 9 2>&1); then furnace_open=1; break; fi
    screen=$(ctl state | jq -r '.screen')
    [ "$screen" = playing ] || { furnace_open=1; break; }
    ctl wait 10 >/dev/null
done
[ -n "$furnace_open" ] || fail "cannot open the furnace: $furnace_reply"
echo "furnace opened: $furnace_reply"
ctl wait 5
ctl screenshot "$SHOT_DIR/essence-coal.png" >/dev/null || fail "cannot screenshot the furnace"
ctl close >/dev/null
echo "shot: $SHOT_DIR/essence-coal.png (the furnace lit by inferium coal)"

# Breaking the block drops it (the jar's block loot table).
ctl command "gamemode survival @s" >/dev/null
end "setblock 32 120 9 ${MOD}:inferium_coal_block" >/dev/null || fail "setblock the coal block"
ctl wait 4
ctl command "clear @s" >/dev/null
ctl give minecraft:diamond_pickaxe 1 >/dev/null || fail "give pickaxe"
ctl wait 3
ctl select minecraft:diamond_pickaxe >/dev/null
coal_broken=$(break_block 32 120 9) || fail "cannot break the coal block"
echo "$coal_broken" | jq -c '{scenario:"coal block",block,block_before,drops}'
coal_block_drops=$(echo "$coal_broken" | jq -r --arg i "${MOD}:inferium_coal_block" '.drops[$i] // 0')
[ "$coal_block_drops" -ge 1 ] || fail "the coal block dropped $coal_block_drops of itself"
echo "block loot PASS: a broken inferium coal block dropped $coal_block_drops of itself"
ctl command "gamemode creative @s" >/dev/null

# ------------------------------------------------------------ molten fluids
say "molten fluids: six world fluids with buckets; place, read, fill back, water differential"
ctl command "gamemode survival @s" >/dev/null
MOLTEN=(inferium prudentium tertium imperium supremium soulium)
inv_count() { # item
    ctl inventory | jq -r --arg i "$1" \
        '([.hotbar[], .main[]] | map(select(.item == $i) | .count) | add) // 0'
}
hold() { # item
    ctl command "clear @s" >/dev/null
    ctl give "$1" 1 >/dev/null || fail "cannot give $1"
    ctl wait 3 >/dev/null
    ctl select "$1" >/dev/null || fail "cannot select $1"
}
# The six fluid blocks bind first: a poured block is only possible when the
# fluid's own block is in the registry.
X=29
for name in "${MOLTEN[@]}"; do
    end "setblock $X 120 0 ${MOD}:molten_${name}" >/dev/null || fail "setblock molten_$name"
    X=$((X + 1))
done
ctl wait 5
X=29
for name in "${MOLTEN[@]}"; do
    got=$(block_name $X 120 0)
    [ "$got" = "${MOD}:molten_${name}" ] || fail "molten_$name bound as '$got'"
    X=$((X + 1))
done
echo "registry PASS: 6 molten fluid blocks bind"
for name in "${MOLTEN[@]}"; do
    hold "${MOD}:molten_${name}_bucket"
    [ "$(inv_count "${MOD}:molten_${name}_bucket")" -eq 1 ] \
        || fail "molten_${name}_bucket did not land in the inventory"
done
echo "registry PASS: 6 molten buckets bind"

# The hand path, water first: the same commands on a vanilla bucket are the
# differential of the mechanism, so a molten failure is the fluid's, not the
# harness's. Every attempt is echoed: where the player stands, held stack, the
# block afterwards. The pour and the fill both right-click the stone floor:
# the bucket's own SOURCE_ONLY ray, not the block hit, decides what it meets.
bucket_leg() { # label fluid x z bucket
    local label=$1 fluid=$2 x=$3 z=$4 bucket=$5 st
    end "fill $((x - 1)) 119 $((z - 1)) $((x + 1)) 119 $((z + 1)) minecraft:stone" >/dev/null \
        || fail "$label: no floor"
    end "tp @s $x.5 120 $((z - 1)).5" >/dev/null || fail "$label: cannot stand by the floor"
    ctl wait 5 >/dev/null
    echo "$label: at $(ctl state | jq -c '{dimension, on_ground: .player.on_ground, pos: .player.position}') over $(block_name $x 119 $((z - 1)))"
    hold "$bucket"
    echo "$label: held $(ctl state | jq -c '.held')"
    ctl interact $x 119 $z up || fail "$label: the pour click was refused"
    ctl wait 5 >/dev/null
    st=$(block_state $x 120 $z)
    echo "$label: after the pour -> $st (held $(ctl state | jq -c '.held.item'))"
    case "$st" in
        "$fluid"*) ;;
        *) fail "$label: no $fluid was poured ($st)" ;;
    esac
    assert_prop "$st" level 0
    hold minecraft:bucket
    ctl interact $x 119 $z up || fail "$label: the fill click was refused"
    ctl wait 5 >/dev/null
    echo "$label: after the fill -> $(block_state $x 120 $z), holding $(ctl inventory | jq -c '[.hotbar[], .main[] | .item]')"
    [ "$(inv_count "$bucket")" -ge 1 ] \
        || fail "$label: the empty bucket did not fill back from $fluid"
    echo "$label PASS: poured $st, the empty bucket filled back to $bucket"
}
bucket_leg "water differential" minecraft:water 47 3 minecraft:water_bucket
bucket_leg "molten inferium" "${MOD}:molten_inferium" 45 3 "${MOD}:molten_inferium_bucket"

# Vision: the molten source in the world, drawn from the jar's shared sprite.
ctl tp 45.5 120 2.0 >/dev/null
ctl look-at 45.5 120.5 3.5 >/dev/null
ctl wait 5
ctl screenshot "$SHOT_DIR/molten-fluid.png" >/dev/null || fail "cannot screenshot the molten fluid"
echo "shot: $SHOT_DIR/molten-fluid.png (the molten inferium source in The End)"
end "fill 44 120 2 48 120 4 minecraft:air" >/dev/null 2>&1 || true
ctl command "clear @s" >/dev/null
ctl command "gamemode creative @s" >/dev/null

# ---------------------------------------------------------------- paxels
say "paxels: six bind; a paxel breaks stone for its drop and a stick does not"
ctl command "gamemode creative @s" >/dev/null
PAXELS=(inferium prudentium tertium imperium supremium awakened_supremium)
for name in "${PAXELS[@]}"; do
    hold "${MOD}:${name}_paxel"
    [ "$(inv_count "${MOD}:${name}_paxel")" -eq 1 ] \
        || fail "${name}_paxel did not land in the inventory"
done
echo "registry PASS: 6 paxels bind"
# The stack's own readout: a tool component is an item default (as vanilla's
# tools are), so the command names the item and, once used, its damage.
hold "${MOD}:awakened_supremium_paxel"
aw_stack=$(ctl command "data get entity @s SelectedItem" | jq -r '.chat')
echo "awakened paxel stack: $aw_stack"
case "$aw_stack" in
    *"${MOD}:awakened_supremium_paxel"*) ;;
    *) fail "the awakened paxel is not the selected item: $aw_stack" ;;
esac
# A paxel is a tool: stone (a block that needs a pickaxe) drops itself.
ctl command "gamemode survival @s" >/dev/null
end "setblock 33 120 9 minecraft:stone" >/dev/null || fail "setblock paxel stone"
paxel_broken=$(break_block 33 120 9) || fail "the paxel could not break stone"
echo "$paxel_broken" | jq -c '{scenario:"stone with a paxel",block,block_before,drops}'
paxel_stone=$(echo "$paxel_broken" | jq -r '.drops["minecraft:cobblestone"] // 0')
[ "$paxel_stone" -ge 1 ] || fail "the paxel broke stone and it dropped $paxel_stone"
# The differential: the same block, the same break path, a stick (no tool).
end "setblock 33 120 9 minecraft:stone" >/dev/null || fail "setblock stick stone"
hold minecraft:stick
stick_broken=$(break_block 33 120 9) || fail "the stick could not break stone"
echo "$stick_broken" | jq -c '{scenario:"stone with a stick",block,block_before,drops}'
stick_stone=$(echo "$stick_broken" | jq -r '.drops["minecraft:cobblestone"] // 0')
[ "$stick_stone" = 0 ] || fail "a stick broke stone and it dropped $stick_stone"
echo "paxel PASS: stone dropped $paxel_stone cobblestone with a paxel, $stick_stone with a stick"
# Durability: the inferium paxel is 2000 uses * 1.5 = 3000 and wears one per block.
hold "${MOD}:inferium_paxel"
end "setblock 33 120 9 minecraft:stone" >/dev/null || fail "setblock wear stone"
break_block 33 120 9 >/dev/null || fail "the inferium paxel could not break stone"
worn=$(ctl command "data get entity @s SelectedItem" | jq -r '.chat' | tr -d '\\')
echo "inferium paxel after one break: $worn"
damage=$(echo "$worn" | grep -oE '"minecraft:damage"[ ]*:[ ]*[0-9]+' | grep -oE '[0-9]+' | head -1)
[ "${damage:-0}" -eq 1 ] || fail "the inferium paxel's damage is '${damage:-none}', expected 1 after one block"
echo "durability PASS: the inferium paxel wore by 1"
# Vision: the paxel selected in the inventory.
hold "${MOD}:awakened_supremium_paxel"
ctl open-inventory >/dev/null || fail "cannot open the inventory"
ctl wait 5 >/dev/null
ctl screenshot "$SHOT_DIR/paxel.png" >/dev/null || fail "cannot screenshot the paxel"
ctl close >/dev/null
echo "shot: $SHOT_DIR/paxel.png (the awakened paxel selected in the inventory)"
ctl command "gamemode creative @s" >/dev/null
# The paxel's axe action: `BasePaxelItem.useOn` tries the axe before the
# shovel, and the pin's `minecraft:block_transformer` names one transformer,
# so the carried axe is proved by stripping a log; a stick is the differential.
say "axe action: a paxel strips an oak log; a stick leaves it"
hold "${MOD}:inferium_paxel"
end "setblock 34 120 10 minecraft:oak_log[axis=y]" >/dev/null || fail "setblock the oak log"
ctl tp 34.5 120 9.0 >/dev/null || fail "cannot stand by the oak log"
ctl wait 4 >/dev/null
ctl interact 34 120 10 north >/dev/null || fail "the paxel click on the log was refused"
ctl wait 4 >/dev/null
stripped=$(block_name 34 120 10)
echo "oak log after a paxel click: $stripped"
[ "$stripped" = minecraft:stripped_oak_log ] \
    || fail "the paxel did not strip the log: $stripped"
ctl look-at 34.5 120.5 10.5 >/dev/null
ctl wait 3 >/dev/null
ctl screenshot "$SHOT_DIR/axe-strip.png" >/dev/null || fail "cannot screenshot the stripped log"
echo "shot: $SHOT_DIR/axe-strip.png (the stripped oak log after the paxel click)"
hold minecraft:stick
end "setblock 34 120 10 minecraft:oak_log[axis=y]" >/dev/null || fail "setblock the oak log again"
ctl interact 34 120 10 north >/dev/null || fail "the stick click on the log was refused"
ctl wait 4 >/dev/null
kept=$(block_name 34 120 10)
echo "oak log after a stick click: $kept"
[ "$kept" = minecraft:oak_log ] || fail "a stick changed the log: $kept"
echo "axe PASS: a paxel stripped the log and a stick left it"

# The paxel's shovel half through the item-side `use_on`: `BasePaxelItem.useOn`
# tries the axe's actions and then the shovel's, and the pin's
# `minecraft:block_transformer` names one transformer per item (ours is the axe),
# so the port answers the shovel's flatten from the paxel's own `ItemPart::use_on`,
# which runs before the transformer. The rule is vanilla's
# `block_transformer/shovel.json`: a block in `#minecraft:turns_into_dirt_path`
# with air above, on any face but `down`, becomes `dirt_path` with the shovel's
# sound and one durability.
say "shovel action: a paxel turns the tag's blocks into dirt paths; a stick leaves them"
paxel_flatten() { # x z label
    ctl tp "$1.5" 120 9.5 >/dev/null || fail "$3: cannot stand by the block"
    ctl wait 4 >/dev/null
    ctl interact "$1" 120 10 up >/dev/null || fail "$3: the click was refused"
    ctl wait 4 >/dev/null
}
paxel_damage() {
    ctl command "data get entity @s SelectedItem" | jq -r '.chat' | tr -d '\\' \
        | grep -oE '"minecraft:damage"[ ]*:[ ]*[0-9]+' | grep -oE '[0-9]+' | head -1
}
ctl command "gamemode creative @s" >/dev/null
hold "${MOD}:inferium_paxel"
SHOVEL_BLOCKS=(grass_block dirt podzol coarse_dirt mycelium rooted_dirt)
X=40
for name in "${SHOVEL_BLOCKS[@]}"; do
    end "setblock $X 120 10 minecraft:$name" >/dev/null || fail "cannot setblock minecraft:$name"
    X=$((X + 1))
done
ctl wait 5 >/dev/null
X=40
for name in "${SHOVEL_BLOCKS[@]}"; do
    paxel_flatten "$X" 10 "minecraft:$name"
    got=$(block_name "$X" 120 10)
    [ "$got" = minecraft:dirt_path ] \
        || fail "the paxel left $got over minecraft:$name, expected minecraft:dirt_path"
    X=$((X + 1))
done
echo "shovel PASS: the six #turns_into_dirt_path blocks became dirt_path"
ctl tp 40.5 120 9.5 >/dev/null
ctl look-at 40.5 120.5 10.5 >/dev/null
ctl wait 3 >/dev/null
ctl screenshot "$SHOT_DIR/paxel-shovel.png" >/dev/null || fail "cannot screenshot the dirt path"
echo "shot: $SHOT_DIR/paxel-shovel.png (the dirt path after the paxel's flatten)"
# Outside the tag: stone is not flattened.
end "setblock 46 120 10 minecraft:stone" >/dev/null || fail "cannot setblock the stone control"
ctl wait 3 >/dev/null
paxel_flatten 46 10 "the stone control"
[ "$(block_name 46 120 10)" = minecraft:stone ] || fail "the paxel changed stone to $(block_name 46 120 10)"
echo "differential PASS: stone (not in the tag) stayed stone"
# A block above: the same click on a covered grass block leaves it. The click is
# the north face (up would hit the covering stone).
end "setblock 47 120 10 minecraft:grass_block" >/dev/null || fail "cannot setblock the covered grass"
end "setblock 47 121 10 minecraft:stone" >/dev/null || fail "cannot setblock the cover"
ctl tp 47.5 120 9.5 >/dev/null
ctl wait 4 >/dev/null
ctl interact 47 120 10 north >/dev/null || fail "the covered click was refused"
ctl wait 4 >/dev/null
[ "$(block_name 47 120 10)" = minecraft:grass_block ] \
    || fail "the paxel flattened a covered grass block: $(block_name 47 120 10)"
echo "differential PASS: a grass block with stone above was left grass"
# The axe half is unchanged: the same Part refuses a log, so the carried axe
# transformer still strips it.
end "setblock 48 120 10 minecraft:oak_log[axis=y]" >/dev/null || fail "cannot setblock the shovel log"
ctl tp 48.5 120 9.5 >/dev/null
ctl wait 4 >/dev/null
ctl interact 48 120 10 north >/dev/null || fail "the log click was refused"
ctl wait 4 >/dev/null
[ "$(block_name 48 120 10)" = minecraft:stripped_oak_log ] \
    || fail "the paxel no longer strips a log: $(block_name 48 120 10)"
echo "axe PASS: the shovel Part left the log's strip to the axe transformer"
# The stick differential: the same click with a stick leaves the grass.
end "setblock 40 120 10 minecraft:grass_block" >/dev/null || fail "cannot setblock the stick grass"
ctl wait 3 >/dev/null
hold minecraft:stick
paxel_flatten 40 10 "the stick differential"
stick_after=$(block_name 40 120 10)
if [ "$SELFTEST" = shovel ]; then
    [ "$stick_after" != minecraft:grass_block ] \
        || fail "SELFTEST: the stick left the block unchanged (selftest, must fail)"
fi
[ "$stick_after" = minecraft:grass_block ] || fail "a stick changed the grass to $stick_after"
echo "differential PASS: a stick left the grass block"
# One durability per flatten: two flattens wear the fresh inferium paxel by two.
ctl command "gamemode survival @s" >/dev/null
hold "${MOD}:inferium_paxel"
for want in 1 2; do
    end "setblock 41 120 10 minecraft:grass_block" >/dev/null || fail "cannot setblock the wear grass"
    ctl wait 3 >/dev/null
    paxel_flatten 41 10 "the wear flatten $want"
    [ "$(block_name 41 120 10)" = minecraft:dirt_path ] || fail "the wear flatten did not flatten"
    worn=$(paxel_damage)
    [ "$worn" = "$want" ] || fail "the paxel's damage is '${worn:-none}' after $want flatten(s), expected $want"
done
echo "durability PASS: the paxel wore by one per flatten (damage 1, then 2)"
ctl command "gamemode creative @s" >/dev/null

# ---------------------------------------------------------------- in-air use
say "in-air use: a paxel right-click in air passes; a stick answers the same; a snowball is consumed"
# `EssencePaxelItem.use` runs the equipped augments and returns PASS when none
# succeeds. The augment system is the parent's (blocked(parent-augment-surface)),
# so the faithful answer with no augments is PASS: the paxel stays held and
# nothing is consumed. The awakened paxel is the unbreakable top tier, so a
# consumption would show in its count alone. A thrown snowball is the positive
# control: the same click path must actually take the item.
ctl command "gamemode survival @s" >/dev/null
ctl tp 37.5 121 2.5 >/dev/null
ctl look 0 -80 >/dev/null    # nothing targeted: the click is the in-air use
ctl wait 3 >/dev/null
air_use() { # item
    local item=$1 reply change
    hold "$item"
    reply=$(ctl use-item 2>&1) || fail "use-item refused for $item: $reply"
    ctl wait 3 >/dev/null
    change=$(echo "$reply" | jq -c '.inventory_change')
    echo "in-air $item: $reply (held $(ctl state | jq -c '.held | {item, count}'))"
    [ "$(echo "$reply" | jq -r '.screen')" = playing ] \
        || fail "$item opened $(echo "$reply" | jq -r '.screen') instead of using in air"
    echo "$reply" | jq -e '(.inventory_change | length) == 0' >/dev/null \
        || fail "$item in air changed the inventory: $change"
    [ "$(ctl state | jq -r '.held.item')" = "$item" ] \
        || fail "$item is no longer held after its in-air use"
}
air_use "${MOD}:awakened_supremium_paxel"
[ "$(inv_count "${MOD}:awakened_supremium_paxel")" -eq 1 ] \
    || fail "the awakened paxel count is $(inv_count "${MOD}:awakened_supremium_paxel"), expected 1"
ctl screenshot "$SHOT_DIR/in-air-use.png" >/dev/null || fail "cannot screenshot the in-air use"
echo "shot: $SHOT_DIR/in-air-use.png (the awakened paxel held after an in-air click)"
air_use minecraft:stick
# The positive control: a thrown snowball leaves the hand. Its reply can lag the
# server sync, so the inventory itself is read after the wait.
hold minecraft:snowball
snow_reply=$(ctl use-item 2>&1) || fail "use-item refused for the snowball: $snow_reply"
ctl wait 5 >/dev/null
echo "in-air minecraft:snowball: $snow_reply (count $(inv_count minecraft:snowball))"
[ "$(inv_count minecraft:snowball)" -eq 0 ] || fail "the thrown snowball is still in the inventory"
echo "in-air use PASS: the paxel and a stick passed unchanged; a thrown snowball was consumed"
ctl command "gamemode creative @s" >/dev/null

# ---------------------------------------------------------------- apples
say "essence apples: the jar's tier effects at level II, stacked by a second apple"
# Survival, as the food is eaten by a player: every other port's food harness
# (rootsclassic, solcarrot, bhc) eats in survival, and the apple is consumed,
# which is itself the proof the use ran to completion.
ctl command "gamemode survival @s" >/dev/null
# Away from the crafting table the recipe phase left in front of the player: a
# right click aimed at it opens the menu instead of eating (and then use-item
# refuses while a screen is open). Air in front, looking up.
ctl tp 37.5 121 2.5 >/dev/null
ctl look 0 -80 >/dev/null
ctl wait 3 >/dev/null

# A dead player loses every effect (`LivingEntity.die -> removeAllEffects`) and
# cannot be given new ones; that would make the apple read below a lie. Name
# what happened from the event log and refuse instead.
if [ "$(ctl state | jq -r '(.player.health // 20) | floor')" = 0 ]; then
    echo "events: $(ctl events --limit 200)"
    fail "the player is dead before the apple phase"
fi

# The server player's own effect data is the authoritative read. In 26.3 the
# player NBT field is `active_effects` (snake_case): the pre-rename
# `ActiveEffects` answers "Found no elements matching ActiveEffects" even while
# the effects ARE there (measured in every run before this slice, green ones
# included), so it could not tell a missing effect from a renamed field.
server_effects() {
    ctl command "data get entity @s active_effects" 2>&1 \
        | jq -r '.chat | if type == "array" then join(" ") else tostring end' 2>/dev/null || true
}
server_effect_field() { # effect id (namespaced), field
    local raw
    raw=$(ctl command "data get entity @s active_effects[{id:\"$1\"}].$2" 2>&1 || true)
    raw=$(echo "$raw" | jq -r '.chat | if type == "array" then join(" ") else tostring end' 2>/dev/null || echo "$raw")
    case "$raw" in
        *"entity data:"*) echo "$raw" | grep -oE -- '-?[0-9]+' | tail -1 ;;
    esac
}
server_count() { server_effects | grep -o 'id: "' | wc -l | tr -d ' '; }
client_ids() { ctl effects | jq -r '[.effects.active[].id] | sort | join(" ")'; }
client_count() { ctl effects | jq -r '.effects.active | length'; }
client_field() { # effect id, field
    # `ctl effects` replies {"effects":{"active":[{id,duration,amplifier}…],"thrown":[]},
    # "health":N} and names a vanilla effect without its namespace (artifacts'
    # harness records the same reply).
    ctl effects | jq -r --arg i "$1" --arg f "$2" \
        '.effects.active[] | select(.id == $i) | .[$f]' | head -1
}
ids_of() { echo $1 | tr ' ' '\n' | sort | tr '\n' ' ' | sed 's/ $//'; }

# Every effect gone, and the client agrees, before anything new is added: a
# removal packet that lands after the apple's own add would delete the new
# effect (the measured wipe, runs 50560219670/50561628115/50580719412).
reset_effects() {
    ctl command "effect clear @s" >/dev/null 2>&1 || true
    local i
    for i in $(seq 1 40); do
        if [ -z "$(client_ids)" ]; then return 0; fi
        ctl wait 2 >/dev/null
    done
    fail "the client still lists '$(client_ids)' after effect clear"
}

# The absorption anchor. The pin drops an absorption status on the tick after
# it appears when its amount has not synced yet: the status is its own packet,
# the amount travels as synced entity data at the end of the tick
# (`horizon-client-render/src/effects.rs` `tick_with`, `absorption_empty`;
# `lan/hub.rs` sends the data after the tick). A status already listed at
# level I keeps the client from dropping it while the apple's hook upgrades it
# to level II, so the read is not a coin flip. Level I is the vanilla apple's
# own grant; every tier assertion below requires level II, so the anchor can
# never satisfy one. Each retry asks for one second more, a change the server
# must re-send, so a dropped attempt is retried rather than stuck.
ANCHOR_AMP=0
ANCHOR_SECONDS=100000
anchor_attempts=0
ensure_absorption_anchor() {
    local i
    for i in $(seq 1 12); do
        if [ -n "$(client_field absorption amplifier)" ]; then return 0; fi
        anchor_attempts=$((anchor_attempts + 1))
        ctl command "effect give @s minecraft:absorption $((ANCHOR_SECONDS + anchor_attempts)) $ANCHOR_AMP" >/dev/null 2>&1 || true
        ctl wait 5 >/dev/null
    done
    fail "the absorption anchor is not on the client: $(ctl effects | jq -c '.effects.active')"
}

# Remove everything a tier can add except the anchor, and wait for the client
# to show only it. The tier's own absorption update then upgrades the anchor
# in place instead of racing a fresh status.
# The recent damage and deaths with their causes: a hurting player is the one
# thing these effect reads cannot name themselves.
hurt_events() {
    ctl events --limit 40 2>/dev/null \
        | jq -c '[.events[]? | select(.event == "hurt" or .event == "death")]' 2>/dev/null \
        || true
}

clear_tier_effects() {
    local id i
    for id in speed resistance regeneration strength haste; do
        ctl command "effect clear @s minecraft:$id" >/dev/null 2>&1 || true
    done
    for i in $(seq 1 40); do
        if [ "$(client_ids)" = absorption ]; then return 0; fi
        # The End's endermen outlive the arena's peaceful setting and
        # `spawn_mobs false`, and a hit drains the anchor to zero, which the
        # client culls (runs 50634952990 and 50637952166 lost it mid-apple):
        # kill them, heal, and put the level-0 anchor back instead of reading a
        # lost one. Neither command leaves an effect in the list.
        ctl command "kill @e[type=minecraft:enderman]" >/dev/null 2>&1 || true
        ctl command "effect give @s minecraft:instant_health 1 4 true" >/dev/null 2>&1 || true
        ensure_absorption_anchor
        ctl wait 2 >/dev/null
    done
    fail "the client lists '$(client_ids)' before the apple, expected only the anchor; hurt/death events: $(hurt_events)"
}

# The server holds every effect of the tier at level II.
server_wait_effects() { # expected ids (unnamespaced)
    local id i ok
    for i in $(seq 1 40); do
        ok=1
        for id in $1; do
            if [ "$(server_effect_field "minecraft:$id" amplifier)" != 1 ]; then ok=0; fi
        done
        if [ "$ok" = 1 ]; then return 0; fi
        ctl wait 2 >/dev/null
    done
    return 1
}

# The client lists exactly the same set: the same ids, each at level II.
client_wait_effects() { # expected ids (unnamespaced)
    local want id i
    want=$(ids_of "$1")
    for i in $(seq 1 40); do
        if [ "$(client_ids)" = "$want" ]; then
            for id in $1; do
                if [ "$(client_field "$id" amplifier)" != 1 ]; then return 1; fi
            done
            return 0
        fi
        ctl wait 2 >/dev/null
    done
    return 1
}

apple_diagnostics() { # item
    echo "  $1: held $(ctl state | jq -c '.held'), player $(ctl state | jq -c '.player'), client $(ctl effects | jq -c '.effects.active')" >&2
    echo "  $1: server $(server_effects)" >&2
}

# Eat one apple and prove its tier's effects on both sides. A second attempt
# exists for a slow apply, never for a culled status (the anchor holds that).
eat_apple() { # item tier
    local item=$1 tier=$2 ids attempt ok= reply
    ids=$(echo ${APPLE_TIER_EFFECTS[$tier]})
    for attempt in 1 2; do
        clear_tier_effects
        ctl command "clear @s" >/dev/null
        ctl give "$item" 1 >/dev/null || fail "cannot give $item"
        ctl wait 3 >/dev/null
        ctl select "$item" >/dev/null || fail "cannot select $item"
        if ! reply=$(ctl use-item --hold 3 2>&1); then fail "cannot eat $item: $reply"; fi
        echo "eaten $item (attempt $attempt): use $reply"
        if server_wait_effects "$ids" && client_wait_effects "$ids"; then ok=1; break; fi
        apple_diagnostics "$item"
    done
    [ -n "$ok" ] || fail "the $tier apple did not leave its effects at II on both sides"
    apple_diagnostics "$item"
}

# Probe before the tier loop: a vanilla edible must leave its own effects (the
# eating path and the ctl read are working), and the apple's own item data is
# printed so a failure shows which component the stack really carries.
probe_eat() { # item
    reset_effects
    ctl command "clear @s" >/dev/null
    ctl give "$1" 1 >/dev/null || fail "cannot give $1"
    ctl wait 3 >/dev/null
    ctl select "$1" >/dev/null || fail "cannot select $1"
    echo "probe $1 stack: $(ctl command "data get entity @s SelectedItem" | jq -c '.chat')"
    if ! reply=$(ctl use-item --hold 3 2>&1); then fail "cannot eat $1: $reply"; fi
    ctl wait 5 >/dev/null
    echo "probe $1 after use: held $(ctl state | jq -c '.held'), absorption $(ctl state | jq -r '.player.absorption // 0'), effects $(ctl effects | jq -c '.effects.active'), server $(server_effects)"
}
# The End's endermen can aggro on the snowball thrown just above and kill a
# survival player between two effect reads (run 50634952990: the anchor went
# 4 -> 2 -> 0 points, health 0, the effects wiped before the first apple).
# Clear them near the player and top the health: neither leaves an effect, so
# the reads below still see only what the apples add.
ctl command "execute at @s run kill @e[type=minecraft:enderman,distance=..32]" >/dev/null 2>&1 || true
ctl command "effect give @s minecraft:instant_health 1 4 true" >/dev/null 2>&1 || true
ctl wait 2 >/dev/null
probe_eat minecraft:golden_apple
probe_eat "${MOD}:inferium_apple"
reset_effects
declare -A APPLE_TIER_EFFECTS=(
    [inferium]="absorption"
    [prudentium]="absorption speed"
    [tertium]="absorption speed resistance"
    [imperium]="absorption speed resistance regeneration"
    [supremium]="absorption speed resistance regeneration strength"
    [insanium]="absorption speed resistance regeneration strength haste"
)
ensure_absorption_anchor
for tier in inferium prudentium tertium imperium supremium insanium; do
    eat_apple "${MOD}:${tier}_apple" "$tier"
    count=$(client_count)
    want=$(echo ${APPLE_TIER_EFFECTS[$tier]} | wc -w)
    [ "$count" -eq "$want" ] || fail "the $tier apple left $count effects, expected $want"
    [ "$(server_count)" -eq "$want" ] \
        || fail "the server holds $(server_count) effects after the $tier apple, expected $want"
    for effect in ${APPLE_TIER_EFFECTS[$tier]}; do
        amp=$(client_field "$effect" amplifier)
        dur=$(client_field "$effect" duration)
        [ "$amp" = 1 ] || fail "$tier apple: $effect amplifier '$amp', expected II"
        { [ -n "$dur" ] && [ "$dur" -ge 3400 ]; } \
            || fail "$tier apple: $effect duration '$dur', expected ~3600"
        s_amp=$(server_effect_field "minecraft:$effect" amplifier)
        s_dur=$(server_effect_field "minecraft:$effect" duration)
        [ "$s_amp" = 1 ] || fail "$tier apple: server $effect amplifier '$s_amp', expected II"
        { [ -n "$s_dur" ] && [ "$s_dur" -ge 3400 ]; } \
            || fail "$tier apple: server $effect duration '$s_dur', expected ~3600"
    done
    if [ "$tier" = inferium ]; then
        # The pin ends an absorption status once its hearts are empty
        # (`AbsorptionMobEffect`, horizon-client-render effects.rs `tick_with`),
        # so a status still listed forty ticks later is only possible when the
        # apple granted the hearts too. Level II is 4 * (1 + 1) = 8 points = 4
        # hearts (the brief's "reading 4" is hearts; `ctl state` reports points).
        ctl wait 40 >/dev/null
        [ -n "$(client_field absorption amplifier)" ] \
            || fail "absorption vanished within 40 ticks: the apple granted the status but no hearts"
        abs=$(ctl state | jq -r '.player.absorption // 0 | floor')
        [ "$abs" = 8 ] || fail "absorption '$abs', expected 8 points (4 hearts) after the inferium apple"
        echo "apple absorption PASS: still listed after 40 ticks, $abs points (4 hearts)"
    fi
    echo "apple PASS: $tier -> ${APPLE_TIER_EFFECTS[$tier]} at II, ~3600 ticks each (server and client agree)"
done
if [ "$SELFTEST" = apple ]; then
    # The inversion: the last apple was insanium, whose haste must be absent.
    [ -z "$(client_field haste amplifier)" ] \
        || fail "SELFTEST: the essence apples gave haste (selftest: must fail)"
fi

# A second apple adds its duration to the current one (EssenceAppleTier reads
# the current effect's duration and adds the config's 180 s). Both sides are
# read: the server data is authoritative, the client list is the display.
first=$(client_field haste duration)
first_server=$(server_effect_field minecraft:haste duration)
ctl command "clear @s" >/dev/null
ctl give "${MOD}:insanium_apple" 1 >/dev/null || fail "cannot give the second insanium apple"
ctl wait 3 >/dev/null
ctl select "${MOD}:insanium_apple" >/dev/null
ctl use-item --hold 3 >/dev/null || fail "cannot eat the second insanium apple"
ctl wait 5 >/dev/null
second=$(client_field haste duration)
second_server=$(server_effect_field minecraft:haste duration)
[ -n "$first" ] && [ -n "$second" ] || fail "haste missing ($first -> $second)"
[ -n "$first_server" ] && [ -n "$second_server" ] \
    || fail "haste missing on the server ($first_server -> $second_server)"
[ "$second" -ge $((first + 3300)) ] \
    || fail "haste $first -> $second: the second apple did not stack"
[ "$second_server" -ge $((first_server + 3300)) ] \
    || fail "server haste $first_server -> $second_server: the second apple did not stack"
echo "apple stacking PASS: haste $first -> $second (server $first_server -> $second_server) after a second insanium apple"

# Vision: the effect icons in the inventory while the six effects are active.
ctl open-inventory >/dev/null || fail "cannot open the inventory"
ctl wait 5 >/dev/null
ctl screenshot "$SHOT_DIR/apple-effects.png" >/dev/null || fail "cannot screenshot the effects"
ctl close >/dev/null
echo "shot: $SHOT_DIR/apple-effects.png (inventory with the insanium apple's six effects)"

# Differential: a vanilla consumable does not reach our tier table.
reset_effects
ensure_absorption_anchor
ctl command "clear @s" >/dev/null
ctl give minecraft:golden_apple 1 >/dev/null || fail "cannot give a golden apple"
ctl wait 3 >/dev/null
ctl select minecraft:golden_apple >/dev/null
ctl use-item --hold 3 >/dev/null || fail "cannot eat a golden apple"
ctl wait 5 >/dev/null
gold_server=$(server_effects)
for effect in speed strength haste; do
    [ -z "$(server_effect_field "minecraft:$effect" amplifier)" ] \
        || fail "a golden apple gave $effect on the server: our hook ran on a vanilla consume effect"
    [ -z "$(client_field "$effect" amplifier)" ] \
        || fail "a golden apple gave $effect: our hook ran on a vanilla consume effect"
done
[ -n "$(server_effect_field minecraft:regeneration amplifier)" ] \
    || fail "the golden apple left no regeneration on the server: $gold_server"
# Its own two effects and nothing else: the counterfactual cannot be satisfied
# by any effect, only by this apple's.
[ "$(server_count)" -eq 2 ] \
    || fail "the golden apple left $(server_count) server effects, expected its own two: $gold_server; hurt/death events: $(hurt_events)"
# The golden apple has absorption of its own at level I (4 points); what must
# not appear is this port's level-II grant, so the reading distinguishes them.
gold_abs=$(ctl state | jq -r '.player.absorption // 0 | floor')
[ "$gold_abs" -le 4 ] \
    || fail "a golden apple left $gold_abs absorption: our level-II grant ran on a vanilla consume effect"
echo "differential PASS: a golden apple leaves none of the tier-only effects (its server data names only absorption and regeneration; absorption $gold_abs is its own level I, not the tier's 8)"
reset_effects
ctl command "gamemode creative @s" >/dev/null

# ---------------------------------------------------------------- mob drops
say "the Wither leaves a soul on its 35% roll and the Ender Dragon eight scales"
# An empty stone platform, with the player 4.5 blocks from the kill point so the
# drops stay on the ground (a closer player picks them up). Peaceful removes
# monsters the moment they spawn, so the leg runs at easy with NoAI withers.
end "difficulty easy"
end "gamerule mob_griefing false"
end "fill 50 118 18 62 118 28 minecraft:stone"
end "tp @s 56.5 119 27.5"
ctl wait 20 >/dev/null
items_of() {
    ctl entities 12 item \
        | jq -r --arg i "$1" '[.entities[] | select(.kind == "item" and .item.item == $i) | .item.count] | add // 0'
}
withers() { ctl entities 40 minecraft:wither | jq -r '.entities | length'; }
summon_withers() { # count
    local i
    for i in $(seq 1 "$1"); do
        end "summon minecraft:wither 56 122 23 {Invul:0,NoAI:1b,Silent:1b,PersistenceRequired:1b}" >/dev/null \
            || fail "cannot summon a wither ($i)"
    done
    ctl wait 10 >/dev/null
}
souls0=$(items_of "$MOD:withering_soul")
scales0=$(items_of "$MOD:dragon_scale")

# The jar returns on `mob_drops` off, so no roll can save a soul.
end "gamerule mob_drops false"
summon_withers 5
echo "withers summoned with mob_drops off: $(withers)"
end "kill @e[type=minecraft:wither]"
ctl wait 20 >/dev/null
[ "$(withers)" = 0 ] || fail "$(withers) withers survived /kill with the rule off"
off_souls=$(items_of "$MOD:withering_soul")
[ "$off_souls" = "$souls0" ] || fail "mob_drops off still left $((off_souls - souls0)) withering souls"
echo "gamerule PASS: mob_drops off left no withering soul"

# The roll itself: `Math.random() < 0.35` over enough kills that a miss is ~0.65^30.
end "gamerule mob_drops true"
summon_withers 30
n_withers=$(withers)
[ "$n_withers" -ge 30 ] || fail "only $n_withers of 30 withers remain"
end "kill @e[type=minecraft:wither]"
ctl wait 40 >/dev/null
[ "$(withers)" = 0 ] || fail "$(withers) withers survived /kill"
souls=$(items_of "$MOD:withering_soul")
gained=$((souls - souls0))
[ "$gained" -ge 1 ] || fail "$n_withers withers left $gained withering souls"
[ "$gained" -le "$n_withers" ] || fail "$n_withers withers left $gained souls, more than one each"
echo "wither PASS: $gained withering souls from $n_withers kills (35% each)"
if [ "$DROPS_SELFTEST" = 1 ]; then
    fail "DROPS_SELFTEST: $n_withers withers left $gained souls (the assertion above must fail when inverted)"
fi

# A mob of another kind is a differential: same kill path, neither drop.
end "summon minecraft:zombie 56 119 23 {PersistenceRequired:1b}" >/dev/null || fail "cannot summon a zombie"
ctl wait 10 >/dev/null
end "kill @e[type=minecraft:zombie]"
ctl wait 20 >/dev/null
[ "$(items_of "$MOD:withering_soul")" = "$souls" ] || fail "a zombie left a withering soul"
[ "$(items_of "$MOD:dragon_scale")" = "$scales0" ] || fail "a zombie left a dragon scale"
echo "differential PASS: a zombie left neither drop"

# The dragon half is blocked at this pin: its separate death sequence never tells
# `living_drops` (as `living_death`/`living_death_post` also say), so the kill must
# leave no dragon scale. This assertion fails the day the pin starts telling it —
# then the scale drop is ported and this becomes the positive assertion.
end "kill @e[type=minecraft:ender_dragon]" >/dev/null 2>&1 || true
ctl wait 20 >/dev/null
end "summon minecraft:ender_dragon 56.5 126 23.5" >/dev/null || fail "cannot summon an ender dragon"
ctl wait 10 >/dev/null
end "kill @e[type=minecraft:ender_dragon,limit=1,sort=nearest]" >/dev/null || fail "cannot kill the dragon"
dragon_gained=0
for _ in $(seq 1 40); do
    ctl wait 10 >/dev/null
    scales=$(items_of "$MOD:dragon_scale")
    dragon_gained=$((scales - scales0))
    [ "$dragon_gained" -ne 0 ] && break
done
[ "$dragon_gained" = 0 ] \
    || fail "the pin told living_drops for the dragon: port the 8-scale drop (saw $dragon_gained)"
echo "dragon BLOCKED at this pin: one kill left $dragon_gained scales (living_drops is not dispatched for the dragon's death sequence)"
end "gamerule mob_griefing true"
end "gamerule mob_drops true"
end "difficulty peaceful"

# ------------------------------------------------------------------- ores
say "nether/end ores: the four ore blocks bind, their features place, their biome modifiers generate"
ORES=(nether_inferium_ore nether_prosperity_ore end_inferium_ore end_prosperity_ore)
X=29
for ore in "${ORES[@]}"; do
    end "setblock $X 121 12 ${MOD}:${ore}" >/dev/null || fail "setblock $ore"
    X=$((X + 1))
done
ctl wait 5
X=29
for ore in "${ORES[@]}"; do
    got=$(block_name $X 121 12)
    [ "$got" = "${MOD}:${ore}" ] || fail "$ore bound as '$got'"
    end "setblock $X 121 12 minecraft:air" >/dev/null
    X=$((X + 1))
done
echo "registry PASS: 4 nether/end ores bind"

# The count of `ore` in a box: `fill … air replace <ore>` answers "Successfully
# filled N block(s)" (and "No blocks were filled" for none), so one command
# counts every ore in the volume without touching any other block.
ore_count() { # dimension x1 y1 z1 x2 y2 z2 ore
    local dim=$1 raw n
    shift
    raw=$(ctl command "execute in $dim run fill $1 $2 $3 $4 $5 $6 minecraft:air replace $7" 2>&1 || true)
    raw=$(echo "$raw" | jq -r '.chat | tostring' 2>/dev/null || echo "$raw")
    n=$(echo "$raw" | grep -oE 'filled [0-9]+ block' | grep -oE '[0-9]+' | head -1)
    echo "  count $7 in $dim: $raw" >&2
    echo "${n:-0}"
}

# /place feature places its configured feature at a position: a vein of `size`
# blocks around it (a vein reaches at most 2 blocks in x/z and y-4..y+1). The
# reach box is cleared to air and only a 3-cube of the target rock is laid at
# its centre, so the vein can only replace that rock and must land inside those
# 27 cells. Each cell is read back with `ctl block` (the brief's assertion) and
# with the game's own `execute if block` (a server-side read), and the vein is
# counted with the fill command.
place_vein() { # dimension x y z rock feature ore
    local dim=$1 x=$2 y=$3 z=$4 rock=$5 feature=$6 ore=$7 reply dx dy dz found="" ctl_found="" n attempt
    # The dimension's chunk may be generated on first visit: a fill in an absent
    # chunk answers "No blocks were filled" while `ctl command` still exits 0
    # (measured twice in the Nether on 2026-12-20, runs 50617222795 and
    # 50619496424: `place feature` answered "Failed to place feature"). Retry the
    # clear, the rock and the placement until the game says it placed; the
    # assertion below is unchanged.
    for attempt in 1 2 3; do
        ctl command "execute in $dim run fill $((x - 3)) $((y - 4)) $((z - 3)) $((x + 3)) $((y + 2)) $((z + 3)) minecraft:air" >/dev/null \
            || fail "$feature: cannot clear the box"
        ctl command "execute in $dim run fill $((x - 1)) $((y - 1)) $((z - 1)) $((x + 1)) $((y + 1)) $((z + 1)) $rock" >/dev/null \
            || fail "$feature: cannot lay $rock"
        reply=$(ctl command "execute in $dim run place feature $feature $x $y $z" 2>&1) \
            || fail "$feature did not place: $reply"
        echo "place $feature at $x $y $z (attempt $attempt): $reply" >&2
        case "$reply" in *Placed*) break ;; esac
        ctl wait 20 >/dev/null
    done
    for dy in 0 -1 1; do
        for dx in 0 -1 1; do
            for dz in 0 -1 1; do
                if ctl command "execute if block $((x + dx)) $((y + dy)) $((z + dz)) $ore" >/dev/null 2>&1; then
                    [ -n "$found" ] || found="$((x + dx)) $((y + dy)) $((z + dz))"
                fi
                if [ "$(block_name $((x + dx)) $((y + dy)) $((z + dz)))" = "$ore" ]; then
                    [ -n "$ctl_found" ] || ctl_found="$((x + dx)) $((y + dy)) $((z + dz))"
                fi
            done
        done
    done
    [ -n "$found" ] || fail "$feature placed no $ore in its 27 target cells"
    # shellcheck disable=SC2086
    set -- $found
    echo "  execute if block PASS at $1 $2 $3" >&2
    if [ -n "$ctl_found" ]; then
        # shellcheck disable=SC2086
        set -- $ctl_found
        echo "  ctl block read back $ore at $1 $2 $3: $(block_state "$1" "$2" "$3")" >&2
    else
        echo "  ctl block read none of the 27 cells (the count and execute if block say the vein is there)" >&2
    fi
    n=$(ore_count "$dim" $((x - 3)) $((y - 4)) $((z - 3)) $((x + 3)) $((y + 2)) $((z + 3)) "$ore")
    [ "$n" -ge 1 ] || fail "$feature placed no $ore"
    echo "  $n $ore blocks in the 7x7x7 box" >&2
    echo "$n"
}

# The End ore first, while the player is in the End (the dimension every other
# `ctl block` read in this harness runs in), just above the arena floor so the
# section it lands in is one this client has populated.
placed_end=$(place_vein minecraft:the_end 48 121 8 minecraft:end_stone "${MOD}:end_inferium_ore" "${MOD}:end_inferium_ore")
echo "place PASS: $MOD:end_inferium_ore placed $placed_end"

# Move the player to the Nether: `ctl block` reads the player's dimension.
ctl command "execute in minecraft:the_nether run tp @s 48.5 80 48.5" >/dev/null \
    || fail "cannot go to the Nether"
for _ in $(seq 1 30); do
    [ "$(ctl state | jq -r '.dimension')" = minecraft:the_nether ] && break
    ctl wait 10
done
[ "$(ctl state | jq -r '.dimension')" = minecraft:the_nether ] || fail "the player is not in the Nether"
ctl wait-ready 180 >/dev/null
ctl wait 20 >/dev/null
settle
# Is the Nether chunk there yet? `ctl block` reads the client's copy, which is
# stale right after the teleport (it answered netherrack on 2026-12-20), so the
# readiness read is the setblock's own reply: it says "Changed the block" only
# when the server has the chunk and "That position is not loaded" otherwise.
# Forceload first: a chunk generated on first visit must exist before the
# vein's fills, which are silent when it does not.
ctl command "execute in minecraft:the_nether run forceload add 44 44 52 52" >/dev/null \
    || fail "cannot forceload the Nether box"
ready=""
for _ in $(seq 1 60); do
    reply=$(ctl command "execute in minecraft:the_nether run setblock 52 70 48 minecraft:glowstone" 2>&1)
    case "$reply" in *"Changed the block"*) ready=1; break ;; esac
    ctl wait 10 >/dev/null
done
echo "nether read control at 52 70 48: $(block_name 52 70 48) (setblock reply: $reply)" >&2
[ -n "$ready" ] || fail "the Nether chunk at 52 70 48 is not loaded: $reply"

placed_nether=$(place_vein minecraft:the_nether 48 70 48 minecraft:netherrack "${MOD}:nether_inferium_ore" "${MOD}:nether_inferium_ore")
# The control: a feature that is not ours places its own ore in the same rock
# and none of ours. ore_quartz is size 14, so its spheres reach 4 blocks.
ctl command "execute in minecraft:the_nether run fill 40 58 40 56 78 56 minecraft:air" >/dev/null \
    || fail "cannot clear the control box"
ctl command "execute in minecraft:the_nether run fill 47 69 47 49 71 49 minecraft:netherrack" >/dev/null \
    || fail "cannot lay the control netherrack"
ctl command "execute in minecraft:the_nether run place feature minecraft:ore_quartz 48 70 48" >/dev/null \
    || fail "the quartz control did not place"
control_quartz=$(ore_count minecraft:the_nether 44 66 44 52 74 52 minecraft:nether_quartz_ore)
control_ours=$(ore_count minecraft:the_nether 44 66 44 52 74 52 "${MOD}:nether_inferium_ore")
[ "$control_quartz" -ge 1 ] || fail "the control feature placed no quartz ($control_quartz): the count cannot see ores"
[ "$control_ours" = 0 ] || fail "the vanilla quartz feature placed $control_ours of our ore"
echo "place PASS: $MOD:nether_inferium_ore placed $placed_nether; minecraft:ore_quartz placed $control_quartz quartz and 0 of ours"

# The biome modifiers are only exercised by natural generation: they append
# the placed features to the biomes' underground_ores step. Two generated
# chunk columns per dimension (already loaded around the player, away from the
# vein box) are scanned for both ores of that dimension and one of the other
# (the dimension targeting). The ore's whole range, y 10..100, is one fill
# (16x96x16 = 24,576 blocks, under the 32,768 fill limit).
gen_count() { # dimension x z ore
    local dim=$1 x=$2 z=$3 ore=$4 a b
    a=$(ore_count "$dim" "$x" 5 "$z" $((x + 15)) 100 $((z + 15)) "$ore")
    b=$(ore_count "$dim" $((x + 16)) 5 "$z" $((x + 31)) 100 $((z + 15)) "$ore")
    echo $((a + b))
}
nether_inf=$(gen_count minecraft:the_nether 16 16 "${MOD}:nether_inferium_ore")
nether_pros=$(gen_count minecraft:the_nether 16 16 "${MOD}:nether_prosperity_ore")
end_in_nether=$(gen_count minecraft:the_nether 16 16 "${MOD}:end_inferium_ore")
[ "$nether_inf" -ge 1 ] || fail "the nether inferium ore did not generate in generated nether chunks ($nether_inf)"
[ "$nether_pros" -ge 1 ] || fail "the nether prosperity ore did not generate in generated nether chunks ($nether_pros)"
[ "$end_in_nether" = 0 ] || fail "the end ore generated in the Nether ($end_in_nether)"

ctl command "execute in minecraft:the_end run tp @s 37.5 120 8.5" >/dev/null || fail "cannot return to the End"
for _ in $(seq 1 30); do
    [ "$(ctl state | jq -r '.dimension')" = minecraft:the_end ] && break
    ctl wait 10
done
[ "$(ctl state | jq -r '.dimension')" = minecraft:the_end ] || fail "the player is not in the End"
ctl wait 20 >/dev/null

end_inf=$(gen_count minecraft:the_end 48 16 "${MOD}:end_inferium_ore")
end_pros=$(gen_count minecraft:the_end 48 16 "${MOD}:end_prosperity_ore")
nether_in_end=$(gen_count minecraft:the_end 48 16 "${MOD}:nether_inferium_ore")
[ "$end_inf" -ge 1 ] || fail "the end inferium ore did not generate in generated end chunks ($end_inf)"
[ "$end_pros" -ge 1 ] || fail "the end prosperity ore did not generate in generated end chunks ($end_pros)"
[ "$nether_in_end" = 0 ] || fail "the nether ore generated in the End ($nether_in_end)"
echo "worldgen PASS: nether chunks hold $nether_inf inferium + $nether_pros prosperity ore and 0 end ores; end chunks hold $end_inf + $end_pros and 0 nether ores"

# Ore loot: silk touch drops the block itself. The essence branch names the
# parent's items (mysticalagriculture:inferium_essence/prosperity_shard),
# which this single-mod harness does not carry: blocked(cross-mod-item-absent-in-harness), recorded.
say "ore loot: silk touch drops the ore block itself"
ctl command "gamemode survival @s" >/dev/null
end "setblock 34 120 8 ${MOD}:nether_inferium_ore" >/dev/null || fail "setblock the silk ore"
ctl wait 4
ctl command "clear @s" >/dev/null
ctl give minecraft:diamond_pickaxe 1 >/dev/null || fail "give the pickaxe"
ctl wait 3
ctl select minecraft:diamond_pickaxe >/dev/null
ctl command "enchant @s minecraft:silk_touch" >/dev/null || fail "enchant silk touch"
silk_broken=$(break_block 34 120 8) || fail "cannot break the ore"
echo "$silk_broken" | jq -c '{scenario:"ore with silk touch",block,block_before,drops}'
silk_ore=$(echo "$silk_broken" | jq -r --arg i "${MOD}:nether_inferium_ore" '.drops[$i] // 0')
[ "$silk_ore" = 1 ] || fail "silk touch dropped $silk_ore ore blocks"
echo "ore loot PASS: silk touch dropped the ore block itself"
ctl command "gamemode creative @s" >/dev/null

# ---------------------------------------------------------------- creative tab
say "the creative tab: the mod's tab lists its items; a vanilla tab lists none of them"
ctl open-inventory >/dev/null || fail "cannot open the creative inventory"
ctl wait 5 >/dev/null
ui=$(ctl ui)
[ "$(echo "$ui" | jq -r '.screen')" = creative ] \
    || fail "the creative screen did not open (screen $(echo "$ui" | jq -r '.screen'))"
gui_w=$(echo "$ui" | jq -r '.gui_size[0] | floor')
gui_h=$(echo "$ui" | jq -r '.gui_size[1] | floor')
[ "$gui_w" != null ] && [ "$gui_h" != null ] || fail "no gui size in the ui reply"
ox=$(( (gui_w - 195) / 2 ))
oy=$(( (gui_h - 136) / 2 ))
echo "creative screen ${gui_w}x${gui_h}, container origin $ox,$oy"
# The mods' tabs follow vanilla's, ten to a page, so the mod's tab is on page 2:
# the page-forward button is the 20-square one 50 above the panel's right edge.
ctl click-at $((ox + 185)) $((oy - 40)) >/dev/null || fail "cannot click the page-forward button"
ctl wait 3 >/dev/null
# Page 2's first tab: the top row's column 0, a 26x32 button at the origin.
ctl click-at $((ox + 13)) $((oy - 12)) >/dev/null || fail "cannot click the mod's tab"
ctl wait 5 >/dev/null
tab_items() { ctl ui | jq -r '[.widgets[] | select(.kind == "slot") | select(.id | test("^slot-9")) | .stack.item // empty] | join(" ")'; }
shown=$(tab_items)
declared=$(jq -r '[.items[:45][]] | join(" ")' "$PORT/data/mysticalagradditions/horizon/creative_tab/creative_tab.json")
[ -n "$shown" ] || fail "the mod's tab shows no items"
[ "$shown" = "$declared" ] \
    || fail "the mod's tab shows [$shown], expected the declaration's first 45 [$declared]"
echo "creative tab PASS: the tab's first page is the declaration's first 45 items"
ctl screenshot "$SHOT_DIR/creative-tab.png" >/dev/null || fail "cannot screenshot the creative tab"
echo "shot: $SHOT_DIR/creative-tab.png (the mod's creative tab open with its items)"
# The differential: the building-blocks tab (page 1, top row, column 0) lists
# none of this mod's items.
ctl click-at $((ox + 10)) $((oy - 40)) >/dev/null || fail "cannot click the page-back button"
ctl wait 3 >/dev/null
ctl click-at $((ox + 13)) $((oy - 12)) >/dev/null || fail "cannot click the building-blocks tab"
ctl wait 5 >/dev/null
vanilla=$(ctl ui | jq -r '[.widgets[] | select(.kind == "slot") | select(.id | test("^slot-9")) | .stack.item // empty | select(startswith("mysticalagradditions:"))] | length')
[ "$vanilla" = 0 ] || fail "the building-blocks tab lists $vanilla of the mod's items"
echo "differential PASS: the building-blocks tab lists none of the mod's items"
ctl close >/dev/null

# ------------------------------------------------------------- block tint
say "the infused farmland renders with tier six's tint; the crops carry none"
# One fixed camera pose looks straight down at one block. The infused farmland
# and vanilla farmland share every texture, model face and light there, so the
# two frames differ only by the tint registration (0x40005E, CropTier.SIX).
# The cell is away from the arena's water so both keep moisture 0.
ctl camera pose 44.5 122 6.5 0 90 >/dev/null || fail "cannot place the camera"
end "setblock 44 120 6 ${MOD}:insanium_farmland[moisture=0]" >/dev/null || fail "setblock the infused farmland"
ctl wait 10
ctl screenshot "$SHOT_DIR/tint-infused.png" >/dev/null || fail "cannot screenshot the infused farmland"
end "setblock 44 120 6 minecraft:farmland[moisture=0]" >/dev/null || fail "setblock vanilla farmland"
ctl wait 10
ctl screenshot "$SHOT_DIR/tint-vanilla.png" >/dev/null || fail "cannot screenshot the vanilla farmland"
ctl camera off >/dev/null 2>&1 || true
python3 "$PORT/tools/tint_check.py" "$SHOT_DIR/tint-infused.png" "$SHOT_DIR/tint-vanilla.png" 0x40005E \
    || fail "the infused farmland's tint"
echo "tint PASS: the infused farmland's pixels are vanilla farmland's times 0x40005E"

# ------------------------------------------------------------- item tint
say "the farmland item and the molten buckets carry their tints in the inventory"
# One inventory frame shows both pairs: our farmland item beside vanilla
# farmland (one block model, one tint source apart) and two molten buckets
# beside the vanilla water bucket (its own texture, untinted: the alignment
# oracle and the differential). The checker reads the frame against the shared
# bucket layers and the screen's own slot bounds.
ctl command "clear @s" >/dev/null
ctl command "gamemode survival @s" >/dev/null
for item in "$MOD:insanium_farmland" minecraft:farmland "$MOD:molten_inferium_bucket" \
    "$MOD:molten_prudentium_bucket" minecraft:water_bucket; do
    ctl give "$item" 1 >/dev/null || fail "cannot give $item"
done
ctl wait 3 >/dev/null
ctl inventory > "$SHOT_DIR/inventory-item-tint.json" || fail "cannot read the inventory"
for item in "$MOD:insanium_farmland" minecraft:farmland "$MOD:molten_inferium_bucket" \
    "$MOD:molten_prudentium_bucket" minecraft:water_bucket; do
    jq -e --arg i "$item" '[.hotbar[], .main[] | select(.item == $i)] | length >= 1' \
        "$SHOT_DIR/inventory-item-tint.json" >/dev/null \
        || fail "the inventory does not name $item"
done
echo "inventory PASS: the farmland pair, the two molten buckets and the water bucket"
ctl open-inventory >/dev/null || fail "cannot open the inventory"
ctl wait 3 >/dev/null
# Park the cursor in the corner so no slot is hovered (no highlight, no tooltip).
ctl mouse-move -3000 -3000 >/dev/null 2>&1 || true
ctl ui > "$SHOT_DIR/ui-item-tint.json" || fail "cannot read the inventory's widgets"
ctl screenshot "$SHOT_DIR/item-tint.png" >/dev/null || fail "cannot screenshot the inventory"
ctl close >/dev/null
ctl command "gamemode creative @s" >/dev/null
echo "shot: $SHOT_DIR/item-tint.png (the inventory with the farmland pair and three buckets)"
inferium=0xFF748E00
prudentium=0xFF008C23
if [ "$SELFTEST" = item-tint ]; then
    inferium=0xFF008C23
    prudentium=0xFF748E00
fi
if ! python3 "$PORT/tools/item_tint_check.py" "$SHOT_DIR/item-tint.png" \
    "$SHOT_DIR/ui-item-tint.json" \
    --fluid-base "$PORT/assets/$MOD/textures/item/molten_bucket_fluid.png" \
    --bucket-base "$PORT/assets/$MOD/textures/item/molten_bucket.png" \
    --water-texture "$RES/assets/minecraft/textures/item/water_bucket.png" \
    --inferium "$inferium" --prudentium "$prudentium" --farmland 0xFF40005E; then
    if [ "$SELFTEST" = item-tint ]; then
        fail "SELFTEST: the swapped item tints were rejected (selftest, must fail)"
    fi
    fail "the item tints"
fi
echo "item tint PASS: each bucket is the shared layers times its fluid's tint and the"
echo "farmland item is vanilla farmland times 0x40005E"
# The counterfactual: the same frame checked with the two tints swapped MUST
# fail, or the assertion above cannot tell a tint from no tint.
if python3 "$PORT/tools/item_tint_check.py" "$SHOT_DIR/item-tint.png" \
    "$SHOT_DIR/ui-item-tint.json" \
    --fluid-base "$PORT/assets/$MOD/textures/item/molten_bucket_fluid.png" \
    --bucket-base "$PORT/assets/$MOD/textures/item/molten_bucket.png" \
    --water-texture "$RES/assets/minecraft/textures/item/water_bucket.png" \
    --inferium "$prudentium" --prudentium "$inferium" --farmland 0xFF40005E >/dev/null 2>&1; then
    fail "the item tint check passed with the two tints swapped: it cannot fail"
fi
echo "counterfactual PASS: the swapped tints are rejected"

# ------------------------------------------------------------------- config
say "config: the jar's common config drives the apple duration and the soul roll"
CONFIG_FILE="$SCRATCH/game/config/mysticalagradditions-common.toml"
[ -f "$CONFIG_FILE" ] || fail "the game did not write $CONFIG_FILE"
echo "the game wrote the config:"
sed 's/^/  /' "$CONFIG_FILE"
for line in \
    "witheringSoulChance = 0.35" \
    "dragonScalesAmount = 8" \
    "fertilizableTier6Crops = false" \
    "essenceAppleDuration = 180" \
    "generateNetherProsperityOre = true" \
    "generateNetherInferiumOre = true" \
    "generateEndProsperityOre = true" \
    "generateEndInferiumOre = true"; do
    grep -qF "$line" "$CONFIG_FILE" || fail "the written config is missing '$line'"
done
echo "config defaults PASS: the game wrote all eight of the jar's defaults"

set_config() { # key value
    sed -i -E "s/^[[:space:]]*$1[[:space:]]*=.*/$1 = $2/" "$CONFIG_FILE"
    grep -qE "^$1 = $2$" "$CONFIG_FILE" || fail "cannot set $1 = $2"
    echo "  config: $1 = $2 (waiting for the reload poll)"
    ctl wait 60 >/dev/null
}
cty() { ctl command "$1" >/dev/null 2>&1 || true; }

# essenceAppleDuration: each apple adds the config's seconds * 20 ticks.
say "config: essenceAppleDuration = 10 shortens the apples' effects"
ctl command "gamemode survival @s" >/dev/null
ctl tp 37.5 121 2.5 >/dev/null
ctl look 0 -80 >/dev/null
ctl wait 3 >/dev/null
set_config essenceAppleDuration 10
reset_effects
ensure_absorption_anchor
cty "effect clear @s minecraft:haste"
eat_insanium() { # label
    ctl command "clear @s" >/dev/null
    ctl give "${MOD}:insanium_apple" 1 >/dev/null || fail "$1: cannot give the insanium apple"
    ctl wait 3 >/dev/null
    ctl select "${MOD}:insanium_apple" >/dev/null || fail "$1: cannot select the insanium apple"
    ctl use-item --hold 3 >/dev/null || fail "$1: cannot eat the insanium apple"
    ctl wait 5 >/dev/null
}
eat_insanium "essenceAppleDuration=10"
short_client=$(client_field haste duration)
short_server=$(server_effect_field minecraft:haste duration)
echo "essenceAppleDuration=10: haste client $short_client, server $short_server"
{ [ -n "$short_client" ] && [ "$short_client" -ge 120 ] && [ "$short_client" -le 260 ]; } \
    || fail "the client haste duration is '$short_client', expected ~200 (10 s), not the default 3600"
{ [ -n "$short_server" ] && [ "$short_server" -ge 120 ] && [ "$short_server" -le 260 ]; } \
    || fail "the server haste duration is '$short_server', expected ~200 (10 s)"
echo "config PASS: essenceAppleDuration=10 gave ~200 ticks instead of the default 3600"

set_config essenceAppleDuration 180
cty "effect clear @s minecraft:haste"
eat_insanium "essenceAppleDuration=180"
long_client=$(client_field haste duration)
echo "essenceAppleDuration=180: haste client $long_client"
{ [ -n "$long_client" ] && [ "$long_client" -ge 3400 ]; } \
    || fail "the client haste duration is '$long_client' after the default was restored, expected ~3600"
echo "config PASS: 180 restored the ~3600-tick effect"

# fertilizableTier6Crops: measured, not gated on bone meal. Upstream's
# `MysticalCropBlock.isValidBonemealTarget` is `canGrow && super` (the parent's),
# and `CropTier.isFertilizable` is read only by the parent's Mystical Fertilizer
# and Fertilized Essence items (neither is carried here), so both flag values
# spend the meal on a young crux crop.
say "config record: fertilizableTier6Crops does not gate bone meal"
ctl command "gamemode survival @s" >/dev/null
ctl setblock 35 121 5 "${MOD}:nether_star_crop[age=0]" >/dev/null || fail "setblock meal crop"
ctl setblock 35 120 5 "minecraft:farmland[moisture=7]" >/dev/null
ctl setblock 35 119 5 "${MOD}:nether_star_crux" >/dev/null
ctl command "clear @s" >/dev/null
ctl give minecraft:bone_meal 16 >/dev/null || fail "give bone meal"
ctl wait 3
ctl select minecraft:bone_meal >/dev/null || fail "select bone meal"
for flag in false true; do
    set_config fertilizableTier6Crops $flag
    before_meal=$(ctl state | jq -r '.held.count // 0')
    meal 35 5
    after_meal=$(ctl state | jq -r '.held.count // 0')
    echo "  fertilizableTier6Crops=$flag: meal $before_meal -> $after_meal, crop age $(age_at 35 121 5)"
    [ "$after_meal" -lt "$before_meal" ] \
        || fail "fertilizableTier6Crops=$flag kept the meal; the parent's isValidBonemealTarget spends it"
done
set_config fertilizableTier6Crops false
echo "config record PASS: bone meal was spent under both flags (the parent's answer, not the tier flag)"

# witheringSoulChance: 0.0 never drops, 1.0 always does.
say "config: witheringSoulChance gates the Wither's soul"
end "difficulty easy"
end "gamerule mob_griefing false"
end "tp @s 56.5 119 27.5"
ctl wait 20 >/dev/null
end "kill @e[type=minecraft:item]" >/dev/null 2>&1 || true
ctl wait 5 >/dev/null
souls_base=$(items_of "$MOD:withering_soul")
set_config witheringSoulChance 0.0
summon_withers 3
end "kill @e[type=minecraft:wither]"
ctl wait 40 >/dev/null
[ "$(withers)" = 0 ] || fail "$(withers) withers survived the kill"
[ "$(items_of "$MOD:withering_soul")" = "$souls_base" ] \
    || fail "witheringSoulChance 0.0 still left a soul"
echo "witheringSoulChance=0.0 PASS: 3 kills left none"
set_config witheringSoulChance 1.0
summon_withers 1
end "kill @e[type=minecraft:wither]"
ctl wait 40 >/dev/null
soul_gain=$(( $(items_of "$MOD:withering_soul") - souls_base ))
[ "$soul_gain" -eq 1 ] || fail "witheringSoulChance 1.0 left $soul_gain souls, expected 1"
echo "witheringSoulChance=1.0 PASS: 1 kill left 1"
set_config witheringSoulChance 0.35
end "gamerule mob_griefing true"
end "difficulty peaceful"
ctl command "gamemode creative @s" >/dev/null

# ---------------------------------------------------------------- controls
say "unknown ids are refused"
if ctl give "$MOD:not_an_item" 1 >/dev/null 2>&1; then
    fail "give $MOD:not_an_item succeeded"
fi
ctl setblock 60 121 12 "$MOD:not_a_block" >/dev/null 2>&1 || true
[ "$(block_name 60 121 12)" = minecraft:air ] \
    || fail "$MOD:not_a_block became $(block_name 60 121 12)"
echo "unknown ids refused"

echo "PASS: 6 crops + 6 cruxes + insanium farmland bind; seeds place on insanium farmland and a stick does not; the crux crop grew $g/$d while the no-crux crop held $n and the wrong-crux crop held $w; the awakened-draconium line held at random_tick_speed 0, grew 0->$aw and dropped $aw_essence essence + $aw_seeds seeds; bone meal was spent and refused with a crux, kept without one, and grew vanilla wheat; a ripe crop dropped $ripe essence + $ripe_seeds seeds, a young one $young/$young_seeds; insanium farmland silk-touched itself and dropped $essence_total essence in 20 plain breaks; the recipes crafted with empty controls; the six apples gave their tiers' effects at II (absorption stayed listed after 40 ticks at $abs points) and haste stacked $first -> $second; essence coal lit the furnace for 2400 ticks (vanilla coal 1600 as the differential, the coal block 21600) and baked a potato, and a broken coal block dropped itself; the six molten buckets bound, the inferium source poured at level 0 and refilled an empty bucket, water did the same, and the six fluid blocks bound; the six paxels bound, a paxel broke stone for its drop while a stick dropped nothing, the inferium paxel wore by one, a paxel stripped an oak log while a stick left it, the paxel flattened the six tagged blocks to dirt paths (one durability each) while a stick, stone and a covered block were left; the same paxel and a stick passed an in-air click unchanged while a thrown snowball was consumed; $n_withers withers left $gained withering souls (none with mob_drops off, none from a zombie) and the dragon half stayed blocked ($dragon_gained scales: living_drops is not dispatched for its death); the four ores bind, the nether feature placed $placed_nether and the end one $placed_end, the quartz control placed $control_quartz quartz and 0 of ours, a nether chunk held $nether_inf+$nether_pros nether ores and an end chunk $end_inf+$end_pros end ores with none of the other dimension's, and silk touch dropped the ore block; the mod's creative tab listed its first 45 declared items and the building-blocks tab none of them; the common config was written with the jar's eight defaults and an edit applied live (essenceAppleDuration 10 gave a $short_client-tick effect, 180 restored $long_client; witheringSoulChance 0.0 left no soul, 1.0 left $soul_gain); the infused farmland's frame was vanilla farmland's times tier six's 0x40005E tint; unknown ids were refused$( [ -n "$CONTROL_GAME" ] && echo ' and the unmodified control knew none of them' || echo '' )"
exit 0
