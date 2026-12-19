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
/// A Wither leaves one `withering_soul` when `roll` is under
/// [`WITHERING_SOUL_CHANCE`]; an Ender Dragon leaves [`DRAGON_SCALES_AMOUNT`]
/// `dragon_scale` with no roll at all; every other kind, and a disabled
/// `do_mob_loot`, adds nothing.
#[must_use]
pub fn mob_drops(kind: &str, roll: f64, loot: MobLoot) -> MobDrops {
    if loot == MobLoot::Disabled {
        return MobDrops::default();
    }
    MobDrops {
        withering_souls: u32::from(kind == WITHER && roll < WITHERING_SOUL_CHANCE),
        dragon_scales: if kind == ENDER_DRAGON {
            DRAGON_SCALES_AMOUNT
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
}

/// `EssenceAppleTier.addPotionEffect`'s new duration in ticks: the effect's
/// current ticks plus one apple's, or one apple's when the entity has it not.
#[must_use]
pub fn stacked_duration(current: Option<i32>) -> i32 {
    current.unwrap_or_default() + APPLE_EFFECT_TICKS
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

#[cfg(test)]
mod tests {
    use super::*;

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
                mob_drops(WITHER, roll, MobLoot::Enabled),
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
                mob_drops(WITHER, roll, MobLoot::Enabled),
                MobDrops::default(),
                "roll {roll}"
            );
        }
    }

    #[test]
    fn an_ender_dragon_leaves_eight_scales_whatever_the_roll() {
        for roll in [0.0, WITHERING_SOUL_CHANCE, 0.999] {
            assert_eq!(
                mob_drops(ENDER_DRAGON, roll, MobLoot::Enabled),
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
                mob_drops(kind, 0.0, MobLoot::Enabled),
                MobDrops::default(),
                "{kind} with a successful roll"
            );
        }
    }

    #[test]
    fn do_mob_loot_off_adds_nothing_to_any_mob() {
        for kind in [WITHER, ENDER_DRAGON] {
            assert_eq!(
                mob_drops(kind, 0.0, MobLoot::Disabled),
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
    fn eating_an_apple_stacks_its_duration_on_the_current_effect() {
        assert_eq!(stacked_duration(None), APPLE_EFFECT_TICKS);
        assert_eq!(stacked_duration(Some(0)), APPLE_EFFECT_TICKS);
        assert_eq!(stacked_duration(Some(100)), 3700);
        // The jar reads getDuration(), which is -1 for an infinite effect: the
        // apple turns it into 3599 finite ticks. Recorded, not corrected.
        assert_eq!(stacked_duration(Some(-1)), APPLE_EFFECT_TICKS - 1);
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
}
