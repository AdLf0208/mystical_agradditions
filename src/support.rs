//! The game glue: the tier-6 crops' Part, the paxel's shovel Part and the loot/mob-drop hooks.
//!
//! Every decision here is [`crate::runtime`]'s; this module only reads the state and the
//! blocks around it through the level, and turns the result into a `Flow`, an `Option<bool>`
//! or a list of stacks. Each Part is attached to the objects it answers for alone (the six
//! crop blocks, the six paxel items), so the game asks it only about this mod's own ids.

use std::sync::{Arc, OnceLock, RwLock};

use mod_api::{
    self, ActiveEffect, BlockKey, BlockMetadata, BlockPart, BlockPos, BlockState, BlockTintSource,
    BlockUpdateFlags, ClientHost, ConfigFile, ConsumeEffectEvent, EffectKey, EntityRef,
    EquipmentSlot, Flow, GameRuleReadError, GameRuleValue, Hand, Host, HostBlockStates, HostSide,
    InteractionResult, IsBonemealSuccessEvent, IsValidBonemealTargetEvent, ItemDrop, ItemKey,
    ItemPart, ItemStack, ItemTintSourceEvent, LevelHost, LevelRandomHost, LevelSide,
    LevelWriteHost, LivingDropsEvent, LivingRef, LootDropsEvent, RandomSource, RandomTickEvent,
    RegisterBlockTintSourcesEvent, RegisterItemTintSourcesEvent, Registrar, ServerHost,
    SoundSource, Tag, TintLayer, UseOnEvent,
};

use crate::runtime::{self, Crop};

/// The state property a crop's age is read from (vanilla `CropBlock.AGE`).
const AGE: &str = "age";

/// The live common config, starting from the jar's defaults.
static CONFIG: RwLock<runtime::ModConfig> = RwLock::new(runtime::JAR_DEFAULTS);

/// The live config; the jar's defaults if the lock is poisoned.
fn config() -> runtime::ModConfig {
    match CONFIG.read() {
        Ok(config) => *config,
        Err(_) => runtime::JAR_DEFAULTS,
    }
}

/// The config for a file the game loaded, when the file is this mod's own:
/// every mod hears every config, and only ours is ours to read.
fn config_from(mod_id: &str, text: &str) -> Option<runtime::ModConfig> {
    (mod_id == runtime::MOD_ID).then(|| runtime::ModConfig::parse(text))
}

/// Read a config the game loaded or reloaded into the live table.
pub(super) fn read_config(file: &ConfigFile) {
    let Some(parsed) = config_from(&file.mod_id, &file.text) else {
        return;
    };
    if let Ok(mut current) = CONFIG.write() {
        *current = parsed;
    }
}

/// One crop of the table with the keys the game knows it by.
#[derive(Clone, Copy)]
struct Entry {
    crop: Crop,
    block: BlockKey,
    essence: ItemKey,
    seeds: ItemKey,
}

/// The six crops, resolved once at registration and indexed like `runtime::CROPS`.
static ENTRIES: OnceLock<[Entry; runtime::CROPS.len()]> = OnceLock::new();

/// Resolve the content's ids and attach the growth Part to every crop block.
///
/// All six blocks and twenty-four items are declared by this same package, and a requested
/// key is checked after all declarations, so a missing one refuses the mod at load instead of
/// failing silently at the first random tick.
pub(super) fn register(r: &mut dyn Registrar) {
    let entries: [Entry; runtime::CROPS.len()] = std::array::from_fn(|index| {
        let crop = runtime::CROPS[index];
        let block = r.block_key(crop.block);
        let essence = r.item_key(crop.essence);
        let seeds = r.item_key(crop.seeds);
        Entry {
            crop,
            block,
            essence,
            seeds,
        }
    });
    for entry in entries {
        r.block_part(entry.block, CropPart);
    }
    // The paxel's shovel half: the six paxel items carry one item Part each (the
    // pin's `minecraft:block_transformer` names one transformer per item, and it is
    // the axe, so the shovel's flatten is answered here).
    for tier in runtime::PAXEL_TIERS {
        let id = runtime::paxel_id(tier.name);
        let key = r.item_key(&id);
        r.item_part(key, PaxelPart);
    }
    let withering_soul = r.item_key(runtime::WITHERING_SOUL);
    let dragon_scale = r.item_key(runtime::DRAGON_SCALE);
    let effects = effect_keys(r);
    let _ = ENTRIES.set(entries);
    let _ = MOB_KEYS.set(MobKeys {
        withering_soul,
        dragon_scale,
    });
    let _ = EFFECT_KEYS.set(effects);
}

/// The consume-effect kind the six apple items name in their
/// `on_consume_effects`; our namespace, so the loader keeps the entry for the hook.
const APPLE_KIND: &str = "mysticalagradditions:essence_apple";

/// `client/handler/ColorHandler.onBlockColors` (8.0.15): the block tint sources,
/// which are the infused farmland's one layer. `IColored.BlockColors` asks the
/// block for its colour, and `InfusedFarmlandBlock.getColor` is its tier's.
pub(super) fn register_tints(event: &mut RegisterBlockTintSourcesEvent<'_>) {
    let Some(color) = runtime::block_tint(runtime::FARMLAND) else {
        return;
    };
    event.sources.register(
        vec![TintLayer::Source(Arc::new(FarmlandTint(color)))],
        vec![runtime::FARMLAND.to_owned()],
    );
}

/// The infused farmland's tint source: `IColored.BlockColors`' answer is the
/// block's colour, the same for every state and every tint index.
struct FarmlandTint(u32);

impl BlockTintSource for FarmlandTint {
    fn color(&self, _state: &BlockState, _metadata: &dyn BlockMetadata) -> u32 {
        self.0
    }
}

/// `client/handler/ColorHandler.onItemColors` (8.0.15): the two item tint
/// sources, the farmland item's and the molten buckets'. The source reads the
/// stack's item id when it is asked, so nothing is resolved at registration.
pub(super) fn register_item_tints(event: &mut RegisterItemTintSourcesEvent<'_>) {
    for source in [runtime::FARMLAND_ITEM_TINT, runtime::MOLTEN_BUCKET_TINT] {
        if !event.sources.iter().any(|added| added.as_str() == source) {
            event.sources.push(source.to_owned());
        }
    }
}

/// One of the two sources was asked for a stack: its item id decides the
/// colour. A source that is not ours, or an item we do not colour, is left
/// alone (the entry draws white).
pub(super) fn on_item_tint_source(host: &dyn ClientHost, event: &mut ItemTintSourceEvent<'_>) {
    let item = event.stack.item().id(host);
    let Some(color) = runtime::item_tint(event.source, &item) else {
        return;
    };
    event.color = color;
}

/// The six effect keys the apple tiers name, resolved once at registration.
#[derive(Clone, Copy)]
struct EffectKeys {
    absorption: EffectKey,
    speed: EffectKey,
    resistance: EffectKey,
    regeneration: EffectKey,
    strength: EffectKey,
    haste: EffectKey,
}

/// The apple tiers' effect keys.
static EFFECT_KEYS: OnceLock<EffectKeys> = OnceLock::new();

/// Request the six effects the apple tiers name.
fn effect_keys(r: &mut dyn Registrar) -> EffectKeys {
    EffectKeys {
        absorption: r.effect_key(runtime::ABSORPTION),
        speed: r.effect_key(runtime::SPEED),
        resistance: r.effect_key(runtime::RESISTANCE),
        regeneration: r.effect_key(runtime::REGENERATION),
        strength: r.effect_key(runtime::STRENGTH),
        haste: r.effect_key(runtime::HASTE),
    }
}

/// The resolved key for one of [`runtime`]'s effect ids, or `None` for another id.
fn key_for(keys: &EffectKeys, id: &str) -> Option<EffectKey> {
    match id {
        "minecraft:absorption" => Some(keys.absorption),
        "minecraft:speed" => Some(keys.speed),
        "minecraft:resistance" => Some(keys.resistance),
        "minecraft:regeneration" => Some(keys.regeneration),
        "minecraft:strength" => Some(keys.strength),
        "minecraft:haste" => Some(keys.haste),
        _ => None,
    }
}

/// The `tier` field of an apple's consume-effect payload, or `None` when the
/// payload carries no readable one.
fn tier_in(data: &Tag) -> Option<String> {
    match data.get("tier") {
        Some(Tag::String(name)) => name.to_string().ok(),
        _ => None,
    }
}

/// `EssenceAppleItem.finishUsingItem` → `EssenceAppleTier.onFoodEaten`: apply the
/// eaten apple's tier effects, each at level II for its own duration plus the
/// duration the player already had.
pub(super) fn on_consume_effect(host: &mut dyn ServerHost, event: &mut ConsumeEffectEvent<'_>) {
    if event.kind != APPLE_KIND {
        return;
    }
    let Some(tier) = tier_in(event.data).and_then(|name| runtime::AppleTier::by_name(&name)) else {
        return;
    };
    let Some(keys) = EFFECT_KEYS.get() else {
        return;
    };
    let Some(player) = host.players().acting_player() else {
        return;
    };
    let living = LivingRef::new(player.entity());
    for &id in tier.effects {
        let Some(key) = key_for(keys, id) else {
            continue;
        };
        let Some(amplifier) = tier.amplifier_of(id) else {
            continue;
        };
        let current = living.effect(&*host, key).map(|effect| effect.duration);
        let duration = runtime::stacked_duration(current, config().apple_effect_ticks());
        let effect = ActiveEffect::new(key, duration, amplifier, false, true, true);
        living.add_effect(host, &effect);
        if id == runtime::ABSORPTION {
            grant_absorption(host, living, key);
        }
    }
}

/// `AbsorptionMobEffect`: the status alone draws no hearts, so the apple's
/// absorption effect grants `4 * (amplifier + 1)` points, as vanilla's
/// `onEffectAdded` does; `set_absorption` cuts it to the effect's own
/// `max_absorption` modifier. The stored instance's amplifier is read back
/// because `MobEffectInstance.update` keeps a stronger effect already present.
fn grant_absorption(host: &mut dyn ServerHost, living: LivingRef, key: EffectKey) {
    let amplifier = living
        .effect(&*host, key)
        .map_or(runtime::APPLE_EFFECT_AMPLIFIER, |effect| effect.amplifier);
    let current = living.absorption(&*host).unwrap_or(0.0);
    let grant = runtime::absorption_grant(amplifier);
    let _ = living.set_absorption(host, current.max(grant));
}

/// The table entry whose block is `state`, or `None` for a block that is not a tier-6 crop.
fn entry_for(state: BlockState) -> Option<Entry> {
    let block = state.block();
    ENTRIES
        .get()?
        .iter()
        .copied()
        .find(|entry| entry.block == block)
}

/// `MysticalCropBlock.canGrow` and the two bone-meal answers, attached to every crop.
struct CropPart;

#[mod_api::horizon_part]
impl BlockPart for CropPart {
    /// `MinecraftCropBlock.randomTick`'s gate: the wheat template's own tick only runs while
    /// the crop's crux stands two blocks below it. `Flow::Cancel` sets the hook's `handled`,
    /// so a gated crop holds its age as upstream's `canGrow` branch does.
    fn random_tick(&self, level: &mut dyn LevelWriteHost, event: &mut RandomTickEvent) -> Flow {
        let Some(entry) = entry_for(event.state) else {
            return Flow::Continue;
        };
        let BlockPos { x, y, z } = event.pos;
        if may_grow(level, entry.crop, [x, y, z]) {
            Flow::Continue
        } else {
            Flow::Cancel
        }
    }

    /// `MysticalCropBlock.isValidBonemealTarget`: `canGrow && !isMaxAge`. Without the crux the
    /// meal is not even a target, so it is not spent; a ripe crop refuses it and keeps it.
    fn is_valid_bonemeal_target(
        &self,
        level: LevelSide<'_>,
        event: &mut IsValidBonemealTargetEvent,
    ) -> Option<bool> {
        let entry = entry_for(event.state)?;
        let level: &dyn LevelHost = match level {
            LevelSide::Server(level) | LevelSide::Client(level) => level,
        };
        let age = age_of(level, event.state)?;
        let BlockPos { x, y, z } = event.pos;
        Some(!runtime::is_ripe(age) && may_grow(level, entry.crop, [x, y, z]))
    }

    /// `MysticalCropBlock.isBonemealSuccess` is always false: a meal spent on a target crop
    /// never advances it.
    fn is_bonemeal_success(
        &self,
        _level: &mut dyn LevelRandomHost,
        event: &mut IsBonemealSuccessEvent,
    ) {
        event.success = false;
    }
}

/// `MysticalCropBlock.canGrow` for the crop at `pos`: the crux two blocks below, plus the
/// tier's farmland when the parent's `requiresEffectiveFarmland` asks for it.
///
/// An unloaded or out-of-height read answers air, which is no crop's crux, so a crop over an
/// unloaded column simply does not grow.
fn may_grow(level: &dyn LevelHost, crop: Crop, [x, y, z]: [i32; 3]) -> bool {
    let below_two = block_name(level, [x, y - 2, z]);
    let below = block_name(level, [x, y - 1, z]);
    runtime::can_grow(
        crop,
        &below_two,
        &below,
        runtime::REQUIRES_EFFECTIVE_FARMLAND,
    )
}

/// The block at `pos` as a registry name; an unreadable state is the empty string, which no
/// crop's crux or farmland matches.
fn block_name(level: &dyn LevelHost, pos: [i32; 3]) -> String {
    level
        .block_state(pos)
        .and_then(|state| level.state_block(state))
        .unwrap_or_default()
        .to_owned()
}

/// The `age` of the crop `state` carries, read from the level's serialized state.
fn age_of(level: &dyn LevelHost, state: BlockState) -> Option<u8> {
    age_in(&level.state_string(state)?)
}

/// The `age` in a serialized state (`mysticalagradditions:nether_star_crop[age=3]`), or `None`
/// for another block or a state without one.
fn age_in(text: &str) -> Option<u8> {
    let (name, properties) = text.split_once('[')?;
    if !runtime::CROPS.iter().any(|crop| crop.block == name) {
        return None;
    }
    properties
        .strip_suffix(']')?
        .split(',')
        .find_map(|entry| entry.strip_prefix(AGE)?.strip_prefix('='))
        .and_then(|age| age.parse().ok())
}

/// `MysticalCropBlock.getDrops` for a broken crop: replace the rolled list with the jar's own
/// essence and seeds. Tier 6's counts are deterministic (`CropTier.SIX` turns the secondary
/// seed drop off), so nothing is drawn from the level's random stream.
pub(super) fn on_loot_drops(host: &mut dyn ServerHost, event: &mut LootDropsEvent<'_>) {
    let Some((_, state)) = event.context.block else {
        return;
    };
    let Some(entry) = entry_for(state) else {
        return;
    };
    let Some(age) = age_of_state(host, state) else {
        return;
    };
    let harvest = runtime::harvest(age);

    let drops = &mut *event.drops;
    drops.clear();
    push(drops, entry.essence, harvest.essence);
    push(drops, entry.seeds, harvest.seeds);
}

/// Push `count` of `item` when the tier drops any.
fn push(drops: &mut Vec<ItemStack>, item: ItemKey, count: u32) {
    if count == 0 {
        return;
    }
    if let Some(stack) = ItemStack::new(item, count) {
        drops.push(stack);
    }
}

/// The crop's `age`, read from the host's own state table (the loot hook is given the state
/// itself, and the block is already gone from the world).
fn age_of_state(host: &dyn Host, state: BlockState) -> Option<u8> {
    let metadata = host.block_states();
    state.property(&metadata, AGE).ok().flatten()?.parse().ok()
}

/// The `do_mob_loot` answer as [`runtime::MobLoot`]: only an explicit `false` turns the
/// handler off, as `MobDropsHandler` returns only when the rule reads false.
fn loot_from(rule: Result<GameRuleValue, GameRuleReadError>) -> runtime::MobLoot {
    match rule {
        Ok(GameRuleValue::Bool(false)) => runtime::MobLoot::Disabled,
        _ => runtime::MobLoot::Enabled,
    }
}

/// The server-wide `mob_drops` rule, as the game's own store names it. At this pin vanilla's
/// `doMobLoot` rule is `minecraft:mob_drops` (`/gamerule mob_drops`); `do_mob_loot` is refused.
const DO_MOB_LOOT: &str = "minecraft:mob_drops";

/// The two items the drop handler adds, resolved once at registration.
#[derive(Clone, Copy)]
struct MobKeys {
    withering_soul: ItemKey,
    dragon_scale: ItemKey,
}

/// The Wither's and the Ender Dragon's drop items.
static MOB_KEYS: OnceLock<MobKeys> = OnceLock::new();

/// `MobDropsHandler.onLivingDrops` (8.0.15): a dying Wither leaves one `withering_soul` on
/// its 35 % roll, and a dying Ender Dragon leaves eight `dragon_scale`; `do_mob_loot` off
/// means no handler. The stacks join the entity's own collected drops, so nothing spawns
/// before the game does.
pub(super) fn on_living_drops(host: &mut dyn ServerHost, event: &mut LivingDropsEvent<'_>) {
    let loot = loot_from(host.game_rule(DO_MOB_LOOT));
    if loot == runtime::MobLoot::Disabled {
        return;
    }
    let Some(keys) = MOB_KEYS.get() else {
        return;
    };
    let Some(entity) = host.entity(event.entity) else {
        return;
    };
    let drawn = runtime::mob_drops(
        event.kind,
        soul_roll(host, entity, event.kind),
        loot,
        config(),
    );
    if drawn.withering_souls == 0 && drawn.dragon_scales == 0 {
        return;
    }
    let Some(position) = entity.position(&*host) else {
        return;
    };
    let velocity = drop_velocity(host, entity);
    push_drop(
        event.drops,
        keys.withering_soul,
        drawn.withering_souls,
        position,
        velocity,
    );
    push_drop(
        event.drops,
        keys.dragon_scale,
        drawn.dragon_scales,
        position,
        velocity,
    );
}

/// The `Math.random()` draw `MobDropsHandler` makes for the Wither, taken from the server
/// level's own random so the port needs no global stream. No other kind's roll is read, so
/// no other death moves that stream.
fn soul_roll(host: &mut dyn ServerHost, entity: EntityRef, kind: &str) -> f64 {
    if kind != runtime::WITHER {
        return 1.0;
    }
    entity
        .level(&*host)
        .and_then(|level| level.with_random(host, |random| random.next_double()))
        .unwrap_or(1.0)
}

/// The velocity vanilla's `new ItemEntity(level, x, y, z, stack)` gives a death drop:
/// `(rand(0.2) - 0.1, 0.2, rand(0.2) - 0.1)` from the level's random.
fn drop_velocity(host: &mut dyn ServerHost, entity: EntityRef) -> [f64; 3] {
    let jitter = entity
        .level(&*host)
        .and_then(|level| {
            level.with_random(host, |random| [random.next_double(), random.next_double()])
        })
        .unwrap_or([0.5, 0.5]);
    [
        jitter[0].mul_add(0.2, -0.1),
        0.2,
        jitter[1].mul_add(0.2, -0.1),
    ]
}

/// Append `count` of `item` at `position`, with vanilla's ten-tick pickup delay.
fn push_drop(
    drops: &mut Vec<ItemDrop>,
    item: ItemKey,
    count: u32,
    position: [f64; 3],
    velocity: [f64; 3],
) {
    if count == 0 {
        return;
    }
    if let Some(stack) = ItemStack::new(item, count) {
        drops.push(ItemDrop::new(stack, position, velocity, 10));
    }
}

/// The paxel's shovel half, attached to the six paxel items in `Hooks::register`.
struct PaxelPart;

#[mod_api::horizon_part]
impl ItemPart for PaxelPart {
    /// `BasePaxelItem.useOn`'s shovel branch, answered before the item's one block
    /// transformer (`minecraft:axe`) runs. The client half answers nothing, so its
    /// prediction never writes the world; the server's answer consumes the click.
    fn use_on(&self, host: HostSide<'_>, event: &mut UseOnEvent<'_>) -> Option<InteractionResult> {
        let HostSide::Server(host) = host else {
            return None;
        };
        flatten(host, event)
    }
}

/// The equipment slot the clicking hand wears, so the flatten pays its one use there.
fn wear_slot(hand: Hand) -> EquipmentSlot {
    let _ = hand;
    todo!("the clicking hand's equipment slot")
}

/// Vanilla's shovel flatten (`block_transformer/shovel.json`), done by the paxel's own
/// `useOn` because the pin gives the item one transformer and ours is the axe: a block in
/// `#minecraft:turns_into_dirt_path` with air above becomes `dirt_path`, with the shovel's
/// sound and one durability.
fn flatten(host: &mut dyn ServerHost, event: &mut UseOnEvent<'_>) -> Option<InteractionResult> {
    let player = host.player(event.player)?;
    let level = player.level(host)?;
    let clicked = level.block(host, event.pos)?;
    let above_pos = [event.pos[0], event.pos[1] + 1, event.pos[2]];
    let above = level.block(host, above_pos)?;
    let target = runtime::flatten_target(
        host.block_in_tag(clicked, runtime::TURNS_INTO_DIRT_PATH_TAG),
        host.block_in_tag(above, runtime::AIR_TAG),
        event.face,
    )?;
    let state = host.block_state_id(target)?;
    let flags = BlockUpdateFlags::NEIGHBORS | BlockUpdateFlags::CLIENTS;
    match level.set_block(&mut *host, event.pos, state, flags) {
        Ok(true) => {}
        _ => return None,
    }
    let at = [
        f64::from(event.pos[0]) + 0.5,
        f64::from(event.pos[1]) + 0.5,
        f64::from(event.pos[2]) + 0.5,
    ];
    level.play_sound(
        &mut *host,
        runtime::FLATTEN_SOUND,
        at,
        SoundSource::Blocks,
        1.0,
        1.0,
    );
    let living = LivingRef::new(player.entity());
    let _ = living.hurt_and_break(&mut *host, wear_slot(event.hand), 1);
    Some(InteractionResult::SuccessServer)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_this_mods_config_file_is_read() {
        assert_eq!(
            config_from("mysticalagradditions", "essenceAppleDuration = 10"),
            Some(runtime::ModConfig {
                essence_apple_duration: 10,
                ..runtime::ModConfig::default()
            })
        );
        assert_eq!(
            config_from("mysticalagriculture", "essenceAppleDuration = 10"),
            None
        );
        assert_eq!(
            config_from("mysticalagradditions", "essenceAppleDuration = nope"),
            Some(runtime::ModConfig::default())
        );
    }

    #[test]
    fn only_an_explicit_false_do_mob_loot_turns_the_handler_off() {
        assert_eq!(
            loot_from(Ok(GameRuleValue::Bool(false))),
            runtime::MobLoot::Disabled
        );
        assert_eq!(
            loot_from(Ok(GameRuleValue::Bool(true))),
            runtime::MobLoot::Enabled
        );
        assert_eq!(
            loot_from(Err(GameRuleReadError::UnknownRule)),
            runtime::MobLoot::Enabled
        );
    }

    #[test]
    fn the_age_is_read_from_a_tier_six_crop_state() {
        assert_eq!(
            age_in("mysticalagradditions:nether_star_crop[age=3]"),
            Some(3)
        );
        assert_eq!(
            age_in("mysticalagradditions:awakened_draconium_crop[age=7]"),
            Some(7)
        );
    }

    #[test]
    fn another_block_or_a_stateless_one_is_not_ours() {
        assert_eq!(age_in("minecraft:wheat[age=7]"), None);
        assert_eq!(age_in("mysticalagriculture:inferium_crop[age=2]"), None);
        assert_eq!(age_in("mysticalagradditions:nether_star_crop"), None);
        assert_eq!(age_in("mysticalagradditions:nether_star_crux[age=1]"), None);
    }

    #[test]
    fn the_tier_is_read_from_the_apple_payload() {
        assert_eq!(
            tier_in(&Tag::compound([("tier", Tag::String("insanium".into()))])),
            Some("insanium".to_owned())
        );
        assert_eq!(tier_in(&Tag::compound([("tier", Tag::Int(6))])), None);
        assert_eq!(
            tier_in(&Tag::compound([("other", Tag::String("inferium".into()))])),
            None
        );
        assert_eq!(tier_in(&Tag::Int(1)), None);
    }

    #[test]
    fn the_farmland_registers_one_tint_layer_and_nothing_else() {
        let mut registry = mod_api::BlockTintRegistry::default();
        register_tints(&mut mod_api::RegisterBlockTintSourcesEvent {
            sources: &mut registry,
        });
        let layers = registry.into_layers();
        assert_eq!(
            layers.keys().map(String::as_str).collect::<Vec<_>>(),
            vec![runtime::FARMLAND]
        );
        let farmland = &layers[runtime::FARMLAND];
        assert_eq!(farmland.len(), 1, "IColored.BlockColors is one tint layer");
        assert!(
            matches!(farmland[0], mod_api::TintLayer::Source(_)),
            "the jar registers its own BlockColors source, not a vanilla one"
        );
    }

    #[test]
    fn the_item_tints_register_the_two_sources_and_keep_others() {
        let mut sources = vec!["example:first".to_owned()];
        let mut event = mod_api::RegisterItemTintSourcesEvent {
            sources: &mut sources,
        };
        register_item_tints(&mut event);
        assert_eq!(sources.len(), 3);
        assert_eq!(sources[0], "example:first");
        assert_eq!(sources[1], runtime::FARMLAND_ITEM_TINT);
        assert_eq!(sources[2], runtime::MOLTEN_BUCKET_TINT);
    }

    #[test]
    fn the_wear_slot_follows_the_clicking_hand() {
        assert_eq!(wear_slot(Hand::Main), EquipmentSlot::MainHand);
        assert_eq!(wear_slot(Hand::Off), EquipmentSlot::OffHand);
    }
}
