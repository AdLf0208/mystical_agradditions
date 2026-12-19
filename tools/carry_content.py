#!/usr/bin/env python3
"""Carry the tier-6 crop/crux/farmland slice of Mystical Agradditions 8.0.15.

The jar is the ATM10 one (SHA-1 `be6e652d…000c`, SHA-256 `8876b360…f01e`,
`license="MIT"`), kept in `ports/_shared/carry-work/mysticalagradditions/`
together with `SOURCE.md`. Asset bytes are copied verbatim; the few data files
26.3 spells differently (item definitions, recipes, loot, tags) are written
from the jar's own values, and the block/item declarations name vanilla
templates. The shared crop-stage and infused-farmland models come from the
parent Mystical Agriculture jar (MIT) because the add-on's blockstates name
them in the parent's namespace, which our `.hmod` may not own.

Run: python3 tools/carry_content.py [--jar PATH] [--parent-jar PATH] [--check]
  --check  compare the files on disk with what the carry would write, exit 1
           on a difference (no writes).
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_JAR = (
    ROOT.parent / "_shared/carry-work/mysticalagradditions"
    / "MysticalAgradditions-1.21.1-8.0.15.jar"
)
DEFAULT_PARENT_JAR = (
    ROOT.parent / "_shared/carry-work/mysticalagriculture"
    / "MysticalAgriculture-1.21.1-8.0.29.jar"
)
JAR_SHA1 = "be6e652de107065342aa3f98945cc5b0b3fa000c"
JAR_SHA256 = "8876b360dedf006cd3bff26719fccc4b148d626fb8be1e7f5e427107826fb01e"
PARENT_JAR_SHA1 = "4a774506f65899683aa40b92fec972ddcc4fdc4f"
MOD = "mysticalagradditions"
MAX_AGE = 7

# `ModCrops`' six tier-6 crops, in registration order.
CROPS = [
    "nether_star",
    "dragon_egg",
    "gaia_spirit",
    "awakened_draconium",
    "neutronium",
    "nitro_crystal",
]

TITLES = {
    "nether_star": "Nether Star",
    "dragon_egg": "Dragon Egg",
    "gaia_spirit": "Gaia Spirit",
    "awakened_draconium": "Awakened Draconium",
    "neutronium": "Neutronium",
    "nitro_crystal": "Nitro Crystal",
}

# `ModItems`' six essence apples: `EssenceAppleItem(EssenceAppleTier.X)`, whose
# food is `alwaysEdible` with the tier's nutrition and saturation modifier, and
# whose effects are applied by our consume_effect hook (the effect list is
# `runtime::APPLE_TIERS`, tested there against the jar).
APPLES = [
    # name, hunger, saturationModifier
    ("inferium", 6, 0.3),
    ("prudentium", 8, 0.4),
    ("tertium", 10, 0.5),
    ("imperium", 12, 0.6),
    ("supremium", 16, 0.7),
    ("insanium", 20, 0.8),
]

APPLE_TITLES = {
    "inferium": "Inferium",
    "prudentium": "Prudentium",
    "tertium": "Tertium",
    "imperium": "Imperium",
    "supremium": "Supremium",
    "insanium": "Insanium",
}

# `ModItems`' six essence coals: `new EssenceCoalItem(id, fuel)`, whose
# `getBurnTime` returns the fuel (FINDINGS.md; the upstream 1.21 branch read at
# these values). `ModBlocks` gives each coal block's `EssenceCoalBlockItem`
# nine times its coal's fuel, a block being nine coals.
COALS = [
    ("inferium", 2400),
    ("prudentium", 4800),
    ("tertium", 9600),
    ("imperium", 19200),
    ("supremium", 38400),
    ("insanium", 76800),
]

COAL_TITLES = {
    "inferium": "Inferium",
    "prudentium": "Prudentium",
    "tertium": "Tertium",
    "imperium": "Imperium",
    "supremium": "Supremium",
    "insanium": "Insanium",
}

# `ModFluidTypes`' six molten types (the 1.21 branch, the 8.x line this jar
# builds from): one shared still/flowing sprite pair, each type's own
# `IClientFluidTypeExtensions.getTintColor` (0xAARRGGBB).
MOLTEN = [
    ("inferium", 0xFF748E00),
    ("prudentium", 0xFF008C23),
    ("tertium", 0xFFB74900),
    ("imperium", 0xFF007FDB),
    ("supremium", 0xFFC40000),
    ("soulium", 0xFF8C563C),
]

MOLTEN_TITLES = {
    "inferium": "Inferium",
    "prudentium": "Prudentium",
    "tertium": "Tertium",
    "imperium": "Imperium",
    "supremium": "Supremium",
    "soulium": "Soulium",
}

# `ModItems`' six paxels: `EssencePaxelItem(ModItemTier.X, …)`. The ATM10 jar
# carries six and the last is awakened supremium; there is no insanium paxel.
# `ModItemTier` (the 1.21 branch, the 8.x line this jar builds from): uses,
# speed, attack bonus, enchantment value.
PAXELS = [
    ("inferium", 2000, 9.0, 4.0, 12),
    ("prudentium", 2800, 11.0, 6.0, 14),
    ("tertium", 4000, 14.0, 9.0, 16),
    ("imperium", 6000, 19.0, 13.0, 18),
    ("supremium", 0, 25.0, 20.0, 20),
    ("awakened_supremium", 0, 30.0, 25.0, 22),
]

PAXEL_TITLES = {
    "inferium": "Inferium",
    "prudentium": "Prudentium",
    "tertium": "Tertium",
    "imperium": "Imperium",
    "supremium": "Supremium",
    "awakened_supremium": "Awakened Supremium",
}

# `BasePaxelItem` (Cucumber): the tier's speed on its three mineable tags, a
# durability of `(int)(uses * 1.5)`, the tier's attack bonus on a 4.0 base and
# a -3.2 attack speed.
PAXEL_MINEABLE = [
    "#minecraft:mineable/pickaxe",
    "#minecraft:mineable/axe",
    "#minecraft:mineable/shovel",
]
PAXEL_BASE_ATTACK_DAMAGE = 4.0
PAXEL_ATTACK_SPEED = -3.2
PAXEL_DURABILITY_FACTOR = 1.5

# The prepared 26.3 resource root (vanilla bucket textures for the bucket icons).
DEFAULT_RESOURCES = Path(
    os.environ.get(
        "HORIZON_RES", "/home/adlf/Desktop/horizon/.local/horizon-client/26.3"
    )
)

# `new BaseBlock(SoundType.STONE, 5.0F, 6.0F)` with its `EssenceCoalBlockItem`:
# no `requiresCorrectToolForDrops`, and the jar tags the block only under
# `mineable/pickaxe` (no `needs_*_tool`).
COAL_BLOCK = {
    "template": "minecraft:stone",
    "properties": {
        "hardness": 5.0,
        "explosion_resistance": 6.0,
        "sounds": "minecraft:stone",
    },
    "item": True,
}

# `ItemStack.get(COOKING_FUEL)`: the 26.3 component record, both fields
# required (`horizon-items/src/item_data/cooking_fuel.rs`).
def _cooking_fuel(burn_time: int) -> dict:
    return {
        "minecraft:cooking_fuel": {
            "burn_time": burn_time,
            "speed_multiplier": 1.0,
        }
    }

# Item models the add-on jar ships in our own namespace, copied verbatim.
OWN_ITEM_MODELS = [
    "insanium_essence",
    "dragon_scale",
    "withering_soul",
    *(f"{crop}_crux" for crop in CROPS),
    *(f"{name}_apple" for name, _, _ in APPLES),
    *(f"{name}_paxel" for name, *_ in PAXELS),
]

# `ModBlocks`: `BaseBlock(SoundType.STONE, 5.0F, 10.0F)` and the jar's
# `mineable/pickaxe` + `needs_stone_tool` tags.
CRUX_BLOCK = {
    "template": "minecraft:stone",
    "properties": {
        "hardness": 5.0,
        "explosion_resistance": 10.0,
        "sounds": "minecraft:stone",
        "requires_tool": True,
    },
    "item": True,
}

CROP_BLOCK = {
    "template": "minecraft:wheat",
    "item": False,
    "properties": {"hardness": 0.0},
    # MysticalCropBlock.SHAPE: a 4-pixel-high box for every age, no collision.
    "shapes": {"default": [[0.0, 0.0, 0.0, 1.0, 0.25, 1.0]]},
    "collision_shapes": {"default": []},
}

# `InfusedFarmlandBlock extends FarmBlock` with `Properties.ofFullCopy(FARMLAND)`.
FARMLAND_BLOCK = {"template": "minecraft:farmland", "item": True}

ITEM_DECLS = {
    **{
        f"{crop}_seeds": {
            "template": "minecraft:stick",
            "block": f"{MOD}:{crop}_crop",
        }
        for crop in CROPS
    },
    **{f"{crop}_essence": {"template": "minecraft:iron_nugget"} for crop in CROPS},
    "insanium_essence": {"template": "minecraft:iron_nugget"},
    "dragon_scale": {"template": "minecraft:iron_nugget"},
    "withering_soul": {"template": "minecraft:iron_nugget"},
}

# The two families whose seed material exists here (vanilla nether star, and
# the add-on's own dragon scale, a carried recipe item). The other four name
# botania/avaritia/draconicevolution/powah and are gaps.
SEED_MATERIALS = {
    "nether_star": "minecraft:nether_star",
    "dragon_egg": f"{MOD}:dragon_scale",
}

# The two crux recipes whose materials exist here; the other four are gaps.
CRUX_RECIPES = {
    "nether_star_crux": {
        "pattern": ["ESE", "WDW", "ESE"],
        "key": {
            "E": f"{MOD}:insanium_essence",
            "S": "minecraft:nether_star",
            "W": f"{MOD}:withering_soul",
            "D": "#c:storage_blocks/diamond",
        },
    },
    "dragon_egg_crux": {
        "pattern": ["ECE", "CDC", "ECE"],
        "key": {
            "E": f"{MOD}:insanium_essence",
            "C": f"{MOD}:dragon_scale",
            "D": "#c:storage_blocks/diamond",
        },
    },
}



# `ModItems`' six essence apples: `EssenceAppleItem(EssenceAppleTier.X)`, whose
# food is `alwaysEdible` with the tier's nutrition and saturation modifier, and
# whose effects are applied by our consume_effect hook (the effect list is
# `runtime::APPLE_TIERS`, tested there against the jar).
def _apple_item(name: str, hunger: int, saturation_modifier: float) -> dict:
    """`EssenceAppleItem`: always-edible food whose consume effect is ours."""
    return {
        "template": "minecraft:apple",
        "components": {
            # FoodProperties.Builder.nutrition(n).saturationModifier(m):
            # FoodProperties stores nutrition * modifier * 2.
            "minecraft:food": {
                "nutrition": hunger,
                "saturation": round(hunger * saturation_modifier * 2, 4),
                "can_always_eat": True,
            },
            # One effect of our own kind; the hook (support.rs) applies the tier.
            "minecraft:consumable": {
                "on_consume_effects": [
                    {"type": f"{MOD}:essence_apple", "tier": name}
                ]
            },
            # `EssenceAppleItem.isFoil` is always true.
            "minecraft:enchantment_glint_override": True,
        },
    }


def _paxel_item(
    uses: int, speed: float, attack_bonus: float, enchantability: int
) -> dict:
    """`EssencePaxelItem`: a pickaxe/axe/shovel with the tier's tool numbers."""
    components: dict = {
        "minecraft:tool": {
            "rules": [
                {"blocks": tag, "speed": speed, "correct_for_drops": True}
                for tag in PAXEL_MINEABLE
            ],
            "damage_per_block": 1,
        },
        "minecraft:enchantable": {"value": enchantability},
        "minecraft:attribute_modifiers": [
            {
                "type": "minecraft:attack_damage",
                "amount": PAXEL_BASE_ATTACK_DAMAGE + attack_bonus,
                "operation": "add_value",
                "slot": "mainhand",
                "id": "minecraft:base_attack_damage",
            },
            {
                "type": "minecraft:attack_speed",
                "amount": PAXEL_ATTACK_SPEED,
                "operation": "add_value",
                "slot": "mainhand",
                "id": "minecraft:base_attack_speed",
            },
        ],
    }
    if uses == 0:
        # `tier.getUses() == 0` is `EssencePaxelItem`'s UNBREAKABLE branch, but
        # `minecraft:unbreakable` is not a component any vanilla item carries,
        # so the pin's content validator refuses it (measured, run 50487401087).
        # Without MAX_DAMAGE the item has no damage capacity and never wears:
        # the same observable behaviour, recorded as a deviation in notes.md.
        pass
    else:
        components["minecraft:max_damage"] = int(uses * PAXEL_DURABILITY_FACTOR)
        components["minecraft:damage"] = 0
    return {
        "template": "minecraft:iron_ingot",
        "max_stack_size": 1,
        "components": components,
    }


def _json(value: object) -> bytes:
    return (json.dumps(value, indent=2) + "\n").encode()
def _rewrite_namespace(text: str) -> str:
    """Point a parent-namespace path into our own; the files are byte-equal otherwise."""
    return text.replace("mysticalagriculture:", f"{MOD}:")


def _loot_crop(name: str) -> dict:
    """`MysticalCropBlock.getDrops` for tier 6 (no secondary roll)."""
    block = f"{MOD}:{name}_crop"
    ripe = {
        "type": "minecraft:match_block",
        "blocks": block,
        "state": {"age": str(MAX_AGE)},
    }
    return {
        "type": "minecraft:block",
        "random_sequence": f"{MOD}:blocks/{name}_crop",
        "pools": [
            {
                "rolls": 1,
                "entries": [
                    {
                        "type": "minecraft:alternatives",
                        "children": [
                            {
                                "type": "minecraft:item",
                                "condition": ripe,
                                "name": f"{MOD}:{name}_essence",
                            },
                            {"type": "minecraft:item", "name": f"{MOD}:{name}_seeds"},
                        ],
                    }
                ],
            },
            {
                "rolls": 1,
                "condition": {
                    "type": "minecraft:match_block",
                    "blocks": block,
                    "state": {"age": str(MAX_AGE)},
                },
                "entries": [
                    {"type": "minecraft:item", "name": f"{MOD}:{name}_seeds"}
                ],
            },
        ],
    }


def _loot_crux(name: str) -> dict:
    return {
        "type": "minecraft:block",
        "pools": [
            {
                "rolls": 1,
                "condition": {"type": "minecraft:survives_explosion"},
                "entries": [{"type": "minecraft:item", "name": f"{MOD}:{name}"}],
            }
        ],
    }


def _loot_farmland() -> dict:
    """`InfusedFarmlandBlock.getDrops`: silk keeps it, else dirt + 25% essence."""
    return {
        "type": "minecraft:block",
        "random_sequence": f"{MOD}:blocks/insanium_farmland",
        "pools": [
            {
                "rolls": 1,
                "entries": [
                    {
                        "type": "minecraft:alternatives",
                        "children": [
                            {
                                "type": "minecraft:item",
                                "condition": "minecraft:tool/can_silk_touch",
                                "name": f"{MOD}:insanium_farmland",
                            },
                            {"type": "minecraft:item", "name": "minecraft:dirt"},
                        ],
                    }
                ],
            },
            {
                "rolls": 1,
                "condition": {
                    "type": "minecraft:inverted",
                    "term": "minecraft:tool/can_silk_touch",
                },
                "entries": [
                    {
                        "type": "minecraft:item",
                        "condition": {"type": "minecraft:random_chance", "chance": 0.25},
                        "name": f"{MOD}:insanium_essence",
                    }
                ],
            },
        ],
    }


def _seed_recipe(crop: str, material: str) -> dict:
    """The jar's `MEM/ESE/MEM` seed recipe, with the custom seed component
    replaced by vanilla wheat seeds (the base seed the parent port uses)."""
    return {
        "type": "minecraft:crafting_shaped",
        "group": f"{MOD}:seeds",
        "pattern": ["MEM", "ESE", "MEM"],
        "key": {
            "M": material,
            "E": f"{MOD}:{crop}_essence",
            "S": "minecraft:wheat_seeds",
        },
        "result": {"id": f"{MOD}:{crop}_seeds", "count": 1},
    }


def _crux_recipe(name: str, spec: dict) -> dict:
    return {
        "type": "minecraft:crafting_shaped",
        "group": f"{MOD}:cruxes",
        "pattern": spec["pattern"],
        "key": spec["key"],
        "result": {"id": f"{MOD}:{name}", "count": 1},
    }


def _tag(values: list[str]) -> bytes:
    return _json({"replace": False, "values": values})


def _molten_fluid(tint: int) -> dict:
    """`ModFluidTypes`/`ModFluids`: one shared look, the type's tint, water's flow rules.

    `BaseFlowingFluid.Properties` keeps `FlowingFluid`'s defaults (tick delay 5,
    drop off 1, slope search 4, no source conversion), and the jar gives every
    fluid a bucket item.
    """
    return {
        "sprite": f"{MOD}:block/molten_still",
        "tint": tint,
        "world": {
            "tick_delay": 5,
            "drop_off": 1,
            "slope_find_distance": 4,
            "source_conversion": False,
            "bucket": True,
        },
    }


def _bucket_texture(
    addon: zipfile.ZipFile, resources: Path, tint: int
) -> bytes:
    """The vanilla bucket with the jar's still texture tinted inside it.

    The fluid area is what `water_bucket.png` draws and `bucket.png` leaves
    transparent; the colour is the fluid type's own tint, as the jar's
    `fluid_container` model tinted the fluid layer.
    """
    from PIL import Image

    still = Image.open(
        io.BytesIO(addon.read(f"assets/{MOD}/textures/block/molten_still.png"))
    ).convert("RGBA")
    still = still.crop((0, 0, 16, 16))  # the first animation frame
    item = resources / "assets/minecraft/textures/item"
    bucket = Image.open(item / "bucket.png").convert("RGBA")
    water = Image.open(item / "water_bucket.png").convert("RGBA")
    red, green, blue = (tint >> 16) & 0xFF, (tint >> 8) & 0xFF, tint & 0xFF
    icon = Image.new("RGBA", (16, 16))
    for y in range(16):
        for x in range(16):
            base = bucket.getpixel((x, y))
            if water.getpixel((x, y)) != base:
                r, g, b, _ = still.getpixel((x, y))
                icon.putpixel((x, y), (r * red // 255, g * green // 255, b * blue // 255, 255))
            else:
                icon.putpixel((x, y), base)
    out = io.BytesIO()
    icon.save(out, "PNG")
    return out.getvalue()


def generated() -> dict[str, bytes]:
    """Every file the carry writes beyond the verbatim jar bytes."""
    files: dict[str, bytes] = {}
    # 26.3 item definitions (1.21.4 moved `models/item` to `items/`).
    item_models = [
        *[f"{crop}_seeds" for crop in CROPS],
        *[f"{crop}_essence" for crop in CROPS],
        *[f"{crop}_crux" for crop in CROPS],
        *[f"{name}_apple" for name, _, _ in APPLES],
        *[f"{name}_coal" for name, _ in COALS],
        *[f"{name}_coal_block" for name, _ in COALS],
        *[f"{name}_paxel" for name, *_ in PAXELS],
        "insanium_essence",
        "insanium_farmland",
        "dragon_scale",
        "withering_soul",
    ]
    for item in item_models:
        files[f"assets/{MOD}/items/{item}.json"] = _json(
            {"model": {"type": "minecraft:model", "model": f"{MOD}:item/{item}"}}
        )

    lang = {
        f"itemGroup.{MOD}": "Mystical Agradditions",
        f"block.{MOD}.insanium_farmland": "Insanium Farmland",
        f"item.{MOD}.insanium_essence": "Insanium Essence",
        f"item.{MOD}.dragon_scale": "Dragon Scale",
        f"item.{MOD}.withering_soul": "Withering Soul",
        f"cropTier.{MOD}.6": "6",
    }
    for crop in CROPS:
        title = TITLES[crop]
        lang[f"block.{MOD}.{crop}_crop"] = f"{title} Crop"
        lang[f"block.{MOD}.{crop}_crux"] = f"{title} Crux"
        lang[f"item.{MOD}.{crop}_seeds"] = f"{title} Seeds"
        lang[f"item.{MOD}.{crop}_essence"] = f"{title} Essence"
        lang[f"crop.{MOD}.{crop}"] = title
    for name, _, _ in APPLES:
        lang[f"item.{MOD}.{name}_apple"] = f"{APPLE_TITLES[name]} Apple"
    for name, _ in COALS:
        lang[f"item.{MOD}.{name}_coal"] = f"{COAL_TITLES[name]} Coal"
        lang[f"block.{MOD}.{name}_coal_block"] = f"{COAL_TITLES[name]} Coal Block"
    for name, _ in MOLTEN:
        title = f"Molten {MOLTEN_TITLES[name]}"
        lang[f"fluid.{MOD}.molten_{name}"] = title
        lang[f"fluid_type.{MOD}.molten_{name}"] = title
        lang[f"item.{MOD}.molten_{name}_bucket"] = f"{title} Bucket"
    for name, *_ in PAXELS:
        lang[f"item.{MOD}.{name}_paxel"] = f"{PAXEL_TITLES[name]} Paxel"
    files[f"assets/{MOD}/lang/en_us.json"] = _json(lang)

    for crop in CROPS:
        files[f"data/{MOD}/horizon/block/{crop}_crop.json"] = _json(CROP_BLOCK)
        files[f"data/{MOD}/horizon/block/{crop}_crux.json"] = _json(CRUX_BLOCK)
        files[f"data/{MOD}/loot_table/blocks/{crop}_crop.json"] = _json(
            _loot_crop(crop)
        )
        files[f"data/{MOD}/loot_table/blocks/{crop}_crux.json"] = _json(
            _loot_crux(f"{crop}_crux")
        )
    files[f"data/{MOD}/horizon/block/insanium_farmland.json"] = _json(
        FARMLAND_BLOCK
    )
    files[f"data/{MOD}/loot_table/blocks/insanium_farmland.json"] = _json(
        _loot_farmland()
    )

    for item, decl in ITEM_DECLS.items():
        files[f"data/{MOD}/horizon/item/{item}.json"] = _json(decl)
    for name, hunger, saturation_modifier in APPLES:
        files[f"data/{MOD}/horizon/item/{name}_apple.json"] = _json(
            _apple_item(name, hunger, saturation_modifier)
        )

    # Paxels: the tier's tool rules, durability and modifiers on a plain item.
    for name, uses, speed, attack_bonus, enchantability in PAXELS:
        files[f"data/{MOD}/horizon/item/{name}_paxel.json"] = _json(
            _paxel_item(uses, speed, attack_bonus, enchantability)
        )

    # Essence coal: a plain item whose only behaviour is its cooking fuel, and
    # a stone block whose block item burns nine times as long.
    for name, burn_time in COALS:
        files[f"data/{MOD}/horizon/item/{name}_coal.json"] = _json(
            {
                "template": "minecraft:iron_nugget",
                "components": _cooking_fuel(burn_time),
            }
        )
        files[f"data/{MOD}/horizon/block/{name}_coal_block.json"] = _json(
            {
                **COAL_BLOCK,
                "components": _cooking_fuel(burn_time * 9),
            }
        )
        files[f"data/{MOD}/loot_table/blocks/{name}_coal_block.json"] = _json(
            _loot_crux(f"{name}_coal_block")
        )

    # Molten fluids: one world fluid per tier with its bucket, plus the
    # bucket's 26.3 item definition and model (its icon is generated from the
    # jar's still texture in `verbatim`).
    for name, tint in MOLTEN:
        bucket = f"molten_{name}_bucket"
        files[f"data/{MOD}/horizon/fluid/molten_{name}.json"] = _json(
            _molten_fluid(tint)
        )
        files[f"assets/{MOD}/items/{bucket}.json"] = _json(
            {"model": {"type": "minecraft:model", "model": f"{MOD}:item/{bucket}"}}
        )
        files[f"assets/{MOD}/models/item/{bucket}.json"] = _json(
            {
                "parent": "minecraft:item/generated",
                "textures": {"layer0": f"{MOD}:item/{bucket}"},
            }
        )

    for crop, material in SEED_MATERIALS.items():
        files[f"data/{MOD}/recipe/{crop}_seeds.json"] = _json(
            _seed_recipe(crop, material)
        )
    for name, spec in CRUX_RECIPES.items():
        files[f"data/{MOD}/recipe/{name}.json"] = _json(_crux_recipe(name, spec))
    files[f"data/{MOD}/recipe/insanium_farmland.json"] = _json(
        {
            "type": "minecraft:crafting_shapeless",
            "group": "mysticalagriculture:farmland",
            "ingredients": [f"{MOD}:insanium_essence", "minecraft:farmland"],
            "result": {"id": f"{MOD}:insanium_farmland", "count": 1},
        }
    )
    # The six apple recipes are `golden_apple` + four of the tier's essence; only
    # insanium's essence is in this package (the parent port carries inferium
    # only), so one is carried and the other five are recorded gaps.
    files[f"data/{MOD}/recipe/insanium_apple.json"] = _json(
        {
            "type": "minecraft:crafting_shaped",
            "pattern": [" E ", "EAE", " E "],
            "key": {
                "A": "minecraft:golden_apple",
                "E": f"{MOD}:insanium_essence",
            },
            "result": {"id": f"{MOD}:insanium_apple", "count": 1},
        }
    )

    # Essence coal: the six storage-block recipes and their uncraft are all
    # craftable from this package's own items; of the six coal recipes only
    # insanium's essence is in the package, so it is carried (the parent port
    # carries inferium only; the other four essences are gaps).
    for name, _ in COALS:
        files[f"data/{MOD}/recipe/{name}_coal_block.json"] = _json(
            {
                "type": "minecraft:crafting_shaped",
                "pattern": ["EEE", "EEE", "EEE"],
                "key": {"E": f"{MOD}:{name}_coal"},
                "result": {"id": f"{MOD}:{name}_coal_block", "count": 1},
            }
        )
        # A plain id string: the object form `{"item": id}` the jar uses did
        # not match in game (run 50452193073), while the string form is what
        # every existing carried recipe uses.
        files[f"data/{MOD}/recipe/{name}_coal_block_uncraft.json"] = _json(
            {
                "type": "minecraft:crafting_shapeless",
                "ingredients": [f"{MOD}:{name}_coal_block"],
                "result": {"id": f"{MOD}:{name}_coal", "count": 9},
            }
        )
    files[f"data/{MOD}/recipe/insanium_coal.json"] = _json(
        {
            "type": "minecraft:crafting_shapeless",
            "ingredients": [
                "minecraft:coal",
                f"{MOD}:insanium_essence",
                f"{MOD}:insanium_essence",
            ],
            "result": {"id": f"{MOD}:insanium_coal", "count": 1},
        }
    )

    cruxes = [f"{MOD}:{crop}_crux" for crop in CROPS]
    coal_blocks = [f"{MOD}:{name}_coal_block" for name, _ in COALS]
    for name, _ in COALS:
        files[f"data/c/tags/item/storage_blocks/{name}_coal.json"] = _tag(
            [f"{MOD}:{name}_coal_block"]
        )
        files[f"data/c/tags/block/storage_blocks/{name}_coal.json"] = _tag(
            [f"{MOD}:{name}_coal_block"]
        )
    files["data/c/tags/item/storage_blocks/diamond.json"] = _tag(
        ["minecraft:diamond_block"]
    )
    files["data/minecraft/tags/block/supports_crops.json"] = _tag(
        [f"{MOD}:insanium_farmland"]
    )
    files["data/minecraft/tags/block/grows_crops.json"] = _tag(
        [f"{MOD}:insanium_farmland"]
    )
    files["data/minecraft/tags/block/mineable/shovel.json"] = _tag(
        [f"{MOD}:insanium_farmland"]
    )
    files["data/minecraft/tags/block/mineable/pickaxe.json"] = _tag(
        [*cruxes, *coal_blocks]
    )
    files["data/minecraft/tags/block/needs_stone_tool.json"] = _tag(cruxes)
    return files


def verbatim(
    addon: zipfile.ZipFile, parent: zipfile.ZipFile, resources: Path
) -> dict[str, bytes]:
    """Jar bytes copied as they are, plus the namespace-rewritten models."""
    files: dict[str, bytes] = {}

    def copy(jar: zipfile.ZipFile, source: str, target: str | None = None) -> None:
        files[f"{target or source}"] = jar.read(source)

    def rewrite(jar: zipfile.ZipFile, source: str, target: str) -> None:
        text = jar.read(source).decode()
        files[f"{target}"] = _rewrite_namespace(text).encode()

    for crop in CROPS:
        copy(
            addon,
            f"assets/{MOD}/textures/block/{crop}_crux.png",
            f"assets/{MOD}/textures/block/{crop}_crux.png",
        )
        copy(
            addon,
            f"assets/{MOD}/textures/block/flower/{crop}_flower.png",
        )
        crop_animation = f"assets/{MOD}/textures/block/flower/{crop}_flower.png.mcmeta"
        if crop_animation in addon.namelist():
            copy(addon, crop_animation)
        copy(
            addon,
            f"assets/{MOD}/textures/item/essence/{crop}_essence.png",
        )
        essence_animation = (
            f"assets/{MOD}/textures/item/essence/{crop}_essence.png.mcmeta"
        )
        if essence_animation in addon.namelist():
            copy(addon, essence_animation)
        copy(addon, f"assets/{MOD}/textures/item/seeds/{crop}_seeds.png")
        seeds_animation = f"assets/{MOD}/textures/item/seeds/{crop}_seeds.png.mcmeta"
        if seeds_animation in addon.namelist():
            copy(addon, seeds_animation)

        # Crux model/blockstate serve the block item as they are.
        copy(addon, f"assets/{MOD}/blockstates/{crop}_crux.json")
        copy(addon, f"assets/{MOD}/models/block/{crop}_crux.json")
        copy(addon, f"assets/{MOD}/models/item/{crop}_crux.json")

        # Crop blockstate + age-7 model, re-pointed from the parent's namespace.
        rewrite(
            addon,
            f"assets/mysticalagriculture/blockstates/{crop}_crop.json",
            f"assets/{MOD}/blockstates/{crop}_crop.json",
        )
        rewrite(
            addon,
            f"assets/mysticalagriculture/models/block/{crop}_crop.json",
            f"assets/{MOD}/models/block/{crop}_crop.json",
        )
        # Seed/essence item models live in the parent's namespace in the jar.
        rewrite(
            addon,
            f"assets/mysticalagriculture/models/item/{crop}_seeds.json",
            f"assets/{MOD}/models/item/{crop}_seeds.json",
        )
        rewrite(
            addon,
            f"assets/mysticalagriculture/models/item/{crop}_essence.json",
            f"assets/{MOD}/models/item/{crop}_essence.json",
        )

    for item in OWN_ITEM_MODELS:
        copy(addon, f"assets/{MOD}/models/item/{item}.json")

    for name, _ in COALS:
        copy(addon, f"assets/{MOD}/blockstates/{name}_coal_block.json")
        copy(addon, f"assets/{MOD}/models/block/{name}_coal_block.json")
        copy(addon, f"assets/{MOD}/models/item/{name}_coal.json")
        copy(addon, f"assets/{MOD}/models/item/{name}_coal_block.json")
        copy(addon, f"assets/{MOD}/textures/block/{name}_coal_block.png")
        copy(addon, f"assets/{MOD}/textures/item/{name}_coal.png")

    for name, _, _ in APPLES:
        copy(addon, f"assets/{MOD}/textures/item/{name}_apple.png")

    for name, *_ in PAXELS:
        copy(addon, f"assets/{MOD}/textures/item/{name}_paxel.png")

    for name, tint in MOLTEN:
        copy(addon, f"assets/{MOD}/blockstates/molten_{name}.json")
        copy(addon, f"assets/{MOD}/models/block/molten_{name}.json")
        files[f"assets/{MOD}/textures/item/molten_{name}_bucket.png"] = (
            _bucket_texture(addon, resources, tint)
        )
    for texture in ("molten_still", "molten_flowing"):
        copy(addon, f"assets/{MOD}/textures/block/{texture}.png")
        copy(addon, f"assets/{MOD}/textures/block/{texture}.png.mcmeta")

    copy(addon, f"assets/{MOD}/textures/item/insanium_essence.png")
    copy(addon, f"assets/{MOD}/textures/item/dragon_scale.png")
    copy(addon, f"assets/{MOD}/textures/item/withering_soul.png")
    rewrite(
        addon,
        f"assets/{MOD}/models/item/insanium_farmland.json",
        f"assets/{MOD}/models/item/insanium_farmland.json",
    )
    rewrite(
        addon,
        f"assets/{MOD}/blockstates/insanium_farmland.json",
        f"assets/{MOD}/blockstates/insanium_farmland.json",
    )

    # The parent's shared stage models/textures and the infused-farmland models
    # the add-on's blockstates name (MIT, parent jar).
    for age in range(8):
        rewrite(
            parent,
            f"assets/mysticalagriculture/models/block/mystical_resource_crop_{age}.json",
            f"assets/{MOD}/models/block/mystical_resource_crop_{age}.json",
        )
        copy(
            parent,
            f"assets/mysticalagriculture/textures/block/mystical_resource_crop_{age}.png",
            f"assets/{MOD}/textures/block/mystical_resource_crop_{age}.png",
        )
    rewrite(
        parent,
        "assets/mysticalagriculture/models/block/infused_farmland.json",
        f"assets/{MOD}/models/block/infused_farmland.json",
    )
    rewrite(
        parent,
        "assets/mysticalagriculture/models/block/infused_farmland_moist.json",
        f"assets/{MOD}/models/block/infused_farmland_moist.json",
    )
    return files


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--jar", type=Path, default=DEFAULT_JAR)
    parser.add_argument("--parent-jar", type=Path, default=DEFAULT_PARENT_JAR)
    parser.add_argument("--resources", type=Path, default=DEFAULT_RESOURCES)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()

    data = args.jar.read_bytes()
    digest = hashlib.sha1(data).hexdigest()
    if digest != JAR_SHA1:
        print(f"{args.jar}: SHA-1 {digest} is not the ATM10 file {JAR_SHA1}", file=sys.stderr)
        return 1
    if hashlib.sha256(data).hexdigest() != JAR_SHA256:
        print(f"{args.jar}: SHA-256 differs from the recorded ATM10 file", file=sys.stderr)
        return 1
    parent_digest = hashlib.sha1(args.parent_jar.read_bytes()).hexdigest()
    if parent_digest != PARENT_JAR_SHA1:
        print(
            f"{args.parent_jar}: SHA-1 {parent_digest} is not the parent 8.0.29 file "
            f"{PARENT_JAR_SHA1} (the shared crop-stage/farmland models come from it)",
            file=sys.stderr,
        )
        return 1

    wanted = generated()
    with zipfile.ZipFile(args.jar) as addon, zipfile.ZipFile(args.parent_jar) as parent:
        wanted.update(verbatim(addon, parent, args.resources))

    changed = 0
    for name, content in sorted(wanted.items()):
        path = ROOT / name
        current = path.read_bytes() if path.exists() else None
        if current == content:
            continue
        changed += 1
        print(("would write " if args.check else "write ") + name)
        if not args.check:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(content)

    print(
        f"{len(wanted)} files, {changed} {'pending' if args.check else 'written'}"
        f" (addon sha1 {digest})"
    )
    return 1 if args.check and changed else 0


if __name__ == "__main__":
    raise SystemExit(main())
