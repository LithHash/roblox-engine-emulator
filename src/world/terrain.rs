//! Terrain voxels: 4-stud cells with a material, a solid occupancy and a liquid occupancy (Shorelines).
//! docs/engine.md "Smooth terrain".
//!
//! - Stored in sparse 32³ chunks, made on first write. No terrain, no chunks, no per-frame cost.
//! - Occupancy is a byte read back as `byte / 255`, like the place file (rbx-dom#444). Rounding and float vs double are
//!   guesses until `terrain_voxels.luau` is captured.
//! - Air holds nothing, a full solid voxel holds no water, and water alone is stored as Water with its occupancy.
//! - A place's voxels come from `SmoothGrid` v1, decoded on first use. ExpandedTerrain places keep theirs in
//!   `VoxelGridAssetContentMap`, which the dom loader drops, so they start empty.

use std::{collections::BTreeMap, rc::Rc};

use lune_roblox::datatypes::types as lune;
use mlua::prelude::*;

use glam::{Affine3A, Vec3};

use super::{camera, cframe_arg, vector_arg};
use crate::{
    Engine, InstanceId, NameId,
    lua::{Args, Flow, convert, enum_item_value, none, raise, values},
    reflection::EnumItemId,
    services::MethodFn,
    value::Value,
};

/// Voxels per chunk side, same as the place file
const CHUNK: i32 = 32;
const CHUNK_VOXELS: usize = (CHUNK * CHUNK * CHUNK) as usize;
/// The only resolution the voxel methods take
const RESOLUTION: f32 = 4.0;
/// Max voxels in one region
const MAX_VOXELS: u64 = 1 << 22;

/// Terrain materials in the place file's index order
const MATERIALS: [&str; 23] = [
    "Air", "Water", "Grass", "Slate", "Concrete", "Brick", "Sand", "WoodPlanks", "Rock", "Glacier", "Snow", "Sandstone", "Mud", "Basalt", "Ground",
    "CrackedLava", "Asphalt", "Cobblestone", "Ice", "LeafyGrass", "Salt", "Limestone", "Pavement",
];
const AIR: u8 = 0;
const WATER: u8 = 1;

/// Material index, solid and liquid occupancy as bytes
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Voxel {
    pub material: u8,
    pub solid: u8,
    pub liquid: u8,
}

impl Voxel {
    /// Normalises to one form per contents (see the module notes)
    fn new(material: u8, solid: u8, liquid: u8) -> Voxel {
        if material == AIR || solid == 0 {
            return if liquid == 0 { Voxel::default() } else { Voxel { material: WATER, solid: liquid, liquid: 0 } };
        }
        if material == WATER || solid == 255 {
            return Voxel { material, solid, liquid: 0 };
        }
        Voxel { material, solid, liquid }
    }

    /// ReadVoxels' view
    fn legacy(self) -> (u8, u8) {
        (self.material, self.solid)
    }

    /// ReadVoxelChannels' view
    fn channels(self) -> (u8, u8, u8) {
        if self.material == WATER { (AIR, 0, self.solid) } else { (self.material, self.solid, self.liquid) }
    }
}

/// Workspace.Terrain's voxels (`State::terrain`)
#[derive(Default)]
pub struct Voxels {
    /// By chunk position
    chunks: BTreeMap<[i32; 3], Box<[Voxel]>>,
    /// The Terrain whose SmoothGrid was already decoded
    read_from: Option<InstanceId>,
}

impl Voxels {
    pub fn get(&self, at: [i32; 3]) -> Voxel {
        let (chunk, index) = locate(at);
        self.chunks.get(&chunk).map_or(Voxel::default(), |voxels| voxels[index])
    }

    pub fn set(&mut self, at: [i32; 3], voxel: Voxel) {
        let (chunk, index) = locate(at);
        if voxel == Voxel::default() && !self.chunks.contains_key(&chunk) {
            return;
        }
        self.chunks.entry(chunk).or_insert_with(|| vec![Voxel::default(); CHUNK_VOXELS].into_boxed_slice())[index] = voxel;
    }

    /// Non-air voxels (CountCells)
    pub fn count(&self) -> usize {
        self.chunks.values().map(|voxels| voxels.iter().filter(|voxel| voxel.material != AIR).count()).sum()
    }

    pub fn chunks(&self) -> usize {
        self.chunks.len()
    }

    fn clear(&mut self) {
        self.chunks.clear();
    }
}

/// Chunk and index in it: x fastest, then z, then y (the place file's order)
fn locate(at: [i32; 3]) -> ([i32; 3], usize) {
    let chunk = [at[0].div_euclid(CHUNK), at[1].div_euclid(CHUNK), at[2].div_euclid(CHUNK)];
    let [x, y, z] = [at[0].rem_euclid(CHUNK), at[1].rem_euclid(CHUNK), at[2].rem_euclid(CHUNK)];
    (chunk, (x + z * CHUNK + y * CHUNK * CHUNK) as usize)
}

/// Clamped to 0..1, NaN as 0, rounded to the nearest 255th (unmeasured)
fn occupancy_byte(occupancy: f64) -> u8 {
    if occupancy.is_nan() {
        return 0;
    }
    ((occupancy as f32).clamp(0.0, 1.0) * 255.0).round() as u8
}

/// As a float, unmeasured
fn occupancy_value(byte: u8) -> f64 {
    (byte as f32 / 255.0) as f64
}

/// Decodes `SmoothGrid` v1 (rbx-dom's `docs/smooth-grid.md`). Per chunk: an offset from the last chunk (3 interleaved
/// big-endian i32s), then run-length voxels. Flag byte: material in the low 6 bits, 0x40 = occupancy byte follows (else full),
/// 0x80 = count follows (0 = a liquid byte follows, n = n more copies).
pub fn decode_smooth_grid(bytes: &[u8], voxels: &mut Voxels) -> Result<(), String> {
    let [version, size, rest @ ..] = bytes else { return Err("SmoothGrid is shorter than its header".into()) };
    if *version != 1 || *size != 5 {
        return Err(format!("SmoothGrid has version {version} and chunk size 2^{size}; only version 1 with 2^5 is read"));
    }
    let mut at = 0;
    let mut chunk = [0i32; 3];
    while at < rest.len() {
        let Some(offset) = rest.get(at..at + 12) else { return Err("SmoothGrid ends inside a chunk's offset".into()) };
        at += 12;
        for (axis, value) in chunk.iter_mut().enumerate() {
            let delta = i32::from_be_bytes([offset[axis], offset[3 + axis], offset[6 + axis], offset[9 + axis]]);
            *value = value.checked_add(delta).ok_or("SmoothGrid's chunk offsets overflow")?;
        }
        let mut voxel_index = 0usize;
        while voxel_index < CHUNK_VOXELS {
            let mut next = || -> Result<u8, String> {
                let byte = *rest.get(at).ok_or("SmoothGrid ends inside a chunk's voxels")?;
                at += 1;
                Ok(byte)
            };
            let flag = next()?;
            let material = flag & 0x3F;
            if material as usize >= MATERIALS.len() {
                return Err(format!("SmoothGrid holds material {material}, which no terrain material is"));
            }
            let solid = if flag & 0x40 != 0 { next()? } else if material == AIR { 0 } else { 255 };
            let (repeat, liquid) = match flag & 0x80 != 0 {
                false => (0, 0),
                true => match next()? {
                    0 => (0, next()?),
                    count => (count as usize, 0),
                },
            };
            let voxel = Voxel::new(material, solid, liquid);
            if repeat + 1 > CHUNK_VOXELS - voxel_index {
                return Err("SmoothGrid's run passes the end of its chunk".into());
            }
            for _ in 0..=repeat {
                let x = (voxel_index % CHUNK as usize) as i32;
                let z = ((voxel_index / CHUNK as usize) % CHUNK as usize) as i32;
                let y = (voxel_index / (CHUNK * CHUNK) as usize) as i32;
                voxels.set([chunk[0] * CHUNK + x, chunk[1] * CHUNK + y, chunk[2] * CHUNK + z], voxel);
                voxel_index += 1;
            }
        }
    }
    Ok(())
}

struct Names {
    material: u32,
    items: [EnumItemId; MATERIALS.len()],
    smooth_grid: Option<NameId>,
}

impl Names {
    fn of(engine: &Engine) -> Option<Names> {
        let reflection = &engine.reflection;
        let mut items = [0; MATERIALS.len()];
        for (index, name) in MATERIALS.iter().enumerate() {
            items[index] = reflection.enum_item("Material", name)?;
        }
        Some(Names { material: reflection.enum_id("Material")?, items, smooth_grid: reflection.name_id("SmoothGrid") })
    }

    fn index_of(&self, item: EnumItemId) -> Option<u8> {
        self.items.iter().position(|&known| known == item).map(|index| index as u8)
    }
}

/// Decodes the Terrain's SmoothGrid on first use. A broken grid warns once and keeps what decoded.
fn take_place(engine: &Engine, names: &Names, terrain: InstanceId) {
    if engine.state.borrow().terrain.read_from == Some(terrain) {
        return;
    }
    let mut state = engine.state.borrow_mut();
    state.terrain.read_from = Some(terrain);
    let Some(grid) = names.smooth_grid.and_then(|name| state.dom.raw_get(terrain, name)).and_then(Value::as_str).cloned() else { return };
    // ExpandedTerrain leaves only a v3 header here, its voxels aren't loaded
    if grid.as_bytes().first() != Some(&1) {
        return;
    }
    let decoded = decode_smooth_grid(grid.as_bytes(), &mut state.terrain);
    drop(state);
    if let Err(reason) = decoded {
        engine.warn(format!("Workspace.Terrain: {reason}; the voxels read before it are kept"));
    }
}

/// Region as lowest voxel and size. Error wording unmeasured (`terrain_voxel_args.luau`).
fn voxel_region(engine: &Engine, args: &Args) -> Result<([i32; 3], [i32; 3]), Flow> {
    let resolution = match args.get(2) {
        LuaValue::Number(n) => *n,
        LuaValue::Integer(n) => *n as f64,
        LuaValue::Nil => return raise("Argument 2 missing or nil"),
        other => return raise(format!("Unable to cast {} to float", camera::cast_name(engine, other))),
    };
    let region = match args.get(1) {
        LuaValue::Nil => return raise("Argument 1 missing or nil"),
        LuaValue::UserData(ud) => match ud.borrow::<lune::Region3>() {
            Ok(region) => rbx_dom_weak::types::Region3::from(*region),
            Err(_) => return raise(format!("Unable to cast {} to Region3", camera::cast_name(engine, args.get(1)))),
        },
        other => return raise(format!("Unable to cast {} to Region3", camera::cast_name(engine, other))),
    };
    if resolution as f32 != RESOLUTION {
        return raise("Resolution has to be 4");
    }
    let (min, max) = ([region.min.x, region.min.y, region.min.z], [region.max.x, region.max.y, region.max.z]);
    let mut low = [0; 3];
    let mut size = [0; 3];
    for axis in 0..3 {
        let (from, to) = (min[axis] / RESOLUTION, max[axis] / RESOLUTION);
        if from.fract() != 0.0 || to.fract() != 0.0 || !from.is_finite() || !to.is_finite() {
            return raise("Region has to be aligned to the grid (use Region3:ExpandToGrid)");
        }
        low[axis] = from as i32;
        size[axis] = (to - from).max(0.0) as i32;
    }
    if size.iter().map(|&n| n as u64).product::<u64>() > MAX_VOXELS {
        return raise("Region is too large");
    }
    Ok((low, size))
}

/// `[x][y][z]` from 1, plus `Size`
fn array(lua: &Lua, size: [i32; 3], mut value: impl FnMut([i32; 3]) -> LuaResult<LuaValue>) -> LuaResult<LuaTable> {
    let outer = lua.create_table_with_capacity(size[0].max(0) as usize, 1)?;
    for x in 0..size[0] {
        let plane = lua.create_table_with_capacity(size[1] as usize, 0)?;
        for y in 0..size[1] {
            let row = lua.create_table_with_capacity(size[2] as usize, 0)?;
            for z in 0..size[2] {
                row.raw_set(z + 1, value([x, y, z])?)?;
            }
            plane.raw_set(y + 1, row)?;
        }
        outer.raw_set(x + 1, plane)?;
    }
    outer.raw_set("Size", LuaValue::Vector(mlua::Vector::new(size[0] as f32, size[1] as f32, size[2] as f32)))?;
    Ok(outer)
}

/// Walks a written `[x][y][z]` array, which must match the region's size. Error wording unmeasured.
fn read_array(value: &LuaValue, size: [i32; 3], what: &str, mut each: impl FnMut([i32; 3], LuaValue) -> Result<(), Flow>) -> Result<(), Flow> {
    let wrong = || raise(format!("{what} array does not match the region's size"));
    let LuaValue::Table(outer) = value else { return wrong() };
    if outer.raw_len() != size[0] as usize {
        return wrong();
    }
    for x in 0..size[0] {
        let LuaValue::Table(plane) = outer.raw_get::<LuaValue>(x + 1)? else { return wrong() };
        if plane.raw_len() != size[1] as usize {
            return wrong();
        }
        for y in 0..size[1] {
            let LuaValue::Table(row) = plane.raw_get::<LuaValue>(y + 1)? else { return wrong() };
            if row.raw_len() != size[2] as usize {
                return wrong();
            }
            for z in 0..size[2] {
                each([x, y, z], row.raw_get(z + 1)?)?;
            }
        }
    }
    Ok(())
}

fn number(engine: &Engine, value: &LuaValue) -> Result<f64, Flow> {
    match value {
        LuaValue::Number(n) => Ok(*n),
        LuaValue::Integer(n) => Ok(*n as f64),
        other => raise(format!("Unable to cast {} to float", camera::cast_name(engine, other))),
    }
}

/// An Enum.Material (or its name or number) that terrain can hold. Error wording unmeasured.
fn material(lua: &Lua, engine: &Engine, names: &Names, value: &LuaValue) -> Result<u8, Flow> {
    let Some(item) = convert::coerce_enum_arg(lua, engine, names.material, value) else {
        return raise(format!("Unable to cast {} to Material", camera::cast_name(engine, value)));
    };
    match names.index_of(item) {
        Some(index) => Ok(index),
        None => raise(format!("{} is not a terrain material", engine.reflection.enum_item_path(item))),
    }
}

fn each_voxel(low: [i32; 3], size: [i32; 3], mut each: impl FnMut([i32; 3], [i32; 3])) {
    for x in 0..size[0] {
        for y in 0..size[1] {
            for z in 0..size[2] {
                each([x, y, z], [low[0] + x, low[1] + y, low[2] + z]);
            }
        }
    }
}

/// `SolidMaterialIndex` isn't emulated, ree has no material slots
const CHANNELS: [&str; 3] = ["SolidMaterial", "SolidOccupancy", "LiquidOccupancy"];
const INDEX_CHANNEL: &str = "SolidMaterialIndex";

fn read_voxels(lua: &Lua, engine: &Rc<Engine>, names: &Names, terrain: InstanceId, args: &Args) -> Result<LuaMultiValue, Flow> {
    let (low, size) = voxel_region(engine, args)?;
    take_place(engine, names, terrain);
    let mut cells = Vec::with_capacity(size.iter().map(|&n| n as usize).product());
    {
        let state = engine.state.borrow();
        each_voxel(low, size, |_, at| cells.push(state.terrain.get(at).legacy()));
    }
    let mut next = 0;
    let materials = array(lua, size, |_| {
        next += 1;
        enum_item_value(lua, engine, names.items[cells[next - 1].0 as usize])
    })?;
    next = 0;
    let occupancies = array(lua, size, |_| {
        next += 1;
        Ok(LuaValue::Number(occupancy_value(cells[next - 1].1)))
    })?;
    Ok(values([LuaValue::Table(materials), LuaValue::Table(occupancies)]))
}

fn write_voxels(lua: &Lua, engine: &Rc<Engine>, names: &Names, terrain: InstanceId, args: &Args) -> Result<LuaMultiValue, Flow> {
    let (low, size) = voxel_region(engine, args)?;
    let mut written = vec![(AIR, 0u8); size.iter().map(|&n| n as usize).product()];
    let index = |[x, y, z]: [i32; 3]| ((x * size[1] + y) * size[2] + z) as usize;
    read_array(args.get(3), size, "Materials", |at, value| {
        written[index(at)].0 = material(lua, engine, names, &value)?;
        Ok(())
    })?;
    read_array(args.get(4), size, "Occupancy", |at, value| {
        written[index(at)].1 = occupancy_byte(number(engine, &value)?);
        Ok(())
    })?;
    take_place(engine, names, terrain);
    let mut state = engine.state.borrow_mut();
    each_voxel(low, size, |local, at| {
        let (material, solid) = written[index(local)];
        state.terrain.set(at, Voxel::new(material, solid, 0));
    });
    Ok(none())
}

fn channel_ids(lua: &Lua, engine: &Engine, value: &LuaValue) -> Result<Vec<usize>, Flow> {
    let LuaValue::Table(list) = value else {
        return match value {
            LuaValue::Nil => raise("Argument 3 missing or nil"),
            other => raise(format!("Unable to cast {} to Array", camera::cast_name(engine, other))),
        };
    };
    let mut ids = Vec::new();
    for entry in list.clone().sequence_values::<LuaValue>() {
        let entry = entry?;
        let name = match &entry {
            LuaValue::String(text) => text.to_string_lossy(),
            other => other.to_string()?,
        };
        match CHANNELS.iter().position(|&known| known == name) {
            Some(id) => ids.push(id),
            None if name == INDEX_CHANNEL => engine.missing(Some(lua), "Terrain", "ReadVoxelChannels SolidMaterialIndex"),
            None => return raise(format!("{name} is not a voxel channel")),
        }
    }
    Ok(ids)
}

fn read_voxel_channels(lua: &Lua, engine: &Rc<Engine>, names: &Names, terrain: InstanceId, args: &Args) -> Result<LuaMultiValue, Flow> {
    let ids = channel_ids(lua, engine, args.get(3))?;
    let (low, size) = voxel_region(engine, args)?;
    take_place(engine, names, terrain);
    let mut cells = Vec::with_capacity(size.iter().map(|&n| n as usize).product());
    {
        let state = engine.state.borrow();
        each_voxel(low, size, |_, at| cells.push(state.terrain.get(at).channels()));
    }
    let result = lua.create_table()?;
    for id in ids {
        let mut next = 0;
        let channel = array(lua, size, |_| {
            let (material, solid, liquid) = cells[next];
            next += 1;
            Ok(match id {
                0 => enum_item_value(lua, engine, names.items[material as usize])?,
                1 => LuaValue::Number(occupancy_value(solid)),
                _ => LuaValue::Number(occupancy_value(liquid)),
            })
        })?;
        result.raw_set(CHANNELS[id], channel)?;
    }
    result.raw_set("Size", LuaValue::Vector(mlua::Vector::new(size[0] as f32, size[1] as f32, size[2] as f32)))?;
    Ok(values([LuaValue::Table(result)]))
}

fn write_voxel_channels(lua: &Lua, engine: &Rc<Engine>, names: &Names, terrain: InstanceId, args: &Args) -> Result<LuaMultiValue, Flow> {
    let (low, size) = voxel_region(engine, args)?;
    let LuaValue::Table(channels) = args.get(3) else {
        return match args.get(3) {
            LuaValue::Nil => raise("Argument 3 missing or nil"),
            other => raise(format!("Unable to cast {} to Dictionary", camera::cast_name(engine, other))),
        };
    };
    let count = size.iter().map(|&n| n as usize).product();
    let index = |[x, y, z]: [i32; 3]| ((x * size[1] + y) * size[2] + z) as usize;
    // both together raise; an index alone needs material slots, so it's reported and skipped
    let index_channel: LuaValue = channels.raw_get(INDEX_CHANNEL)?;
    if !index_channel.is_nil() {
        if !channels.raw_get::<LuaValue>(CHANNELS[0])?.is_nil() {
            return raise("SolidMaterial and SolidMaterialIndex cannot both be written");
        }
        engine.missing(Some(lua), "Terrain", "WriteVoxelChannels SolidMaterialIndex");
    }
    // missing channels keep the voxel's value
    let mut given: [Option<Vec<u8>>; 3] = [None, None, None];
    for (id, name) in CHANNELS.iter().enumerate() {
        let value: LuaValue = channels.raw_get(*name)?;
        if value.is_nil() {
            continue;
        }
        let mut channel = vec![0u8; count];
        read_array(&value, size, name, |at, value| {
            channel[index(at)] = match id {
                0 => match material(lua, engine, names, &value)? {
                    WATER => return raise("Water is not a valid SolidMaterial"),
                    material => material,
                },
                _ => occupancy_byte(number(engine, &value)?),
            };
            Ok(())
        })?;
        given[id] = Some(channel);
    }
    take_place(engine, names, terrain);
    let mut state = engine.state.borrow_mut();
    each_voxel(low, size, |local, at| {
        let (mut material, mut solid, mut liquid) = state.terrain.get(at).channels();
        let at_index = index(local);
        if let Some(channel) = &given[0] {
            material = channel[at_index];
        }
        if let Some(channel) = &given[1] {
            solid = channel[at_index];
        }
        if let Some(channel) = &given[2] {
            liquid = channel[at_index];
        }
        state.terrain.set(at, Voxel::new(material, solid, liquid));
    });
    Ok(none())
}

fn fill_region(lua: &Lua, engine: &Rc<Engine>, names: &Names, terrain: InstanceId, args: &Args) -> Result<LuaMultiValue, Flow> {
    let filled = material(lua, engine, names, args.get(3))?;
    let (low, size) = voxel_region(engine, args)?;
    take_place(engine, names, terrain);
    let mut state = engine.state.borrow_mut();
    each_voxel(low, size, |_, at| state.terrain.set(at, Voxel::new(filled, 255, 0)));
    Ok(none())
}

/// Keeps each voxel's occupancy
fn replace_material(lua: &Lua, engine: &Rc<Engine>, names: &Names, terrain: InstanceId, args: &Args) -> Result<LuaMultiValue, Flow> {
    let target = material(lua, engine, names, args.get(4))?;
    let source = material(lua, engine, names, args.get(3))?;
    let (low, size) = voxel_region(engine, args)?;
    take_place(engine, names, terrain);
    let mut state = engine.state.borrow_mut();
    each_voxel(low, size, |_, at| {
        let voxel = state.terrain.get(at);
        if voxel.material == source && source != AIR {
            state.terrain.set(at, Voxel::new(target, voxel.solid, voxel.liquid));
        }
    });
    Ok(none())
}

/// Most voxels one shape fill may visit (a guess, unmeasured)
const MAX_FILL_VOXELS: u64 = 1 << 26;

/// Fills every voxel near a shape. `distance` is a voxel centre's signed distance to the surface in studs (negative inside),
/// and occupancy is `0.5 - distance / 4`, so a centre on the surface is half full. Solids only grow (the higher occupancy
/// takes the material), Water fills the liquid, Air empties both. All of it is a guess until `terrain_fill_shapes.luau` is
/// captured.
fn fill_shape(lua: &Lua, engine: &Rc<Engine>, names: &Names, terrain: InstanceId, args: &Args, material_at: usize, low: Vec3, high: Vec3, distance: impl Fn(Vec3) -> f32) -> Result<LuaMultiValue, Flow> {
    let filled = material(lua, engine, names, args.get(material_at))?;
    if !low.is_finite() || !high.is_finite() {
        return Ok(none());
    }

    let first = ((low - RESOLUTION / 2.0) / RESOLUTION - 0.5).ceil();
    let last = ((high + RESOLUTION / 2.0) / RESOLUTION - 0.5).floor();
    let span = (last - first + 1.0).max(Vec3::ZERO);
    if span.x as u64 * span.y as u64 * span.z as u64 > MAX_FILL_VOXELS {
        return raise("Region is too large");
    }

    take_place(engine, names, terrain);
    let mut state = engine.state.borrow_mut();
    let size = [span.x as i32, span.y as i32, span.z as i32];
    each_voxel([first.x as i32, first.y as i32, first.z as i32], size, |_, at| {
        let centre = (Vec3::new(at[0] as f32, at[1] as f32, at[2] as f32) + 0.5) * RESOLUTION;
        let added = occupancy_byte((0.5 - distance(centre) / RESOLUTION) as f64);
        if added == 0 {
            return;
        }

        let (mut solid_material, mut solid, mut liquid) = state.terrain.get(at).channels();
        match filled {
            AIR => {
                solid = solid.min(255 - added);
                liquid = liquid.min(255 - added);
            }
            WATER => liquid = liquid.max(added),
            _ => {
                if added >= solid {
                    solid_material = filled;
                }
                solid = solid.max(added);
            }
        }

        state.terrain.set(at, Voxel::new(solid_material, solid, liquid));
    });
    Ok(none())
}

/// A box's signed distance, `half` its half size
fn box_distance(local: Vec3, half: Vec3) -> f32 {
    let outside = local.abs() - half;
    outside.max(Vec3::ZERO).length() + outside.max_element().min(0.0)
}

/// The world bounds of a box turned by `frame`
fn frame_bounds(frame: Affine3A, half: Vec3) -> (Vec3, Vec3) {
    let matrix = frame.matrix3;
    let reach = matrix.x_axis.abs() * half.x + matrix.y_axis.abs() * half.y + matrix.z_axis.abs() * half.z;
    let centre = Vec3::from(frame.translation);
    (centre - Vec3::from(reach), centre + Vec3::from(reach))
}

fn fill_block(lua: &Lua, engine: &Rc<Engine>, names: &Names, terrain: InstanceId, args: &Args) -> Result<LuaMultiValue, Flow> {
    let (Some(frame), Some(size)) = (cframe_arg(args.get(1)), vector_arg(args.get(2))) else { return Ok(none()) };
    let half = size.abs() / 2.0;
    let inverse = frame.inverse();
    let (low, high) = frame_bounds(frame, half);
    fill_shape(lua, engine, names, terrain, args, 3, low, high, |centre| box_distance(inverse.transform_point3(centre), half))
}

fn fill_ball(lua: &Lua, engine: &Rc<Engine>, names: &Names, terrain: InstanceId, args: &Args) -> Result<LuaMultiValue, Flow> {
    let Some(centre) = vector_arg(args.get(1)) else { return Ok(none()) };
    let radius = number(engine, args.get(2))?.abs() as f32;
    fill_shape(lua, engine, names, terrain, args, 3, centre - radius, centre + radius, |at| at.distance(centre) - radius)
}

/// The cylinder runs along the CFrame's Y axis
fn fill_cylinder(lua: &Lua, engine: &Rc<Engine>, names: &Names, terrain: InstanceId, args: &Args) -> Result<LuaMultiValue, Flow> {
    let Some(frame) = cframe_arg(args.get(1)) else { return Ok(none()) };
    let height = number(engine, args.get(2))?.abs() as f32;
    let radius = number(engine, args.get(3))?.abs() as f32;
    let inverse = frame.inverse();
    let (low, high) = frame_bounds(frame, Vec3::new(radius, height / 2.0, radius));
    fill_shape(lua, engine, names, terrain, args, 4, low, high, |centre| {
        let local = inverse.transform_point3(centre);
        let across = Vec3::new(local.x, 0.0, local.z).length() - radius;
        let along = local.y.abs() - height / 2.0;
        Vec3::new(across, along, 0.0).max(Vec3::ZERO).length() + across.max(along).min(0.0)
    })
}

/// A WedgePart's shape: the box less its top front edge, the slope rising toward +Z (world/convex.rs)
fn fill_wedge(lua: &Lua, engine: &Rc<Engine>, names: &Names, terrain: InstanceId, args: &Args) -> Result<LuaMultiValue, Flow> {
    let (Some(frame), Some(size)) = (cframe_arg(args.get(1)), vector_arg(args.get(2))) else { return Ok(none()) };
    let half = size.abs() / 2.0;
    let slope = Vec3::new(0.0, half.z, -half.y).normalize_or_zero();
    let inverse = frame.inverse();
    let (low, high) = frame_bounds(frame, half);
    fill_shape(lua, engine, names, terrain, args, 3, low, high, |centre| {
        let local = inverse.transform_point3(centre);
        box_distance(local, half).max(local.dot(slope))
    })
}

pub fn install(engine: &Rc<Engine>) {
    let Some(names) = Names::of(engine) else { return };
    let Some(class) = engine.reflection.class_id("Terrain") else { return };
    let names = Rc::new(names);
    type VoxelMethod = fn(&Lua, &Rc<Engine>, &Names, InstanceId, &Args) -> Result<LuaMultiValue, Flow>;
    let members: [(&str, VoxelMethod); 10] = [
        ("ReadVoxels", read_voxels),
        ("WriteVoxels", write_voxels),
        ("ReadVoxelChannels", read_voxel_channels),
        ("WriteVoxelChannels", write_voxel_channels),
        ("FillRegion", fill_region),
        ("ReplaceMaterial", replace_material),
        ("FillBlock", fill_block),
        ("FillBall", fill_ball),
        ("FillCylinder", fill_cylinder),
        ("FillWedge", fill_wedge),
    ];
    let mut behaviors = engine.behaviors.borrow_mut();
    for (member, behavior) in members {
        let Some(name) = engine.reflection.name_id(member) else { continue };
        let names = names.clone();
        let method: MethodFn = Rc::new(move |lua, engine, terrain, args| behavior(lua, engine, &names, terrain, args));
        behaviors.add_method(class, name, method);
        // these cast their arguments last to first like the real engine (argument_checks_members), the rest check their own
        if matches!(member, "FillRegion" | "ReplaceMaterial" | "FillBlock" | "FillBall" | "FillCylinder" | "FillWedge") {
            behaviors.check_arguments(class, name);
        }
    }
    if let Some(name) = engine.reflection.name_id("Clear") {
        let names = names.clone();
        behaviors.add_method(class, name, Rc::new(move |_, engine, terrain, _| {
            take_place(engine, &names, terrain);
            engine.state.borrow_mut().terrain.clear();
            Ok(none())
        }));
    }
    // water counts. Only the empty case is measured (selection_terrain.luau)
    if let Some(name) = engine.reflection.name_id("CountCells") {
        let names = names.clone();
        behaviors.add_method(class, name, Rc::new(move |_, engine, terrain, _| {
            take_place(engine, &names, terrain);
            Ok(values([LuaValue::Number(engine.state.borrow().terrain.count() as f64)]))
        }));
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn grid(chunks: &[([i32; 3], &[u8])]) -> Vec<u8> {
        let mut bytes = vec![1, 5];
        for (offset, voxels) in chunks {
            let axes = offset.map(i32::to_be_bytes);
            bytes.extend((0..4).flat_map(|byte| axes.iter().map(move |axis| axis[byte])));
            bytes.extend(*voxels);
        }
        bytes
    }

    /// Full Water, full Pavement, then Air to the end (127 runs of 256 and one of 254)
    fn water_then_pavement() -> Vec<u8> {
        let mut voxels = vec![WATER, 22];
        for _ in 0..127 {
            voxels.extend([0x80, 0xFF]);
        }
        voxels.extend([0x80, 0xFD]);
        voxels
    }

    #[test]
    fn decodes_a_grid_by_chunk_offsets_and_runs() {
        let chunk = water_then_pavement();
        let bytes = grid(&[([0, 0, 0], &chunk), ([1, 0, 0], &chunk), ([-3, 1, 300], &chunk)]);
        let mut voxels = Voxels::default();
        decode_smooth_grid(&bytes, &mut voxels).unwrap();
        let water = Voxel { material: WATER, solid: 255, liquid: 0 };
        let pavement = Voxel { material: 22, solid: 255, liquid: 0 };
        assert_eq!((voxels.get([0, 0, 0]), voxels.get([1, 0, 0]), voxels.get([2, 0, 0])), (water, pavement, Voxel::default()));
        assert_eq!((voxels.get([32, 0, 0]), voxels.get([33, 0, 0])), (water, pavement));
        assert_eq!((voxels.get([-64, 32, 9600]), voxels.get([-63, 32, 9600])), (water, pavement), "offsets add up");
        assert_eq!((voxels.get([0, 1, 0]), voxels.get([0, 0, 1]), voxels.get([64, 0, 0])), (Voxel::default(), Voxel::default(), Voxel::default()));
        assert_eq!((voxels.count(), voxels.chunks()), (6, 3));
    }

    #[test]
    fn decodes_occupancy_liquid_and_refuses_broken_grids() {
        // chunk (-1, 2, 0): half Grass, half Sand with liquid 0x40, then Air
        let mut bytes = vec![1, 5];
        let offset = [-1i32, 2, 0].map(i32::to_be_bytes);
        bytes.extend((0..4).flat_map(|byte| offset.iter().map(move |axis| axis[byte])));
        bytes.extend([0x40 | 2, 0x80, 0x40 | 0x80 | 6, 0x80, 0, 0x40]);
        for _ in 0..127 {
            bytes.extend([0x80, 0xFF]);
        }
        bytes.extend([0x80, 0xFD]);
        let mut voxels = Voxels::default();
        decode_smooth_grid(&bytes, &mut voxels).unwrap();
        assert_eq!(voxels.get([-32, 64, 0]), Voxel { material: 2, solid: 0x80, liquid: 0 });
        assert_eq!(voxels.get([-31, 64, 0]), Voxel { material: 6, solid: 0x80, liquid: 0x40 });
        assert_eq!(voxels.count(), 2);
        assert!(decode_smooth_grid(&bytes[..bytes.len() - 1], &mut Voxels::default()).is_err(), "a cut grid");
        assert!(decode_smooth_grid(&[1, 4], &mut Voxels::default()).is_err(), "another chunk size");
        let mut past = bytes.clone();
        *past.last_mut().unwrap() = 0xFE;
        assert!(decode_smooth_grid(&past, &mut Voxels::default()).is_err(), "a run past its chunk");
    }

    #[test]
    fn voxel_forms_and_occupancy_bytes() {
        assert_eq!(Voxel::new(2, 0, 0), Voxel::default(), "no occupancy is Air");
        assert_eq!(Voxel::new(AIR, 200, 0), Voxel::default(), "Air holds nothing");
        assert_eq!(Voxel::new(AIR, 0, 100), Voxel { material: WATER, solid: 100, liquid: 0 }, "water alone is Water");
        assert_eq!(Voxel::new(2, 255, 100), Voxel { material: 2, solid: 255, liquid: 0 }, "a full voxel holds no water");
        assert_eq!(Voxel::new(2, 128, 100).channels(), (2, 128, 100));
        assert_eq!(Voxel::new(WATER, 128, 0).channels(), (AIR, 0, 128));
        assert_eq!([occupancy_byte(0.5), occupancy_byte(-1.0), occupancy_byte(2.0), occupancy_byte(f64::NAN)], [128, 0, 255, 0]);
        assert_eq!(occupancy_value(255), 1.0);
        assert_eq!(locate([-1, 0, 0]), ([-1, 0, 0], 31));
        assert_eq!(locate([0, 1, 1]), ([0, 0, 0], 32 + 1024));
    }
}
