// The pure tier-6 crop rules, read from Mystical Agradditions 8.0.15
// (`lib/ModCrops.java`, `lib/ModCropTiers.java`,
// `block/InfusedFarmlandBlock.java`) and the parent Mystical Agriculture API
// (`MysticalCropBlock.canGrow`, `MysticalCropBlock.getDrops`,
// `CropTier.SIX`). This file is both the standalone Cargo library and the
// injected `game::mysticalagradditions` module; the game glue lives in
// `support.rs`.
//
// The harvest counts are here (`harvest`); the carried 26.3 loot tables are the
// content-only fallback for paths the native drop hook does not hear.

/// Vanilla `CropBlock.MAX_AGE` for the wheat template (8 ages, 0 through 7).
pub const MAX_AGE: u8 = 7;

/// `CropTier.SIX.setFarmland(ModBlocks.INSANIUM_FARMLAND)`.
pub const FARMLAND: &str = "mysticalagradditions:insanium_farmland";

/// `CropTier.SIX`'s colour (`lib/ModCropTiers.java`: `new CropTier(…, 6, 0x40005E, …)`):
/// the one `InfusedFarmlandBlock.getColor` answers for every tint index. A block tint
/// is read as RGB, so the value carries no alpha.
pub const TIER_SIX_COLOR: u32 = 0x40_00_5E;

/// The block tint registered for `block`, or `None`: only the infused farmland is
/// coloured (`client/handler/ColorHandler.onBlockColors` registers `IColored.BlockColors`
/// for every `InfusedFarmlandBlock`), with its tier's colour. The six crops are not:
/// `Crop.getFlowerColor` is 0 for each of them (the addon never calls `setColor`), and the
/// parent's crop tint registers a crop only when that colour is non-zero.
#[must_use]
pub fn block_tint(block: &str) -> Option<u32> {
    (block == FARMLAND).then_some(TIER_SIX_COLOR)
}

/// The item tint source `ColorHandler.onItemColors` registers for the infused
/// farmland item (`IColored.ItemBlockColors`, the block's own colour).
pub const FARMLAND_ITEM_TINT: &str = "mysticalagradditions:farmland";

/// The item tint source `ColorHandler.onItemColors` registers for the six
/// `molten_<tier>_bucket` items (the fluid type's `getTintColor`).
pub const MOLTEN_BUCKET_TINT: &str = "mysticalagradditions:molten_bucket";

/// Tier six's colour as an item tint reads it: the block tint's RGB under an
/// opaque alpha (the item renderer multiplies every channel).
pub const TIER_SIX_ITEM_COLOR: u32 = 0xFF00_0000 | TIER_SIX_COLOR;

/// The item tint `source` answers for `item`, or `None` when the source is not
/// ours or the item is not one it colours.
///
/// The item half of the jar's `ColorHandler`: the farmland item gets tier six's
/// colour (the same the block tint draws, [`TIER_SIX_COLOR`]) and each molten
/// bucket gets its fluid's tint, the one its fluid block is drawn with
/// ([`MoltenFluid::tint`]). Unlike a block tint, an item tint is read with all
/// four channels, so the farmland's colour carries an opaque alpha here.
///
/// [`MoltenFluid::tint`]: MoltenFluid::tint
#[must_use]
pub fn item_tint(source: &str, item: &str) -> Option<u32> {
    match source {
        FARMLAND_ITEM_TINT => (item == FARMLAND).then_some(TIER_SIX_ITEM_COLOR),
        MOLTEN_BUCKET_TINT => molten_tint(item),
        _ => None,
    }
}

/// The tint of the molten bucket `item`, or `None` for any other item.
fn molten_tint(item: &str) -> Option<u32> {
    let fluid = MoltenFluid::all().iter().find(|f| f.bucket() == item)?;
    Some(fluid.tint)
}

/// The parent's `requiresEffectiveFarmland` common-config default
/// (`config/ModConfigs.java`): tier-6 crops only need the crux, not the
/// tier's farmland, unless the pack turns this on.
pub const REQUIRES_EFFECTIVE_FARMLAND: bool = false;

/// One tier-6 crop from `ModCrops.java`: its block, seed, essence and the
/// crux `ModCrops.onPostRegisterCrops` sets on it.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Crop {
    /// The crop name in `ModCrops` (`nether_star`, ...).
    pub name: &'static str,
    /// The crop block (our namespace, see the deviation in `notes.md`).
    pub block: &'static str,
    /// The seeds item.
    pub seeds: &'static str,
    /// The essence the crop drops and the seed recipe uses.
    pub essence: &'static str,
    /// The crux block that must stand two blocks below the crop.
    pub crux: &'static str,
}

/// `ModCrops`' six tier-6 crops, in registration order.
pub const CROPS: [Crop; 6] = [
    Crop {
        name: "nether_star",
        block: "mysticalagradditions:nether_star_crop",
        seeds: "mysticalagradditions:nether_star_seeds",
        essence: "mysticalagradditions:nether_star_essence",
        crux: "mysticalagradditions:nether_star_crux",
    },
    Crop {
        name: "dragon_egg",
        block: "mysticalagradditions:dragon_egg_crop",
        seeds: "mysticalagradditions:dragon_egg_seeds",
        essence: "mysticalagradditions:dragon_egg_essence",
        crux: "mysticalagradditions:dragon_egg_crux",
    },
    Crop {
        name: "gaia_spirit",
        block: "mysticalagradditions:gaia_spirit_crop",
        seeds: "mysticalagradditions:gaia_spirit_seeds",
        essence: "mysticalagradditions:gaia_spirit_essence",
        crux: "mysticalagradditions:gaia_spirit_crux",
    },
    Crop {
        name: "awakened_draconium",
        block: "mysticalagradditions:awakened_draconium_crop",
        seeds: "mysticalagradditions:awakened_draconium_seeds",
        essence: "mysticalagradditions:awakened_draconium_essence",
        crux: "mysticalagradditions:awakened_draconium_crux",
    },
    Crop {
        name: "neutronium",
        block: "mysticalagradditions:neutronium_crop",
        seeds: "mysticalagradditions:neutronium_seeds",
        essence: "mysticalagradditions:neutronium_essence",
        crux: "mysticalagradditions:neutronium_crux",
    },
    Crop {
        name: "nitro_crystal",
        block: "mysticalagradditions:nitro_crystal_crop",
        seeds: "mysticalagradditions:nitro_crystal_seeds",
        essence: "mysticalagradditions:nitro_crystal_essence",
        crux: "mysticalagradditions:nitro_crystal_crux",
    },
];

impl Crop {
    /// The crop whose block is `block`, or `None` for any other block.
    #[must_use]
    pub fn by_block(block: &str) -> Option<Self> {
        CROPS.iter().copied().find(|crop| crop.block == block)
    }
}

/// A crop's `age` is ripe at the template's maximum; `CropBlock.isMaxAge`.
#[must_use]
pub fn is_ripe(age: u8) -> bool {
    age >= MAX_AGE
}

/// `MysticalCropBlock.canGrow` for a tier-6 crop: the block two below the
/// crop must be the crop's crux, and when `requires_effective_farmland` is on
/// the block directly below must be `insanium_farmland`. The required-biome
/// branch is empty for these six, so it is not modelled.
#[must_use]
pub fn can_grow(
    crop: Crop,
    below_two: &str,
    below: &str,
    requires_effective_farmland: bool,
) -> bool {
    if below_two != crop.crux {
        return false;
    }
    !requires_effective_farmland || below == FARMLAND
}

/// `CropTier.SIX.setSecondarySeedDrop(false)` (`lib/ModCropTiers.java`) makes
/// the tier's `Crop.getSecondaryChance` 0, so a ripe crop's essence and seed
/// counts never roll a second stack.
///
/// The stacks a broken crop leaves (`MysticalCropBlock.getDrops`).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Harvest {
    /// The crop's essence, 0 below the ripe age.
    pub essence: u32,
    /// The crop's seeds, always one for tier 6.
    pub seeds: u32,
}

/// `MysticalCropBlock.getDrops` for a tier-6 crop: below the ripe age one seed
/// and no essence; at the ripe age one essence and one seed. The jar's
/// `crop = 2` / `seed = 2` branches need a non-zero
/// `Crop.getSecondaryChance`, which tier 6's `secondarySeedDrop = false`
/// rules out. Upstream's 10 % fertilized essence is out of this slice (the
/// parent's item is not carried).
#[must_use]
pub fn harvest(age: u8) -> Harvest {
    Harvest {
        essence: u32::from(is_ripe(age)),
        seeds: 1,
    }
}

/// This package's id: the manifest's `id`, the resource namespace and the name
/// its config file starts with (`config/mysticalagradditions-common.toml`).
pub const MOD_ID: &str = "mysticalagradditions";

/// `config/ModConfigs.java`'s common-config values (8.0.15), the file
/// `register_configs` declares. `config_loading` and `config_reloading` hand
/// the file's text to [`ModConfig::parse`], and the hooks read the live table.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct ModConfig {
    /// `witheringSoulChance` (0..1): the chance a killed Wither leaves one soul.
    pub withering_soul_chance: f64,
    /// `dragonScalesAmount` (0..64): the stack an Ender Dragon leaves.
    pub dragon_scales_amount: u32,
    /// `fertilizableTier6Crops`: `CropTier.SIX`'s fertilizable flag. The
    /// parent's Mystical Fertilizer and Fertilized Essence read it; neither is
    /// carried here, and bone meal is not gated by it (`MysticalCropBlock`'s
    /// `isValidBonemealTarget` is `canGrow && super`).
    pub fertilizable_tier6_crops: bool,
    /// `essenceAppleDuration` (seconds, at least 1): what each apple adds.
    pub essence_apple_duration: u32,
    /// `generateNetherProsperityOre`: the nether prosperity ore's modifier.
    pub generate_nether_prosperity_ore: bool,
    /// `generateNetherInferiumOre`: the nether inferium ore's modifier.
    pub generate_nether_inferium_ore: bool,
    /// `generateEndProsperityOre`: the end prosperity ore's modifier.
    pub generate_end_prosperity_ore: bool,
    /// `generateEndInferiumOre`: the end inferium ore's modifier.
    pub generate_end_inferium_ore: bool,
}

impl Default for ModConfig {
    fn default() -> Self {
        JAR_DEFAULTS
    }
}

/// The jar's defaults for [`ModConfig`], as a const so the live table can
/// start from them before the game reads the file.
pub const JAR_DEFAULTS: ModConfig = ModConfig {
    withering_soul_chance: WITHERING_SOUL_CHANCE,
    dragon_scales_amount: DRAGON_SCALES_AMOUNT,
    fertilizable_tier6_crops: false,
    essence_apple_duration: APPLE_EFFECT_SECONDS,
    generate_nether_prosperity_ore: true,
    generate_nether_inferium_ore: true,
    generate_end_prosperity_ore: true,
    generate_end_inferium_ore: true,
};

impl ModConfig {
    /// The text the game writes to `config/mysticalagradditions-common.toml`
    /// when the file is missing: every key with the jar's default and its
    /// comment, in `ModConfigs` order.
    #[must_use]
    pub const fn default_text() -> &'static str {
        "\
# General configuration options.
[General]
	# The percentage chance that a Wither will drop a Withering Soul when killed.
	witheringSoulChance = 0.35
	# The amount of Dragon Scales that an Ender Dragon will drop when killed.
	dragonScalesAmount = 8
	# Can tier 6 crops be fertilized using Mystical Fertilizer or Fertilized Essence?
	fertilizableTier6Crops = false
	# The duration of each Essence Apples effects in seconds.
	essenceAppleDuration = 180

# World generation options.
[World]
	# Should Nether Prosperity Ore generate in the world?
	generateNetherProsperityOre = true
	# Should Nether Inferium Ore generate in the world?
	generateNetherInferiumOre = true
	# Should End Prosperity Ore generate in the world?
	generateEndProsperityOre = true
	# Should End Inferium Ore generate in the world?
	generateEndInferiumOre = true
"
    }

    /// Parse the common config's text. A value is clamped to its jar range
    /// (`defineInRange`); a missing, unreadable or unknown key keeps its
    /// default, as the game corrects an invalid file to the defaults.
    #[must_use]
    pub fn parse(text: &str) -> Self {
        let mut config = Self::default();
        for line in text.lines() {
            let line = line.trim();
            if line.is_empty() || line.starts_with('#') || line.starts_with('[') {
                continue;
            }
            let Some((key, value)) = line.split_once('=') else {
                continue;
            };
            let value = value.split('#').next().unwrap_or_default().trim();
            match key.trim() {
                "witheringSoulChance" => {
                    // Out of range clamps; unreadable text keeps the default.
                    let chance = value.parse::<f64>().unwrap_or(f64::NAN);
                    if chance.is_finite() {
                        config.withering_soul_chance = chance.clamp(0.0, 1.0);
                    }
                }
                "dragonScalesAmount" => {
                    if let Ok(amount) = value.parse::<u32>() {
                        config.dragon_scales_amount = amount.min(DRAGON_SCALES_MAX);
                    }
                }
                "fertilizableTier6Crops" => {
                    if let Ok(on) = value.parse::<bool>() {
                        config.fertilizable_tier6_crops = on;
                    }
                }
                "essenceAppleDuration" => {
                    if let Ok(seconds) = value.parse::<u32>() {
                        config.essence_apple_duration = seconds.clamp(1, i32::MAX as u32);
                    }
                }
                "generateNetherProsperityOre" => {
                    if let Ok(on) = value.parse::<bool>() {
                        config.generate_nether_prosperity_ore = on;
                    }
                }
                "generateNetherInferiumOre" => {
                    if let Ok(on) = value.parse::<bool>() {
                        config.generate_nether_inferium_ore = on;
                    }
                }
                "generateEndProsperityOre" => {
                    if let Ok(on) = value.parse::<bool>() {
                        config.generate_end_prosperity_ore = on;
                    }
                }
                "generateEndInferiumOre" => {
                    if let Ok(on) = value.parse::<bool>() {
                        config.generate_end_inferium_ore = on;
                    }
                }
                _ => {}
            }
        }
        config
    }

    /// The ticks one apple adds to an effect: `essenceAppleDuration * 20`,
    /// saturated to the jar's `int` duration.
    #[must_use]
    pub fn apple_effect_ticks(self) -> i32 {
        self.essence_apple_duration
            .saturating_mul(20)
            .min(i32::MAX as u32) as i32
    }
}

/// `defineInRange("dragonScalesAmount", 8, 0, 64)`'s upper bound.
pub const DRAGON_SCALES_MAX: u32 = 64;

/// `config/ModConfigs.java`'s `witheringSoulChance` (default 0.35): the chance a
/// killed Wither leaves one `withering_soul` (`MobDropsHandler.onLivingDrops`).
pub const WITHERING_SOUL_CHANCE: f64 = 0.35;

/// `config/ModConfigs.java`'s `dragonScalesAmount` (default 8): the stack an Ender
/// Dragon leaves (`MobDropsHandler.onLivingDrops`).
pub const DRAGON_SCALES_AMOUNT: u32 = 8;

/// `ModItems.WITHERING_SOUL`, the Wither's drop.
pub const WITHERING_SOUL: &str = "mysticalagradditions:withering_soul";

/// `ModItems.DRAGON_SCALE`, the Ender Dragon's drop.
pub const DRAGON_SCALE: &str = "mysticalagradditions:dragon_scale";

/// The Wither's entity id (`WitherBoss`), the only mob that rolls the soul.
pub const WITHER: &str = "minecraft:wither";

/// The Ender Dragon's entity id (`EnderDragon`), the only mob that leaves scales.
pub const ENDER_DRAGON: &str = "minecraft:ender_dragon";

/// The `do_mob_loot` gate `MobDropsHandler.onLivingDrops` returns on
/// (`level.getGameRules().getBoolean(GameRules.RULE_DOMOBLOOT)`).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MobLoot {
    /// `do_mob_loot` is on: the handler runs.
    Enabled,
    /// `do_mob_loot` is off: the handler adds nothing.
    Disabled,
}

/// The extra stacks `MobDropsHandler.onLivingDrops` appends to a dying mob's own
/// drops.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub struct MobDrops {
    /// `withering_soul` stacks: one on a successful roll, none otherwise.
    pub withering_souls: u32,
    /// `dragon_scale` stacks: [`DRAGON_SCALES_AMOUNT`] for the dragon, none otherwise.
    pub dragon_scales: u32,
}

/// `MobDropsHandler.onLivingDrops` for a dying mob of `kind`, given the 0..1 `roll`
/// the handler draws for the Wither (`Math.random() < witheringSoulChance`) and the
/// `do_mob_loot` answer `loot`.
///
/// A Wither leaves one `withering_soul` when `roll` is under the config's
/// chance; an Ender Dragon leaves the config's `dragonScalesAmount`
/// `dragon_scale` with no roll at all; every other kind, and a disabled
/// `do_mob_loot`, adds nothing.
#[must_use]
pub fn mob_drops(kind: &str, roll: f64, loot: MobLoot, config: ModConfig) -> MobDrops {
    if loot == MobLoot::Disabled {
        return MobDrops::default();
    }
    MobDrops {
        withering_souls: u32::from(kind == WITHER && roll < config.withering_soul_chance),
        dragon_scales: if kind == ENDER_DRAGON {
            config.dragon_scales_amount
        } else {
            0
        },
    }
}

/// `EssenceAppleTier` (8.0.15): one essence apple's food values and the effects
/// its `onFoodEaten` applies.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct AppleTier {
    /// The tier's name in `EssenceAppleTier` (`inferium`, …); the recipe's too.
    pub name: &'static str,
    /// `FoodProperties.Builder.nutrition`.
    pub hunger: u32,
    /// `FoodProperties.Builder.saturationModifier`: a food's saturation is
    /// `hunger * saturation_modifier * 2` (`FoodProperties`'s constructor).
    pub saturation_modifier: f32,
    /// The effects applied, in `List.of(...)` order.
    pub effects: &'static [&'static str],
}

/// `MobEffects.ABSORPTION`.
pub const ABSORPTION: &str = "minecraft:absorption";
/// `MobEffects.MOVEMENT_SPEED`.
pub const SPEED: &str = "minecraft:speed";
/// `MobEffects.DAMAGE_RESISTANCE`.
pub const RESISTANCE: &str = "minecraft:resistance";
/// `MobEffects.REGENERATION`.
pub const REGENERATION: &str = "minecraft:regeneration";
/// `MobEffects.DAMAGE_BOOST`.
pub const STRENGTH: &str = "minecraft:strength";
/// `MobEffects.DIG_SPEED`.
pub const HASTE: &str = "minecraft:haste";

/// `ModConfigs.ESSENCE_APPLE_DURATION`'s default, in seconds.
pub const APPLE_EFFECT_SECONDS: u32 = 180;

/// The ticks one apple adds to each effect (`seconds * 20`).
pub const APPLE_EFFECT_TICKS: i32 = APPLE_EFFECT_SECONDS as i32 * 20;

/// `new MobEffectInstance(effect, duration, 1)`: level II.
pub const APPLE_EFFECT_AMPLIFIER: i32 = 1;

/// `EssenceAppleTier`'s six tiers, in declaration order.
pub const APPLE_TIERS: [AppleTier; 6] = [
    AppleTier {
        name: "inferium",
        hunger: 6,
        saturation_modifier: 0.3,
        effects: &[ABSORPTION],
    },
    AppleTier {
        name: "prudentium",
        hunger: 8,
        saturation_modifier: 0.4,
        effects: &[ABSORPTION, SPEED],
    },
    AppleTier {
        name: "tertium",
        hunger: 10,
        saturation_modifier: 0.5,
        effects: &[ABSORPTION, SPEED, RESISTANCE],
    },
    AppleTier {
        name: "imperium",
        hunger: 12,
        saturation_modifier: 0.6,
        effects: &[ABSORPTION, SPEED, RESISTANCE, REGENERATION],
    },
    AppleTier {
        name: "supremium",
        hunger: 16,
        saturation_modifier: 0.7,
        effects: &[ABSORPTION, SPEED, RESISTANCE, REGENERATION, STRENGTH],
    },
    AppleTier {
        name: "insanium",
        hunger: 20,
        saturation_modifier: 0.8,
        effects: &[ABSORPTION, SPEED, RESISTANCE, REGENERATION, STRENGTH, HASTE],
    },
];

impl AppleTier {
    /// The tier named `name`, or `None` for any other name.
    #[must_use]
    pub fn by_name(name: &str) -> Option<Self> {
        APPLE_TIERS.iter().copied().find(|tier| tier.name == name)
    }

    /// The saturation `EssenceAppleItem`'s `FoodProperties` carries:
    /// `nutrition * saturationModifier * 2`.
    #[must_use]
    pub fn saturation(self) -> f32 {
        self.hunger as f32 * self.saturation_modifier * 2.0
    }

    /// The amplifier this tier grants `effect` at, or `None` when the tier does
    /// not name it: every named effect is `new MobEffectInstance(effect,
    /// duration, 1)`, level II.
    #[must_use]
    pub fn amplifier_of(self, effect: &str) -> Option<i32> {
        self.effects
            .contains(&effect)
            .then_some(APPLE_EFFECT_AMPLIFIER)
    }
}

/// `EssenceAppleTier.addPotionEffect`'s new duration in ticks: the effect's
/// current ticks plus what one apple adds, or the apple's alone when the entity
/// has it not.
#[must_use]
pub fn stacked_duration(current: Option<i32>, added: i32) -> i32 {
    current.unwrap_or_default().saturating_add(added)
}

/// `AbsorptionMobEffect`'s grant for an absorption effect at `amplifier`: four
/// points (two hearts) per level, `4 * (amplifier + 1)`. It is also the effect's
/// own `max_absorption` modifier (`mobs/armor.rs::absorption_bonus`), so the
/// grant can never exceed the cap the effect itself sets.
#[must_use]
pub fn absorption_grant(amplifier: i32) -> f32 {
    4.0 * (amplifier + 1) as f32
}

/// `EssenceCoalItem` (`item/EssenceCoalItem.java`): one essence coal per tier,
/// whose furnace burn time `ModItems` passes to its constructor.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct EssenceCoal {
    /// The tier name (`inferium`, …): the item is `<name>_coal` and its
    /// storage block `<name>_coal_block`.
    pub name: &'static str,
    /// `EssenceCoalItem.getBurnTime`, in furnace ticks.
    pub burn_time: i32,
}

/// `ModItems.INFERIUM_COAL` … `INSANIUM_COAL`, in declaration order.
pub const ESSENCE_COAL: [EssenceCoal; 6] = [
    EssenceCoal {
        name: "inferium",
        burn_time: 2400,
    },
    EssenceCoal {
        name: "prudentium",
        burn_time: 4800,
    },
    EssenceCoal {
        name: "tertium",
        burn_time: 9600,
    },
    EssenceCoal {
        name: "imperium",
        burn_time: 19200,
    },
    EssenceCoal {
        name: "supremium",
        burn_time: 38400,
    },
    EssenceCoal {
        name: "insanium",
        burn_time: 76800,
    },
];

impl EssenceCoal {
    /// The tier named `name`, or `None` for any other name.
    #[must_use]
    pub fn by_name(name: &str) -> Option<Self> {
        ESSENCE_COAL.iter().copied().find(|coal| coal.name == name)
    }

    /// `EssenceCoalBlockItem.getBurnTime`: `ModBlocks` gives every coal block's
    /// item nine times its coal's burn time (a block is nine coals).
    #[must_use]
    pub fn block_burn_time(self) -> i32 {
        self.burn_time * 9
    }
}

/// One molten fluid from `ModFluids`/`ModFluidTypes`: its tier name and the
/// `IClientFluidTypeExtensions.getTintColor` the jar draws the shared
/// still/flowing sprites with.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct MoltenFluid {
    /// The tier name (`inferium`, …): the fluid is `molten_<name>`, its bucket
    /// `molten_<name>_bucket`.
    pub name: &'static str,
    /// `0xAARRGGBB`, the jar's tint for the fluid (its textures are shared).
    pub tint: u32,
}

/// The one still sprite the six molten fluids share (`ModFluidTypes.STILL_TEXTURE`).
pub const MOLTEN_STILL: &str = "mysticalagradditions:block/molten_still";

/// `ModFluids`' six molten fluids, in declaration order, with the tints
/// `ModFluidTypes` draws their shared sprites with.
pub const MOLTEN_FLUIDS: [MoltenFluid; 6] = [
    MoltenFluid {
        name: "inferium",
        tint: 0xFF74_8E00,
    },
    MoltenFluid {
        name: "prudentium",
        tint: 0xFF00_8C23,
    },
    MoltenFluid {
        name: "tertium",
        tint: 0xFFB7_4900,
    },
    MoltenFluid {
        name: "imperium",
        tint: 0xFF00_7FDB,
    },
    MoltenFluid {
        name: "supremium",
        tint: 0xFFC4_0000,
    },
    MoltenFluid {
        name: "soulium",
        tint: 0xFF8C_563C,
    },
];

impl MoltenFluid {
    /// Every molten fluid, in `ModFluids` declaration order.
    #[must_use]
    pub fn all() -> &'static [MoltenFluid] {
        &MOLTEN_FLUIDS
    }

    /// The fluid whose tier is `name`, or `None` for any other name.
    #[must_use]
    pub fn by_name(name: &str) -> Option<Self> {
        Self::all().iter().copied().find(|fluid| fluid.name == name)
    }

    /// The fluid's registry name, `mysticalagradditions:molten_<tier>`: its
    /// block's id too.
    #[must_use]
    pub fn id(self) -> String {
        format!("mysticalagradditions:molten_{}", self.name)
    }

    /// Its flowing form: the pin names it `flowing_<path>` (the jar's own is
    /// `<path>_flowing`, a recorded deviation).
    #[must_use]
    pub fn flowing_id(self) -> String {
        format!("mysticalagradditions:flowing_molten_{}", self.name)
    }

    /// The filled bucket the world fluid declares: `molten_<tier>_bucket`.
    #[must_use]
    pub fn bucket(self) -> String {
        format!("{}_bucket", self.id())
    }
}

/// One paxel from `ModItems`/`ModItemTier` (8.0.15): the tier numbers the item
/// is built from.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct PaxelTier {
    /// The tier name (`inferium`, …): the item is `<name>_paxel`.
    pub name: &'static str,
    /// `Tier.getUses`: the item's base durability, 0 for an unbreakable tier.
    pub uses: u32,
    /// `Tier.getSpeed`: the mining speed every rule of the tool uses.
    pub speed: f32,
    /// `Tier.getAttackDamageBonus`, added to the paxel's own base.
    pub attack_bonus: f32,
    /// `Tier.getEnchantmentValue`.
    pub enchantability: u32,
}

/// `BasePaxelItem`'s `defaultDurability((int) (tier.getUses() * 1.5))`: a paxel
/// lasts half again as long as the tier's other tools.
pub const PAXEL_DURABILITY_FACTOR: f64 = 1.5;

/// `BasePaxelItem`'s `super(4.0F, -3.2F, tier, …)`: the attack damage before
/// the tier's bonus and the attack speed.
pub const PAXEL_BASE_ATTACK_DAMAGE: f32 = 4.0;

/// The paxel's attack-speed modifier (`-3.2F`).
pub const PAXEL_ATTACK_SPEED: f32 = -3.2;

/// The one `minecraft:block_transformer` a paxel carries. `BasePaxelItem`'s
/// `useOn` tries the axe actions before the shovel's, and the pin's
/// `minecraft:block_transformer` component names exactly one transformer
/// (`horizon-items/src/items.rs`: `block_transformer: Option<String>`), so the
/// axe is the half this package can carry; the shovel half stays recorded as
/// blocked.
pub const PAXEL_BLOCK_TRANSFORMER: &str = "minecraft:axe";

/// `ModItemTier`'s six paxel tiers, in `ModItems` order. The ATM10 jar carries
/// six paxels and the last is awakened supremium; there is no insanium paxel
/// in the artefact.
pub const PAXEL_TIERS: [PaxelTier; 6] = [
    PaxelTier {
        name: "inferium",
        uses: 2000,
        speed: 9.0,
        attack_bonus: 4.0,
        enchantability: 12,
    },
    PaxelTier {
        name: "prudentium",
        uses: 2800,
        speed: 11.0,
        attack_bonus: 6.0,
        enchantability: 14,
    },
    PaxelTier {
        name: "tertium",
        uses: 4000,
        speed: 14.0,
        attack_bonus: 9.0,
        enchantability: 16,
    },
    PaxelTier {
        name: "imperium",
        uses: 6000,
        speed: 19.0,
        attack_bonus: 13.0,
        enchantability: 18,
    },
    PaxelTier {
        name: "supremium",
        uses: 0,
        speed: 25.0,
        attack_bonus: 20.0,
        enchantability: 20,
    },
    PaxelTier {
        name: "awakened_supremium",
        uses: 0,
        speed: 30.0,
        attack_bonus: 25.0,
        enchantability: 22,
    },
];

impl PaxelTier {
    /// The tier named `name`, or `None` for any other name.
    #[must_use]
    pub fn by_name(name: &str) -> Option<Self> {
        PAXEL_TIERS.iter().copied().find(|tier| tier.name == name)
    }

    /// The item's durability: the tier's uses times [`PAXEL_DURABILITY_FACTOR`],
    /// 0 for an unbreakable tier (`Tier.getUses() == 0`).
    #[must_use]
    pub fn max_damage(self) -> u32 {
        (f64::from(self.uses) * PAXEL_DURABILITY_FACTOR) as u32
    }

    /// `DiggerItem.createAttributes`: the paxel's base attack damage plus the
    /// tier's bonus.
    #[must_use]
    pub fn attack_damage(self) -> f32 {
        PAXEL_BASE_ATTACK_DAMAGE + self.attack_bonus
    }
}

/// The paxel's registry id: `<tier>_paxel` in our namespace.
#[must_use]
pub fn paxel_id(name: &str) -> String {
    format!("mysticalagradditions:{name}_paxel")
}

/// The vanilla tag a shovel flattens: `data/minecraft/tags/block/turns_into_dirt_path.json`
/// (at 26.3: grass block, dirt, podzol, coarse dirt, mycelium, rooted dirt).
pub const TURNS_INTO_DIRT_PATH_TAG: &str = "minecraft:turns_into_dirt_path";

/// The tag the block above must be in: `minecraft:air` (air, cave air, void air).
pub const AIR_TAG: &str = "minecraft:air";

/// What the shovel turns the tagged blocks into (`block_transformer/shovel.json`).
pub const DIRT_PATH: &str = "minecraft:dirt_path";

/// The sound the vanilla shovel transform plays (`shovel.json`: `sound`).
pub const FLATTEN_SOUND: &str = "minecraft:item.shovel.flatten";

/// The one face the shovel refuses (`shovel.json`: `disallowed_faces: ["down"]`).
pub const DISALLOWED_FACE: [i32; 3] = [0, -1, 0];

/// The block a paxel click leaves, or `None` when the click is not the shovel's flatten.
///
/// `BasePaxelItem.useOn` runs the axe's actions and then the shovel's; the pin's
/// `minecraft:block_transformer` names one transformer per item, so this package carries the
/// axe there and answers the shovel's one action from the item-side `use_on` Part instead.
/// The rule is vanilla's `block_transformer/shovel.json`: the clicked block is in
/// [`TURNS_INTO_DIRT_PATH_TAG`], the block above it is in [`AIR_TAG`], and the clicked face is
/// not [`DISALLOWED_FACE`]. `None` for an unreadable tag, as an unloaded block is.
#[must_use]
pub fn flatten_target(
    clicked_in_tag: Option<bool>,
    above_is_air: Option<bool>,
    face: [i32; 3],
) -> Option<&'static str> {
    let _ = (clicked_in_tag, above_is_air, face);
    todo!("the shovel's flatten rule")
}

/// One nether/end ore of `ModBlocks` (8.0.15). The block, its configured
/// feature, its placed feature and its biome modifier all share the name in
/// our namespace.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Ore {
    /// The ore name (`nether_inferium_ore`, …).
    pub name: &'static str,
    /// The dimension whose biomes the ore's biome modifier targets.
    pub dimension: &'static str,
    /// The rock the ore feature replaces (`minecraft:netherrack` / `end_stone`).
    pub target: &'static str,
    /// The placed feature's `minecraft:count`.
    pub count: u32,
    /// The configured feature's vein `size`.
    pub size: u32,
}

/// `ModBlocks`' four ores, nether first then end, inferium before prosperity,
/// with the jar's own placed-feature `count` and vein `size`.
pub const ORES: [Ore; 4] = [
    Ore {
        name: "nether_inferium_ore",
        dimension: "minecraft:the_nether",
        target: "minecraft:netherrack",
        count: 16,
        size: 8,
    },
    Ore {
        name: "nether_prosperity_ore",
        dimension: "minecraft:the_nether",
        target: "minecraft:netherrack",
        count: 12,
        size: 8,
    },
    Ore {
        name: "end_inferium_ore",
        dimension: "minecraft:the_end",
        target: "minecraft:end_stone",
        count: 16,
        size: 8,
    },
    Ore {
        name: "end_prosperity_ore",
        dimension: "minecraft:the_end",
        target: "minecraft:end_stone",
        count: 12,
        size: 8,
    },
];

impl Ore {
    /// The four ores of `ModBlocks` (nether and end, inferium and prosperity).
    #[must_use]
    pub fn all() -> [Self; 4] {
        ORES
    }

    /// The ore named `name`, or `None` for any other name.
    #[must_use]
    pub fn by_name(name: &str) -> Option<Self> {
        ORES.iter().copied().find(|ore| ore.name == name)
    }

    /// The ore block's id.
    #[must_use]
    pub fn block(self) -> String {
        format!("mysticalagradditions:{}", self.name)
    }

    /// The configured (and placed) feature's id: the ore's own name.
    #[must_use]
    pub fn feature(self) -> String {
        format!("mysticalagradditions:{}", self.name)
    }

    /// The biome tag its biome modifier adds the feature to: the nether ores to
    /// `#minecraft:is_nether`, the end ores to `#minecraft:is_end`.
    #[must_use]
    pub fn biome_tag(self) -> &'static str {
        if self.dimension == "minecraft:the_nether" {
            "minecraft:is_nether"
        } else {
            "minecraft:is_end"
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_config_defaults_are_the_jars_common_values() {
        let config = ModConfig::default();
        assert_eq!(config.withering_soul_chance, 0.35);
        assert_eq!(config.dragon_scales_amount, 8);
        assert!(!config.fertilizable_tier6_crops);
        assert_eq!(config.essence_apple_duration, 180);
        assert!(config.generate_nether_prosperity_ore);
        assert!(config.generate_nether_inferium_ore);
        assert!(config.generate_end_prosperity_ore);
        assert!(config.generate_end_inferium_ore);
    }

    #[test]
    fn the_config_text_round_trips_to_the_defaults() {
        let text = ModConfig::default_text();
        for line in [
            "witheringSoulChance = 0.35",
            "dragonScalesAmount = 8",
            "fertilizableTier6Crops = false",
            "essenceAppleDuration = 180",
            "generateNetherProsperityOre = true",
            "generateNetherInferiumOre = true",
            "generateEndProsperityOre = true",
            "generateEndInferiumOre = true",
        ] {
            assert!(text.contains(line), "{line} is not in the written config");
        }
        assert_eq!(ModConfig::parse(text), ModConfig::default());
    }

    #[test]
    fn the_config_reads_each_key_and_clamps_out_of_range_values() {
        let config = ModConfig::parse(
            "# a comment\n[General]\n\twitheringSoulChance = 0.5\ndragonScalesAmount = 3\n\
             fertilizableTier6Crops = true\nessenceAppleDuration = 20\n[World]\n\
             generateNetherProsperityOre = false\ngenerateNetherInferiumOre = false\n\
             generateEndProsperityOre = false\ngenerateEndInferiumOre = false\n",
        );
        assert_eq!(config.withering_soul_chance, 0.5);
        assert_eq!(config.dragon_scales_amount, 3);
        assert!(config.fertilizable_tier6_crops);
        assert_eq!(config.essence_apple_duration, 20);
        assert!(!config.generate_nether_prosperity_ore);
        assert!(!config.generate_nether_inferium_ore);
        assert!(!config.generate_end_prosperity_ore);
        assert!(!config.generate_end_inferium_ore);
        // `defineInRange` clamps: chance 0..1, scales 0..64, duration 1..MAX.
        let clamped = ModConfig::parse(
            "witheringSoulChance = 2.0\ndragonScalesAmount = 100\nessenceAppleDuration = 0\n",
        );
        assert_eq!(clamped.withering_soul_chance, 1.0);
        assert_eq!(clamped.dragon_scales_amount, 64);
        assert_eq!(clamped.essence_apple_duration, 1);
    }

    #[test]
    fn a_malformed_or_unknown_key_keeps_its_default() {
        let config = ModConfig::parse(
            "witheringSoulChance = nope\nessenceAppleDuration = \"ten\"\ndragonScalesAmount = -1\n\
             unknownKey = 1\n# witheringSoulChance = 0.0\n",
        );
        assert_eq!(config, ModConfig::default());
    }

    #[test]
    fn an_apple_adds_the_configs_duration() {
        assert_eq!(
            ModConfig::default().apple_effect_ticks(),
            APPLE_EFFECT_TICKS
        );
        let short = ModConfig {
            essence_apple_duration: 10,
            ..ModConfig::default()
        };
        assert_eq!(short.apple_effect_ticks(), 200);
    }

    #[test]
    fn the_wither_roll_reads_the_configs_chance() {
        let lucky = ModConfig {
            withering_soul_chance: 0.6,
            ..ModConfig::default()
        };
        assert_eq!(
            mob_drops(WITHER, 0.5, MobLoot::Enabled, lucky).withering_souls,
            1
        );
        assert_eq!(
            mob_drops(WITHER, 0.5, MobLoot::Enabled, ModConfig::default()).withering_souls,
            0,
            "the jar's 0.35 chance misses at 0.5"
        );
    }

    #[test]
    fn the_dragon_stack_reads_the_configs_amount() {
        let three = ModConfig {
            dragon_scales_amount: 3,
            ..ModConfig::default()
        };
        assert_eq!(
            mob_drops(ENDER_DRAGON, 0.0, MobLoot::Enabled, three).dragon_scales,
            3
        );
        assert_eq!(
            mob_drops(ENDER_DRAGON, 0.0, MobLoot::Enabled, ModConfig::default()).dragon_scales,
            DRAGON_SCALES_AMOUNT
        );
    }

    #[test]
    fn a_young_tier_six_crop_drops_one_seed_and_no_essence() {
        for age in 0..MAX_AGE {
            assert_eq!(
                harvest(age),
                Harvest {
                    essence: 0,
                    seeds: 1
                },
                "age {age}"
            );
        }
    }

    #[test]
    fn a_ripe_tier_six_crop_drops_one_essence_and_one_seed() {
        assert_eq!(
            harvest(MAX_AGE),
            Harvest {
                essence: 1,
                seeds: 1
            }
        );
    }

    #[test]
    fn the_six_crops_are_the_jars_tier_six_set() {
        let names: Vec<&str> = CROPS.iter().map(|crop| crop.name).collect();
        assert_eq!(
            names,
            [
                "nether_star",
                "dragon_egg",
                "gaia_spirit",
                "awakened_draconium",
                "neutronium",
                "nitro_crystal"
            ]
        );
        for crop in CROPS {
            assert_eq!(
                crop.block,
                format!("mysticalagradditions:{}_crop", crop.name)
            );
            assert_eq!(
                crop.seeds,
                format!("mysticalagradditions:{}_seeds", crop.name)
            );
            assert_eq!(
                crop.essence,
                format!("mysticalagradditions:{}_essence", crop.name)
            );
            assert_eq!(
                crop.crux,
                format!("mysticalagradditions:{}_crux", crop.name)
            );
        }
    }

    #[test]
    fn a_crop_block_names_its_crop_and_other_blocks_do_not() {
        for crop in CROPS {
            assert_eq!(Crop::by_block(crop.block), Some(crop));
        }
        assert_eq!(Crop::by_block("mysticalagradditions:inferium_crop"), None);
        assert_eq!(Crop::by_block("minecraft:wheat"), None);
    }

    #[test]
    fn only_age_seven_is_ripe() {
        for age in 0..MAX_AGE {
            assert!(!is_ripe(age), "age {age}");
        }
        assert!(is_ripe(MAX_AGE));
    }

    #[test]
    fn growth_needs_the_matching_crux_two_blocks_below() {
        let nether_star = Crop::by_block("mysticalagradditions:nether_star_crop").unwrap();
        let dragon_egg = Crop::by_block("mysticalagradditions:dragon_egg_crop").unwrap();
        assert!(can_grow(
            nether_star,
            nether_star.crux,
            "minecraft:farmland",
            REQUIRES_EFFECTIVE_FARMLAND
        ));
        assert!(!can_grow(
            nether_star,
            "minecraft:dirt",
            "minecraft:farmland",
            REQUIRES_EFFECTIVE_FARMLAND
        ));
        // A crux of another tier-6 crop is not this crop's crux.
        assert!(!can_grow(
            nether_star,
            dragon_egg.crux,
            "minecraft:farmland",
            REQUIRES_EFFECTIVE_FARMLAND
        ));
    }

    #[test]
    fn growth_does_not_need_insanium_farmland_by_default() {
        let crop = Crop::by_block("mysticalagradditions:dragon_egg_crop").unwrap();
        assert!(can_grow(
            crop,
            crop.crux,
            "minecraft:farmland",
            REQUIRES_EFFECTIVE_FARMLAND
        ));
        assert!(can_grow(
            crop,
            crop.crux,
            FARMLAND,
            REQUIRES_EFFECTIVE_FARMLAND
        ));
    }

    #[test]
    fn growth_needs_insanium_farmland_when_the_parent_config_asks() {
        let crop = Crop::by_block("mysticalagradditions:gaia_spirit_crop").unwrap();
        assert!(!can_grow(crop, crop.crux, "minecraft:farmland", true));
        assert!(can_grow(crop, crop.crux, FARMLAND, true));
        // The farmland gate never overrides a missing crux.
        assert!(!can_grow(crop, "minecraft:stone", FARMLAND, true));
    }

    #[test]
    fn a_wither_leaves_one_soul_under_the_configured_chance() {
        for roll in [0.0, 0.1, 0.3499] {
            assert_eq!(
                mob_drops(WITHER, roll, MobLoot::Enabled, ModConfig::default()),
                MobDrops {
                    withering_souls: 1,
                    dragon_scales: 0
                },
                "roll {roll}"
            );
        }
    }

    #[test]
    fn a_wither_leaves_nothing_at_or_above_the_configured_chance() {
        // `Math.random() < chance` is strict, so a draw exactly at 0.35 is a miss.
        for roll in [WITHERING_SOUL_CHANCE, 0.5, 0.999] {
            assert_eq!(
                mob_drops(WITHER, roll, MobLoot::Enabled, ModConfig::default()),
                MobDrops::default(),
                "roll {roll}"
            );
        }
    }

    #[test]
    fn an_ender_dragon_leaves_eight_scales_whatever_the_roll() {
        for roll in [0.0, WITHERING_SOUL_CHANCE, 0.999] {
            assert_eq!(
                mob_drops(ENDER_DRAGON, roll, MobLoot::Enabled, ModConfig::default()),
                MobDrops {
                    withering_souls: 0,
                    dragon_scales: DRAGON_SCALES_AMOUNT
                },
                "roll {roll}"
            );
        }
        assert_eq!(
            DRAGON_SCALES_AMOUNT, 8,
            "the jar's dragonScalesAmount default"
        );
    }

    #[test]
    fn another_mob_leaves_none_of_our_drops() {
        for kind in [
            "minecraft:zombie",
            "minecraft:wither_skeleton",
            "minecraft:player",
            "minecraft:armor_stand",
        ] {
            assert_eq!(
                mob_drops(kind, 0.0, MobLoot::Enabled, ModConfig::default()),
                MobDrops::default(),
                "{kind} with a successful roll"
            );
        }
    }

    #[test]
    fn do_mob_loot_off_adds_nothing_to_any_mob() {
        for kind in [WITHER, ENDER_DRAGON] {
            assert_eq!(
                mob_drops(kind, 0.0, MobLoot::Disabled, ModConfig::default()),
                MobDrops::default(),
                "{kind} with the gamerule off"
            );
        }
    }

    #[test]
    fn the_drops_name_the_carried_items_and_the_jars_chance() {
        assert_eq!(WITHERING_SOUL, "mysticalagradditions:withering_soul");
        assert_eq!(DRAGON_SCALE, "mysticalagradditions:dragon_scale");
        assert_eq!(WITHER, "minecraft:wither");
        assert_eq!(ENDER_DRAGON, "minecraft:ender_dragon");
        assert_eq!(WITHERING_SOUL_CHANCE, 0.35, "witheringSoulChance default");
    }

    #[test]
    fn the_six_apples_are_the_jars_tiers_with_their_food_values() {
        let mut names = Vec::new();
        for tier in APPLE_TIERS {
            assert_eq!(AppleTier::by_name(tier.name), Some(tier), "{}", tier.name);
            names.push(tier.name);
        }
        let want = [
            "inferium",
            "prudentium",
            "tertium",
            "imperium",
            "supremium",
            "insanium",
        ];
        assert_eq!(names, want);
        assert_eq!(AppleTier::by_name("nether_star"), None);
        assert_eq!(AppleTier::by_name(""), None);
        let hunger: Vec<u32> = APPLE_TIERS.iter().map(|tier| tier.hunger).collect();
        assert_eq!(hunger, [6, 8, 10, 12, 16, 20]);
        let modifiers: Vec<f32> = APPLE_TIERS
            .iter()
            .map(|tier| tier.saturation_modifier)
            .collect();
        assert_eq!(modifiers, [0.3, 0.4, 0.5, 0.6, 0.7, 0.8]);
    }

    #[test]
    fn an_apples_saturation_is_its_food_properties() {
        // FoodProperties: saturation = nutrition * saturationModifier * 2.
        for (name, want) in [
            ("inferium", 6.0_f32 * 0.3 * 2.0),
            ("tertium", 10.0 * 0.5 * 2.0),
            ("insanium", 20.0 * 0.8 * 2.0),
        ] {
            let got = AppleTier::by_name(name).unwrap().saturation();
            assert!((got - want).abs() < 1e-4, "{name}: {got} != {want}");
        }
    }

    #[test]
    fn the_tiers_effects_are_cumulative_in_the_jars_order() {
        let expected = [
            vec![ABSORPTION],
            vec![ABSORPTION, SPEED],
            vec![ABSORPTION, SPEED, RESISTANCE],
            vec![ABSORPTION, SPEED, RESISTANCE, REGENERATION],
            vec![ABSORPTION, SPEED, RESISTANCE, REGENERATION, STRENGTH],
            vec![ABSORPTION, SPEED, RESISTANCE, REGENERATION, STRENGTH, HASTE],
        ];
        for (row, want) in APPLE_TIERS.iter().zip(expected) {
            let tier = AppleTier::by_name(row.name).unwrap();
            assert_eq!(tier.effects, want.as_slice(), "{}", tier.name);
        }
        assert_eq!(ABSORPTION, "minecraft:absorption");
        assert_eq!(SPEED, "minecraft:speed");
        assert_eq!(RESISTANCE, "minecraft:resistance");
        assert_eq!(REGENERATION, "minecraft:regeneration");
        assert_eq!(STRENGTH, "minecraft:strength");
        assert_eq!(HASTE, "minecraft:haste");
    }

    #[test]
    fn a_tier_grants_its_named_effects_at_level_two_and_others_not_at_all() {
        let inferium = AppleTier::by_name("inferium").unwrap();
        assert_eq!(
            inferium.amplifier_of(ABSORPTION),
            Some(APPLE_EFFECT_AMPLIFIER)
        );
        assert_eq!(inferium.amplifier_of(SPEED), None);
        assert_eq!(inferium.amplifier_of("minecraft:luck"), None);
        let insanium = AppleTier::by_name("insanium").unwrap();
        for (effect, want) in [
            (ABSORPTION, 1),
            (SPEED, 1),
            (RESISTANCE, 1),
            (REGENERATION, 1),
            (STRENGTH, 1),
            (HASTE, 1),
        ] {
            assert_eq!(insanium.amplifier_of(effect), Some(want), "{effect}");
        }
        assert_eq!(APPLE_EFFECT_AMPLIFIER, 1, "new MobEffectInstance(…, 1)");
    }

    #[test]
    fn eating_an_apple_stacks_its_duration_on_the_current_effect() {
        assert_eq!(
            stacked_duration(None, APPLE_EFFECT_TICKS),
            APPLE_EFFECT_TICKS
        );
        assert_eq!(
            stacked_duration(Some(0), APPLE_EFFECT_TICKS),
            APPLE_EFFECT_TICKS
        );
        assert_eq!(stacked_duration(Some(100), APPLE_EFFECT_TICKS), 3700);
        // The jar reads getDuration(), which is -1 for an infinite effect: the
        // apple turns it into 3599 finite ticks. Recorded, not corrected.
        assert_eq!(
            stacked_duration(Some(-1), APPLE_EFFECT_TICKS),
            APPLE_EFFECT_TICKS - 1
        );
        assert_eq!(APPLE_EFFECT_SECONDS, 180, "essenceAppleDuration default");
        assert_eq!(APPLE_EFFECT_TICKS, APPLE_EFFECT_SECONDS as i32 * 20);
        assert_eq!(APPLE_EFFECT_AMPLIFIER, 1, "level II");
    }

    #[test]
    fn the_absorption_grant_is_four_points_per_level() {
        // Level I is 4 points (2 hearts), level II 8 (4 hearts), level III 12.
        assert_eq!(absorption_grant(0), 4.0);
        assert_eq!(absorption_grant(1), 8.0);
        assert_eq!(absorption_grant(2), 12.0);
        assert_eq!(
            absorption_grant(APPLE_EFFECT_AMPLIFIER),
            8.0,
            "the apples apply absorption at II: 4 hearts"
        );
    }

    /// The six coal tiers, in `ModItems` declaration order.
    const COAL_NAMES: [&str; 6] = [
        "inferium",
        "prudentium",
        "tertium",
        "imperium",
        "supremium",
        "insanium",
    ];

    #[test]
    fn the_six_essence_coals_carry_the_jars_burn_times() {
        let items: Vec<i32> = COAL_NAMES
            .iter()
            .map(|name| EssenceCoal::by_name(name).expect(name).burn_time)
            .collect();
        // ModItems: 2400, 4800, 9600, 19200, 38400, 76800.
        assert_eq!(items, [2400, 4800, 9600, 19200, 38400, 76800]);
        let blocks: Vec<i32> = COAL_NAMES
            .iter()
            .map(|name| EssenceCoal::by_name(name).expect(name).block_burn_time())
            .collect();
        // ModBlocks: 21600, 43200, 86400, 172800, 345600, 691200, nine times each item.
        assert_eq!(blocks, [21600, 43200, 86400, 172800, 345600, 691200]);
        assert_eq!(EssenceCoal::by_name("coal"), None);
        assert_eq!(EssenceCoal::by_name(""), None);
    }

    /// The carried declarations are the product: each coal item must carry its
    /// tier's `minecraft:cooking_fuel`, and each coal block's item nine times it.
    /// A value dropped or renamed in `tools/carry_content.py` fails here, before
    /// the game.
    #[test]
    fn the_carried_coal_declarations_carry_the_runtime_burn_times() {
        let root = std::path::Path::new(env!("CARGO_MANIFEST_DIR"));
        for name in COAL_NAMES {
            let coal = EssenceCoal::by_name(name).expect(name);
            let item = std::fs::read_to_string(root.join(format!(
                "data/mysticalagradditions/horizon/item/{name}_coal.json"
            )))
            .unwrap_or_else(|e| panic!("{name}_coal item declaration: {e}"));
            assert!(
                item.contains(&format!("\"burn_time\": {}", coal.burn_time)),
                "{name}_coal: {item}"
            );
            assert!(
                item.contains("\"speed_multiplier\": 1.0"),
                "{name}_coal: {item}"
            );
            let block = std::fs::read_to_string(root.join(format!(
                "data/mysticalagradditions/horizon/block/{name}_coal_block.json"
            )))
            .unwrap_or_else(|e| panic!("{name}_coal_block declaration: {e}"));
            assert!(
                block.contains(&format!("\"burn_time\": {}", coal.block_burn_time())),
                "{name}_coal_block: {block}"
            );
        }
    }

    #[test]
    fn the_six_molten_fluids_are_the_jars_tiers_with_their_tints() {
        let fluids = MoltenFluid::all();
        let names: Vec<&str> = fluids.iter().map(|fluid| fluid.name).collect();
        assert_eq!(
            names,
            [
                "inferium",
                "prudentium",
                "tertium",
                "imperium",
                "supremium",
                "soulium"
            ]
        );
        // ModFluidTypes.getTintColor on the 1.21 branch (the 8.x line): 0xAARRGGBB.
        let tints: Vec<u32> = fluids.iter().map(|fluid| fluid.tint).collect();
        assert_eq!(
            tints,
            [
                0xFF74_8E00,
                0xFF00_8C23,
                0xFFB7_4900,
                0xFF00_7FDB,
                0xFFC4_0000,
                0xFF8C_563C
            ]
        );
        for fluid in fluids {
            assert_eq!(
                fluid.id(),
                format!("mysticalagradditions:molten_{}", fluid.name)
            );
            assert_eq!(
                fluid.flowing_id(),
                format!("mysticalagradditions:flowing_molten_{}", fluid.name)
            );
            assert_eq!(
                fluid.bucket(),
                format!("mysticalagradditions:molten_{}_bucket", fluid.name)
            );
        }
        assert_eq!(MoltenFluid::by_name("soulium"), Some(fluids[5]));
        assert_eq!(MoltenFluid::by_name("copper"), None);
        assert_eq!(MoltenFluid::by_name(""), None);
    }

    /// The carried declarations are the product: each molten fluid's file must
    /// keep its tint and the world rules its bucket depends on. A value
    /// dropped or renamed in `tools/carry_content.py` fails here, before the game.
    #[test]
    fn the_carried_fluid_declarations_carry_the_runtime_tints() {
        let root = std::path::Path::new(env!("CARGO_MANIFEST_DIR"));
        for fluid in MoltenFluid::all() {
            let path = format!(
                "data/mysticalagradditions/horizon/fluid/molten_{}.json",
                fluid.name
            );
            let text = match std::fs::read_to_string(root.join(&path)) {
                Ok(text) => text,
                Err(e) => panic!("{path}: {e}"),
            };
            assert!(
                text.contains(&format!("\"tint\": {}", fluid.tint)),
                "{path}: {text}"
            );
            assert!(
                text.contains(&format!("\"sprite\": \"{MOLTEN_STILL}\"")),
                "{path}: {text}"
            );
            // BaseFlowingFluid.Properties keeps FlowingFluid's defaults.
            assert!(text.contains("\"tick_delay\": 5"), "{path}: {text}");
            assert!(text.contains("\"drop_off\": 1"), "{path}: {text}");
            assert!(
                text.contains("\"slope_find_distance\": 4"),
                "{path}: {text}"
            );
            assert!(
                text.contains("\"source_conversion\": false"),
                "{path}: {text}"
            );
            assert!(text.contains("\"bucket\": true"), "{path}: {text}");
        }
    }

    #[test]
    fn the_six_paxels_are_the_jars_tiers_with_their_tool_stats() {
        // ModItemTier (the 1.21 branch, the 8.x line): uses, speed, attack
        // bonus, enchantment value. The ATM10 jar carries six paxels; the last
        // is awakened supremium, there is no insanium paxel in the artefact.
        let expected = [
            ("inferium", 2000, 9.0, 4.0, 12),
            ("prudentium", 2800, 11.0, 6.0, 14),
            ("tertium", 4000, 14.0, 9.0, 16),
            ("imperium", 6000, 19.0, 13.0, 18),
            ("supremium", 0, 25.0, 20.0, 20),
            ("awakened_supremium", 0, 30.0, 25.0, 22),
        ];
        for (name, uses, speed, bonus, enchantability) in expected {
            let tier = PaxelTier::by_name(name).expect(name);
            assert_eq!(tier.name, name);
            assert_eq!(tier.uses, uses, "{name}");
            assert_eq!(tier.speed, speed, "{name}");
            assert_eq!(tier.attack_damage(), 4.0 + bonus, "{name}");
            assert_eq!(tier.enchantability, enchantability, "{name}");
            assert_eq!(
                tier.max_damage(),
                (f64::from(uses) * 1.5) as u32,
                "{name}: BasePaxelItem's durability"
            );
            assert_eq!(paxel_id(name), format!("mysticalagradditions:{name}_paxel"));
        }
        assert_eq!(PaxelTier::by_name("insanium"), None);
        assert_eq!(PaxelTier::by_name(""), None);
    }

    /// The carried declarations are the product: each paxel item must carry its
    /// tier's tool rules, durability and enchantability. A value dropped or
    /// renamed in `tools/carry_content.py` fails here, before the game.
    #[test]
    fn the_carried_paxel_declarations_carry_the_runtime_stats() {
        let root = std::path::Path::new(env!("CARGO_MANIFEST_DIR"));
        for name in [
            "inferium",
            "prudentium",
            "tertium",
            "imperium",
            "supremium",
            "awakened_supremium",
        ] {
            let tier = PaxelTier::by_name(name).expect(name);
            let path = format!("data/mysticalagradditions/horizon/item/{name}_paxel.json");
            let text = match std::fs::read_to_string(root.join(&path)) {
                Ok(text) => text,
                Err(e) => panic!("{path}: {e}"),
            };
            for tag in [
                "#minecraft:mineable/pickaxe",
                "#minecraft:mineable/axe",
                "#minecraft:mineable/shovel",
            ] {
                assert!(text.contains(tag), "{path}: {text}");
            }
            assert!(
                text.contains(&format!("\"speed\": {:.1}", tier.speed)),
                "{path}: {text}"
            );
            assert!(text.contains("\"damage_per_block\": 1"), "{path}: {text}");
            assert!(
                text.contains(&format!("\"value\": {}", tier.enchantability)),
                "{path}: {text}"
            );
            assert!(
                text.contains(&format!("\"amount\": {:.1}", tier.attack_damage())),
                "{path}: {text}"
            );
            assert!(
                text.contains(&format!("\"amount\": {PAXEL_ATTACK_SPEED}")),
                "{path}: {text}"
            );
            if tier.uses == 0 {
                // The pin's content validator refuses `minecraft:unbreakable`
                // (no vanilla item carries it), so an unbreakable paxel simply
                // has no damage capacity and can never wear.
                assert!(!text.contains("minecraft:unbreakable"), "{path}: {text}");
                assert!(!text.contains("minecraft:max_damage"), "{path}: {text}");
            } else {
                assert!(
                    text.contains(&format!("\"minecraft:max_damage\": {}", tier.max_damage())),
                    "{path}: {text}"
                );
                assert!(text.contains("\"minecraft:damage\": 0"), "{path}: {text}");
            }
        }
    }

    /// The paxel is also an axe: its `useOn` strips a log before the shovel
    /// flattens. The pin's `minecraft:block_transformer` names one transformer
    /// per item, so every paxel must carry exactly the axe one; a component
    /// dropped or renamed in `tools/carry_content.py` fails here, before the
    /// game.
    #[test]
    fn the_six_paxels_carry_the_axe_block_transformer() {
        let root = std::path::Path::new(env!("CARGO_MANIFEST_DIR"));
        for name in [
            "inferium",
            "prudentium",
            "tertium",
            "imperium",
            "supremium",
            "awakened_supremium",
        ] {
            let path = format!("data/mysticalagradditions/horizon/item/{name}_paxel.json");
            let text = match std::fs::read_to_string(root.join(&path)) {
                Ok(text) => text,
                Err(e) => panic!("{path}: {e}"),
            };
            assert!(
                text.contains("\"minecraft:block_transformer\": \"minecraft:axe\""),
                "{path}: {text}"
            );
            assert_eq!(
                text.matches("minecraft:block_transformer").count(),
                1,
                "{path}: the pin's component names one transformer per item"
            );
            assert_eq!(PAXEL_BLOCK_TRANSFORMER, "minecraft:axe", "{path}");
        }
    }

    /// The shovel's flatten rule is vanilla's `block_transformer/shovel.json`: a block
    /// in `#minecraft:turns_into_dirt_path` with air above, clicked on any face but the
    /// bottom. Each of the four conditions is asserted against the three it is not.
    #[test]
    fn a_shovel_flattens_only_tagged_blocks_with_air_above_and_not_the_bottom_face() {
        let up = [0, 1, 0];
        let path = Some("minecraft:dirt_path");
        assert_eq!(flatten_target(Some(true), Some(true), up), path);
        // The tag decides: stone is not in it.
        assert_eq!(flatten_target(Some(false), Some(true), up), None);
        // The block above must be air (grass under stone stays grass).
        assert_eq!(flatten_target(Some(true), Some(false), up), None);
        // `disallowed_faces: ["down"]`.
        assert_eq!(flatten_target(Some(true), Some(true), [0, -1, 0]), None);
        // A side face is allowed, as in vanilla.
        assert_eq!(flatten_target(Some(true), Some(true), [0, 0, -1]), path);
        // An unreadable tag (an unloaded block) never flattens.
        assert_eq!(flatten_target(None, Some(true), up), None);
        assert_eq!(flatten_target(Some(true), None, up), None);
        // The constants are the pin's data names, not invented ones.
        assert_eq!(TURNS_INTO_DIRT_PATH_TAG, "minecraft:turns_into_dirt_path");
        assert_eq!(AIR_TAG, "minecraft:air");
        assert_eq!(DIRT_PATH, "minecraft:dirt_path");
        assert_eq!(FLATTEN_SOUND, "minecraft:item.shovel.flatten");
        assert_eq!(DISALLOWED_FACE, [0, -1, 0]);
    }

    /// The jar's four ores: name, dimension, target rock, placed count and
    /// vein size (read from the jar's own files at the gate).
    #[test]
    fn the_four_ores_are_the_jars_nether_and_end_variants() {
        let expected = [
            (
                "nether_inferium_ore",
                "minecraft:the_nether",
                "minecraft:netherrack",
                16,
                8,
            ),
            (
                "nether_prosperity_ore",
                "minecraft:the_nether",
                "minecraft:netherrack",
                12,
                8,
            ),
            (
                "end_inferium_ore",
                "minecraft:the_end",
                "minecraft:end_stone",
                16,
                8,
            ),
            (
                "end_prosperity_ore",
                "minecraft:the_end",
                "minecraft:end_stone",
                12,
                8,
            ),
        ];
        assert_eq!(Ore::all().len(), expected.len());
        for (name, dimension, target, count, size) in expected {
            let ore = Ore::by_name(name).expect(name);
            assert_eq!(ore.name, name);
            assert_eq!(ore.dimension, dimension, "{name}");
            assert_eq!(ore.target, target, "{name}");
            assert_eq!(ore.count, count, "{name}");
            assert_eq!(ore.size, size, "{name}");
            assert_eq!(ore.block(), format!("mysticalagradditions:{name}"));
            assert_eq!(ore.feature(), format!("mysticalagradditions:{name}"));
            assert_eq!(
                ore.biome_tag(),
                if dimension == "minecraft:the_nether" {
                    "minecraft:is_nether"
                } else {
                    "minecraft:is_end"
                },
                "{name}"
            );
        }
        assert_eq!(Ore::by_name("inferium_ore"), None);
        assert_eq!(Ore::by_name(""), None);
    }

    /// The carried files are the product: each ore's feature, placed feature,
    /// biome modifier and block declaration must carry the runtime table's
    /// values in 26.3's dialect. A value dropped or renamed in
    /// `tools/carry_content.py` fails here, before the game.
    #[test]
    fn the_carried_ore_files_carry_the_runtime_table() {
        let root = std::path::Path::new(env!("CARGO_MANIFEST_DIR"));
        let read = |path: &str| -> String {
            match std::fs::read_to_string(root.join(path)) {
                Ok(text) => text,
                Err(e) => panic!("{path}: {e}"),
            }
        };
        for ore in Ore::all() {
            let block = ore.block();
            let feature = ore.feature();
            let path = format!(
                "data/mysticalagradditions/worldgen/feature/{}.json",
                ore.name
            );
            let text = read(&path);
            assert!(
                text.contains("\"type\": \"minecraft:ore\""),
                "{path}: {text}"
            );
            assert!(
                text.contains(&format!("\"size\": {}", ore.size)),
                "{path}: {text}"
            );
            assert!(
                text.contains(&format!("\"state\": \"{block}\"")),
                "{path}: {text}"
            );
            assert!(
                text.contains(&format!("\"block\": \"{}\"", ore.target)),
                "{path}: {text}"
            );
            // 1.21.1 wraps the config and writes the state as {"Name": …}; the
            // 26.3 decoder reads the flattened form above and refuses the old one.
            assert!(!text.contains("\"config\""), "{path}: {text}");
            assert!(!text.contains("\"Name\""), "{path}: {text}");

            let path = format!(
                "data/mysticalagradditions/worldgen/placed_feature/{}.json",
                ore.name
            );
            let text = read(&path);
            assert!(
                text.contains(&format!("\"feature\": \"{feature}\"")),
                "{path}: {text}"
            );
            assert!(
                text.contains(&format!("\"count\": {}", ore.count)),
                "{path}: {text}"
            );
            assert!(
                text.contains("\"type\": \"minecraft:height_range\""),
                "{path}: {text}"
            );
            assert!(text.contains("\"absolute\": 10"), "{path}: {text}");
            assert!(text.contains("\"absolute\": 100"), "{path}: {text}");
            assert!(
                text.contains("\"type\": \"minecraft:biome\""),
                "{path}: {text}"
            );

            let path = format!(
                "data/mysticalagradditions/neoforge/biome_modifier/{}.json",
                ore.name
            );
            let text = read(&path);
            assert!(
                text.contains("\"type\": \"neoforge:add_features\""),
                "{path}: {text}"
            );
            assert!(
                text.contains(&format!("\"features\": \"{feature}\"")),
                "{path}: {text}"
            );
            assert!(
                text.contains("\"step\": \"underground_ores\""),
                "{path}: {text}"
            );
            assert!(
                text.contains(&format!("\"biomes\": \"#{}\"", ore.biome_tag())),
                "{path}: {text}"
            );

            let path = format!("data/mysticalagradditions/horizon/block/{}.json", ore.name);
            let text = read(&path);
            assert!(
                text.contains("\"template\": \"minecraft:nether_quartz_ore\""),
                "{path}: {text}"
            );
            assert!(text.contains("\"hardness\": 3.0"), "{path}: {text}");
            assert!(
                text.contains("\"explosion_resistance\": 3.0"),
                "{path}: {text}"
            );
            assert!(
                text.contains("\"sounds\": \"minecraft:stone\""),
                "{path}: {text}"
            );
            assert!(text.contains("\"requires_tool\": true"), "{path}: {text}");
        }
    }

    /// The carried creative tab is the product: it is the jar's one tab
    /// (`ModCreativeModeTabs.CREATIVE_TAB`: the `itemGroup.mysticalagradditions`
    /// title, the insanium-essence icon), and it names every item this package
    /// registers exactly once. An item dropped from `tools/carry_content.py`,
    /// or a tab entry naming an unregistered id, fails here before the game.
    #[test]
    fn the_creative_tab_names_every_carried_item() {
        use std::collections::BTreeSet;
        let root = std::path::Path::new(env!("CARGO_MANIFEST_DIR"));
        let path = "data/mysticalagradditions/horizon/creative_tab/creative_tab.json";
        let text = match std::fs::read_to_string(root.join(path)) {
            Ok(text) => text,
            Err(e) => panic!("{path}: {e}"),
        };
        assert!(
            text.contains("\"title\": \"Mystical Agradditions\""),
            "{path}: {text}"
        );
        assert!(
            text.contains("\"icon\": \"mysticalagradditions:insanium_essence\""),
            "{path}: {text}"
        );
        let horizon = root.join("data/mysticalagradditions/horizon");
        let stems = |dir: &str| -> Vec<String> {
            std::fs::read_dir(horizon.join(dir))
                .unwrap_or_else(|e| panic!("{dir}: {e}"))
                .map(|entry| {
                    let name = entry.unwrap().file_name().into_string().unwrap();
                    name.trim_end_matches(".json").to_owned()
                })
                .collect()
        };
        let read = |dir: &str, stem: &str| -> String {
            std::fs::read_to_string(horizon.join(dir).join(format!("{stem}.json")))
                .unwrap_or_else(|e| panic!("{dir}/{stem}.json: {e}"))
        };
        let mut registered: BTreeSet<String> = BTreeSet::new();
        for stem in stems("item") {
            registered.insert(format!("mysticalagradditions:{stem}"));
        }
        for stem in stems("block") {
            // `item` defaults to true; a crop declares false (its seeds are the item).
            if !read("block", &stem).contains("\"item\": false") {
                registered.insert(format!("mysticalagradditions:{stem}"));
            }
        }
        for stem in stems("fluid") {
            // A world fluid has a `<id>_bucket` item unless it declares `bucket: false`.
            if !read("fluid", &stem).contains("\"bucket\": false") {
                registered.insert(format!("mysticalagradditions:{stem}_bucket"));
            }
        }
        let items = text
            .split_once("\"items\": [")
            .map(|(_, rest)| rest.split_once(']').unwrap().0)
            .unwrap_or_else(|| panic!("{path}: no items array: {text}"));
        let named: Vec<&str> = items.split('"').skip(1).step_by(2).collect();
        let listed: BTreeSet<String> = named.iter().map(|id| (*id).to_owned()).collect();
        assert_eq!(named.len(), listed.len(), "{path}: an item is listed twice");
        assert_eq!(
            listed, registered,
            "{path}: the tab must name every registered item"
        );
    }

    #[test]
    fn the_infused_farmland_carries_tier_sixs_colour() {
        assert_eq!(
            block_tint(FARMLAND),
            Some(0x40_00_5E),
            "InfusedFarmlandBlock.getColor is CropTier.SIX's colour"
        );
    }

    #[test]
    fn the_six_crops_carry_no_flower_tint() {
        for crop in CROPS {
            assert_eq!(
                block_tint(crop.block),
                None,
                "{}: Crop.getFlowerColor is 0, so nothing tints it",
                crop.block
            );
        }
        assert_eq!(block_tint("minecraft:farmland"), None);
    }

    #[test]
    fn the_farmland_item_carries_tier_sixs_colour() {
        // `IColored.ItemBlockColors` asks the block; the item tint needs an
        // opaque alpha where the block tint carries the bare RGB.
        assert_eq!(item_tint(FARMLAND_ITEM_TINT, FARMLAND), Some(0xFF40_005E));
        assert_eq!(item_tint(FARMLAND_ITEM_TINT, "minecraft:farmland"), None);
        assert_eq!(item_tint(FARMLAND_ITEM_TINT, CROPS[0].block), None);
        assert_eq!(item_tint("mysticalagradditions:unknown", FARMLAND), None);
    }

    #[test]
    fn the_six_molten_buckets_carry_their_fluids_tints() {
        for fluid in MoltenFluid::all() {
            let got = item_tint(MOLTEN_BUCKET_TINT, &fluid.bucket());
            assert_eq!(got, Some(fluid.tint), "{}", fluid.bucket());
        }
        let inferium = MoltenFluid::all()[0];
        assert_eq!(item_tint(MOLTEN_BUCKET_TINT, &inferium.id()), None);
        assert_eq!(
            item_tint(MOLTEN_BUCKET_TINT, "minecraft:water_bucket"),
            None
        );
        assert_eq!(item_tint(MOLTEN_BUCKET_TINT, "minecraft:bucket"), None);
    }

    /// The carried item definitions are the product: each one must name its
    /// runtime tint source (a rename in `tools/carry_content.py` fails here),
    /// and the bucket icons must come from the two shared layers.
    #[test]
    fn the_carried_item_models_name_the_runtime_tint_sources() {
        let root = std::path::Path::new(env!("CARGO_MANIFEST_DIR"));
        let read = |path: &str| {
            std::fs::read_to_string(root.join(path)).unwrap_or_else(|e| panic!("{path}: {e}"))
        };
        let farmland = read("assets/mysticalagradditions/items/insanium_farmland.json");
        let wanted = format!("\"type\": \"{FARMLAND_ITEM_TINT}\"");
        assert!(farmland.contains(&wanted), "{farmland}");
        for fluid in MoltenFluid::all() {
            let id = fluid.bucket();
            let name = id
                .strip_prefix("mysticalagradditions:")
                .expect("our namespace");
            let text = read(&format!("assets/mysticalagradditions/items/{name}.json"));
            let wanted = format!("\"type\": \"{MOLTEN_BUCKET_TINT}\"");
            assert!(text.contains(&wanted), "{name}: {text}");
        }
        let textures = root.join("assets/mysticalagradditions/textures/item");
        for texture in ["molten_bucket.png", "molten_bucket_fluid.png"] {
            assert!(textures.join(texture).is_file(), "missing shared {texture}");
        }
    }
}
