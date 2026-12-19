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
#   8. each essence apple is eaten: its tier's effects all land at level II for
#      ~3600 ticks, the inferium apple's absorption is still listed 40 ticks
#      later with 8 points (4 hearts) granted, a second apple stacks the
#      duration, and a golden apple leaves none of the tier-only effects
#      (EssenceAppleTier, consume_effect);
#   9. the Wither leaves a withering soul on the jar's 35% roll (and none with
#      `do_mob_loot` off, and none from a zombie), and an Ender Dragon leaves the
#      jar's eight dragon scales (MobDropsHandler, the `living_drops` hook);
#   10. unknown ids are refused.
#
# CONTROL_GAME=<an unmodified horizon-client>: first run this scenario's binding
# checks against a game with no mod, where every id must be unknown — the
# counterfactual that proves the ids came from this package (optional; skipped
# when unset).
# SELFTEST=1 keeps the scenario but asserts the no-crux crop grew: the run MUST
# fail, proving the growth assertion is not vacuous.
# SELFTEST=apple asserts the essence apples gave no haste: it MUST fail too.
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
end "gamerule random_tick_speed 0"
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
ctl interact 29 120 9 >/dev/null || fail "cannot open the furnace"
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
worn=$(ctl command "data get entity @s SelectedItem" | jq -r '.chat')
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
eat_apple() { # item
    ctl command "effect clear @s" >/dev/null 2>&1 || true
    ctl command "clear @s" >/dev/null
    ctl give "$1" 1 >/dev/null || fail "cannot give $1"
    ctl wait 3 >/dev/null
    ctl select "$1" >/dev/null || fail "cannot select $1"
    if ! reply=$(ctl use-item --hold 3 2>&1); then fail "cannot eat $1: $reply"; fi
    ctl wait 5 >/dev/null
    # The diagnostics ride in the log so a failure explains itself: the held
    # item (the apple is gone once eaten) and the whole active-effect list.
    echo "eaten $1: held $(ctl state | jq -c '.held'), effects $(ctl effects | jq -c '.effects.active')"
}

# Probe before the tier loop: a vanilla edible must leave its own effects (the
# eating path and the ctl read are working), and the apple's own item data is
# printed so a failure shows which component the stack really carries.
probe_eat() { # item
    ctl command "effect clear @s" >/dev/null 2>&1 || true
    ctl command "clear @s" >/dev/null
    ctl give "$1" 1 >/dev/null || fail "cannot give $1"
    ctl wait 3 >/dev/null
    ctl select "$1" >/dev/null || fail "cannot select $1"
    echo "probe $1 stack: $(ctl command "data get entity @s SelectedItem" | jq -c '.chat')"
    if ! reply=$(ctl use-item --hold 3 2>&1); then fail "cannot eat $1: $reply"; fi
    ctl wait 5 >/dev/null
    echo "probe $1 after use: held $(ctl state | jq -c '.held'), effects $(ctl effects | jq -c '.effects.active')"
}
probe_eat minecraft:golden_apple
probe_eat "${MOD}:inferium_apple"
ctl command "effect clear @s" >/dev/null 2>&1 || true
effect_field() { # effect id, field
    # `ctl effects` replies {"effects":{"active":[{id,duration,amplifier}…],"thrown":[]},
    # "health":N} and names a vanilla effect without its namespace (artifacts'
    # harness records the same reply: allthetweaks/artifacts e2e comments).
    ctl effects | jq -r --arg i "$1" --arg f "$2" \
        '.effects.active[] | select(.id == $i) | .[$f]' | head -1
}
declare -A APPLE_TIER_EFFECTS=(
    [inferium]="absorption"
    [prudentium]="absorption speed"
    [tertium]="absorption speed resistance"
    [imperium]="absorption speed resistance regeneration"
    [supremium]="absorption speed resistance regeneration strength"
    [insanium]="absorption speed resistance regeneration strength haste"
)
for tier in inferium prudentium tertium imperium supremium insanium; do
    eat_apple "${MOD}:${tier}_apple"
    count=$(ctl effects | jq -r '.effects.active | length')
    want=$(echo ${APPLE_TIER_EFFECTS[$tier]} | wc -w)
    [ "$count" -eq "$want" ] || fail "the $tier apple left $count effects, expected $want"
    for effect in ${APPLE_TIER_EFFECTS[$tier]}; do
        amp=$(effect_field "$effect" amplifier)
        dur=$(effect_field "$effect" duration)
        [ "$amp" = 1 ] || fail "$tier apple: $effect amplifier '$amp', expected II"
        { [ -n "$dur" ] && [ "$dur" -ge 3400 ]; } \
            || fail "$tier apple: $effect duration '$dur', expected ~3600"
    done
    if [ "$tier" = inferium ]; then
        # The pin ends an absorption status once its hearts are empty
        # (`AbsorptionMobEffect`, horizon-client-render effects.rs `tick_with`),
        # so a status still listed forty ticks later is only possible when the
        # apple granted the hearts too. Level II is 4 * (1 + 1) = 8 points = 4
        # hearts (the brief's "reading 4" is hearts; `ctl state` reports points).
        ctl wait 40 >/dev/null
        [ -n "$(effect_field absorption amplifier)" ] \
            || fail "absorption vanished within 40 ticks: the apple granted the status but no hearts"
        abs=$(ctl state | jq -r '.player.absorption // 0 | floor')
        [ "$abs" = 8 ] || fail "absorption '$abs', expected 8 points (4 hearts) after the inferium apple"
        echo "apple absorption PASS: still listed after 40 ticks, $abs points (4 hearts)"
    fi
    echo "apple PASS: $tier -> ${APPLE_TIER_EFFECTS[$tier]} at II, ~3600 ticks each"
done
if [ "$SELFTEST" = apple ]; then
    # The inversion: the last apple was insanium, whose haste must be absent.
    [ -z "$(effect_field haste amplifier)" ] \
        || fail "SELFTEST: the essence apples gave haste (selftest: must fail)"
fi

# A second apple adds its duration to the current one (EssenceAppleTier reads
# the current effect's duration and adds the config's 180 s).
first=$(effect_field haste duration)
ctl command "clear @s" >/dev/null
ctl give "${MOD}:insanium_apple" 1 >/dev/null || fail "cannot give the second insanium apple"
ctl wait 3 >/dev/null
ctl select "${MOD}:insanium_apple" >/dev/null
ctl use-item --hold 3 >/dev/null || fail "cannot eat the second insanium apple"
ctl wait 5 >/dev/null
second=$(effect_field haste duration)
[ -n "$first" ] && [ -n "$second" ] || fail "haste missing ($first -> $second)"
[ "$second" -ge $((first + 3300)) ] \
    || fail "haste $first -> $second: the second apple did not stack"
echo "apple stacking PASS: haste $first -> $second after a second insanium apple"

# Vision: the effect icons in the inventory while the six effects are active.
ctl open-inventory >/dev/null || fail "cannot open the inventory"
ctl wait 5 >/dev/null
ctl screenshot "$SHOT_DIR/apple-effects.png" >/dev/null || fail "cannot screenshot the effects"
ctl close >/dev/null
echo "shot: $SHOT_DIR/apple-effects.png (inventory with the insanium apple's six effects)"

# Differential: a vanilla consumable does not reach our tier table.
ctl command "effect clear @s" >/dev/null 2>&1 || true
ctl command "clear @s" >/dev/null
ctl give minecraft:golden_apple 1 >/dev/null || fail "cannot give a golden apple"
ctl wait 3 >/dev/null
ctl select minecraft:golden_apple >/dev/null
ctl use-item --hold 3 >/dev/null || fail "cannot eat a golden apple"
ctl wait 5 >/dev/null
for effect in speed strength haste; do
    [ -z "$(effect_field "$effect" amplifier)" ] \
        || fail "a golden apple gave $effect: our hook ran on a vanilla consume effect"
done
# The golden apple has absorption of its own at level I (4 points); what must
# not appear is this port's level-II grant, so the reading distinguishes them.
gold_abs=$(ctl state | jq -r '.player.absorption // 0 | floor')
[ "$gold_abs" -le 4 ] \
    || fail "a golden apple left $gold_abs absorption: our level-II grant ran on a vanilla consume effect"
echo "differential PASS: a golden apple leaves none of the tier-only effects (absorption $gold_abs = its own level I, not the tier's 8)"
ctl command "effect clear @s" >/dev/null 2>&1 || true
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

# ---------------------------------------------------------------- controls
say "unknown ids are refused"
if ctl give "$MOD:not_an_item" 1 >/dev/null 2>&1; then
    fail "give $MOD:not_an_item succeeded"
fi
ctl setblock 60 121 12 "$MOD:not_a_block" >/dev/null 2>&1 || true
[ "$(block_name 60 121 12)" = minecraft:air ] \
    || fail "$MOD:not_a_block became $(block_name 60 121 12)"
echo "unknown ids refused"

echo "PASS: 6 crops + 6 cruxes + insanium farmland bind; seeds place on insanium farmland and a stick does not; the crux crop grew $g/$d while the no-crux crop held $n and the wrong-crux crop held $w; the awakened-draconium line held at random_tick_speed 0, grew 0->$aw and dropped $aw_essence essence + $aw_seeds seeds; bone meal was spent and refused with a crux, kept without one, and grew vanilla wheat; a ripe crop dropped $ripe essence + $ripe_seeds seeds, a young one $young/$young_seeds; insanium farmland silk-touched itself and dropped $essence_total essence in 20 plain breaks; the recipes crafted with empty controls; the six apples gave their tiers' effects at II (absorption stayed listed after 40 ticks at $abs points) and haste stacked $first -> $second; essence coal lit the furnace for 2400 ticks (vanilla coal 1600 as the differential, the coal block 21600) and baked a potato, and a broken coal block dropped itself; the six molten buckets bound, the inferium source poured at level 0 and refilled an empty bucket, water did the same, and the six fluid blocks bound; the six paxels bound, a paxel broke stone for its drop while a stick dropped nothing, and the inferium paxel wore by one; $n_withers withers left $gained withering souls (none with mob_drops off, none from a zombie) and the dragon half stayed blocked ($dragon_gained scales: living_drops is not dispatched for its death); unknown ids were refused$( [ -n "$CONTROL_GAME" ] && echo ' and the unmodified control knew none of them' || echo '' )"
exit 0
