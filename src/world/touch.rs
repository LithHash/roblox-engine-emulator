//! Touched and TouchEnded: the touch events of what the physics step moves (world/gravity.rs), stage 1 of rigid-body physics
//! (public #86: collision detection and touch events first, then contact response, then constraints).
//!
//! - **Who can touch**: after each simulation step, every part of an assembly the step moved is tested against the parts of the
//!   Workspace's world that its world box meets in the spatial grid (world/broadphase.rs, the grid the queries walk: a cell's
//!   unanchored parts first). Today the step moves only free assemblies with nothing that can collide (gravity.rs `held`), so
//!   what touches is a falling or thrown CanCollide-false part passing through other parts, anchored or not, as a projectile or
//!   a hitbox does. A part touches another when their collision shapes overlap: two balls by their spheres, a ball and anything
//!   else by the sphere against the other's box or wedge, two boxes or wedges by their separating axes (world/region.rs
//!   `depth`, the test ArePartsTouchingOthers makes; a cylinder is its box there too), by more than nothing.
//! - **What keeps a pair from touching** (Roblox's documentation of BasePart.Touched, BasePart.CanTouch and collision
//!   groups; none of it measured yet): CanTouch false on either part; the two in one assembly (one AssemblyRootPart); their
//!   collision groups not colliding (services/physics.rs `ids_collide`); either outside the Workspace's world (a WorldModel
//!   simulates nothing, and the Terrain is not in the grid). CanCollide does not matter (a part with it off still touches).
//! - **Who hears it**: a pair is kept only when one of its parts has a Touched or TouchEnded handler (or a thread waiting on one)
//!   as it begins, as a client reports touches only for a part holding a TouchTransmitter, which connecting Touched makes. Until
//!   any part has had such a signal ([`Touches::listened`]) the step looks at nothing, so a place that never connects a touch
//!   event, or has nothing unanchored, pays nothing for this.
//! - **Begin and end**: a pair begins in the step that first finds its parts overlapping, and Touched fires on the moving part
//!   (the other part its argument), then on the other. A kept pair is tested again every step, whether or not either part
//!   still moves, and ends when the two no longer overlap, either part left the Workspace's world or was destroyed, CanTouch
//!   went off on either, they joined one assembly or their groups stopped colliding: TouchEnded fires on the first part of the
//!   pair, then the second (a destroyed one has no handlers left). A step fires the pairs that ended first, in the order they
//!   began, then the ones that began, in the order the step moved their parts and the grid gave the others. A part that moved
//!   out of a pair and back between two steps keeps it.
//! - The events are deferred as every engine signal is: their handlers run at the physics step's resumption point, with
//!   PostSimulation's (services/mod.rs).
//!
//! Not measured yet (each needs a Studio capture: tools/parity/probes/touch_events.luau): the order of the two parts' events and
//! of the pairs within a step; whether touching faces with no overlap count (a client's contacts have a margin); whether
//! collision groups and a TouchTransmitter made before the pair began gate it as here; what ends a pair besides moving apart; and
//! where the handlers run among the frame's events. Not modelled: a fast part that passes through a thin one within one step
//! touches nothing (a client steps four times in an assembly's first frame and tests each); a cylinder's round side and a mesh's
//! own shape; GetTouchingParts; the Terrain's touches; and touches between parts the step did not move (a script's CFrame write,
//! a collidable part resting on another), which need the contact response of stage 2.

use rustc_hash::FxHashSet;

use super::{broadphase, grid, joints, query, region};
use crate::{ClassId, Engine, InstanceId, NameId, State, instance as core, value::Value};

/// Names and classes, resolved once at install.
#[derive(Clone, Copy)]
struct Names {
    touched: NameId,
    touch_ended: NameId,
    can_touch: NameId,
    collision_group_id: Option<NameId>,
    world_root: ClassId,
}

/// The touch state of one engine (in [`State`]).
#[derive(Default)]
pub struct Touches {
    names: Option<Names>,
    /// How many Touched and TouchEnded signals parts have made (instance.rs event_signal): with none, nothing is tested
    pub(crate) listened: u32,
    /// The parts the physics step moved this frame, in its order (gravity.rs step), while any part listens
    pub(crate) moved: Vec<InstanceId>,
    /// The pairs touching, in the order they began: the part that found the pair first
    pairs: Vec<(InstanceId, InstanceId)>,
    /// The same pairs, the lower id first
    touching: FxHashSet<(InstanceId, InstanceId)>,
    /// Reusable per-step buffers ([`step`])
    near: Vec<(InstanceId, query::Solid)>,
    fired: Vec<(InstanceId, NameId, InstanceId)>,
}

impl Touches {
    /// Whether making the event signal `name` of a part counts as listening for touches (instance.rs event_signal).
    pub(crate) fn listens(&self, name: NameId) -> bool {
        self.names.is_some_and(|names| name == names.touched || name == names.touch_ended)
    }
}

pub fn install(engine: &Engine) {
    let reflection = &engine.reflection;
    let (Some(touched), Some(touch_ended), Some(can_touch), Some(world_root)) =
        (reflection.name_id("Touched"), reflection.name_id("TouchEnded"), reflection.name_id("CanTouch"), reflection.class_id("WorldRoot"))
    else {
        return;
    };
    let names = Names { touched, touch_ended, can_touch, collision_group_id: reflection.name_id("CollisionGroupId"), world_root };
    engine.state.borrow_mut().touches.names = Some(names);
}

/// The pair `a`, `b` as [`Touches::touching`] holds it.
fn key(a: InstanceId, b: InstanceId) -> (InstanceId, InstanceId) {
    if (a.index, a.generation) <= (b.index, b.generation) { (a, b) } else { (b, a) }
}

/// Whether a part can touch at all: alive, in the Workspace's own world, CanTouch on.
fn can_touch(state: &State, engine: &Engine, names: &Names, workspace: InstanceId, part: InstanceId) -> bool {
    state.dom.get(part).is_some()
        && super::world_root_of(state, &engine.reflection, names.world_root, part) == Some(workspace)
        && state.dom.boolean(part, names.can_touch) != Some(false)
}

/// Whether two parts that can each touch may touch each other: two assemblies, in groups that collide.
fn may_touch(state: &mut State, engine: &Engine, names: &Names, a: InstanceId, b: InstanceId) -> bool {
    let group = |state: &State, part: InstanceId| match names.collision_group_id.and_then(|name| state.dom.raw_get(part, name)) {
        Some(Value::Number(id)) => *id,
        _ => -1.0,
    };
    let (group_a, group_b) = (group(state, a), group(state, b));
    if !crate::services::physics::ids_collide(engine, group_a, group_b) {
        return false;
    }
    joints::root_part(state, &engine.reflection, a) != joints::root_part(state, &engine.reflection, b)
}

/// Whether a pair still touches: both parts can, may and overlap.
fn still_touching(state: &mut State, engine: &Engine, names: &Names, workspace: InstanceId, (a, b): (InstanceId, InstanceId)) -> bool {
    if !can_touch(state, engine, names, workspace, a) || !can_touch(state, engine, names, workspace, b) || !may_touch(state, engine, names, a, b) {
        return false;
    }
    region::depth(&query::solid(state, engine, a), &query::solid(state, engine, b)) > 0.0
}

/// Whether a part has a touch handler or a thread waiting on one (its TouchTransmitter)
fn heard(state: &State, names: &Names, part: InstanceId) -> bool {
    core::has_event_handlers(state, part, names.touched) || core::has_event_handlers(state, part, names.touch_ended)
}

/// After the physics step (services/mod.rs, once the spatial index took in its moves): the pairs that ended and those that began,
/// and their events.
pub fn step(engine: &Engine) {
    let mut state = engine.state.borrow_mut();
    let state = &mut *state;
    let Some(names) = state.touches.names else { return };
    if state.touches.pairs.is_empty() && state.touches.moved.is_empty() {
        return;
    }
    let workspace = engine.world().workspace;
    let mut fired = std::mem::take(&mut state.touches.fired);
    let mut pairs = std::mem::take(&mut state.touches.pairs);
    pairs.retain(|&pair| {
        if still_touching(state, engine, &names, workspace, pair) {
            return true;
        }
        state.touches.touching.remove(&key(pair.0, pair.1));
        fired.push((pair.0, names.touch_ended, pair.1));
        fired.push((pair.1, names.touch_ended, pair.0));
        false
    });
    let mut moved = std::mem::take(&mut state.touches.moved);
    let mut near = std::mem::take(&mut state.touches.near);
    // (no index yet: the Workspace has never held a part)
    if let Some(world) = state.spatial.world(workspace) {
        for &part in &moved {
            if !can_touch(state, engine, &names, workspace, part) {
                continue;
            }
            let own = query::solid(state, engine, part);
            let (center, reach) = query::world_reach(&own);
            let (lo, hi) = (center - reach, center + reach);
            // (a box that is not finite meets nothing)
            if !(lo.is_finite() && hi.is_finite()) {
                continue;
            }
            near.clear();
            broadphase::visit_box(state, world, lo, hi, grid::UNANCHORED, |other, entry| {
                if other != part {
                    near.push((other, entry.solid));
                }
                true
            });
            let listening = heard(state, &names, part);
            for &(other, solid) in &near {
                let pair = key(part, other);
                if state.touches.touching.contains(&pair) || !(listening || heard(state, &names, other)) {
                    continue;
                }
                if !can_touch(state, engine, &names, workspace, other) || !may_touch(state, engine, &names, part, other) {
                    continue;
                }
                if region::depth(&own, &solid) <= 0.0 {
                    continue;
                }
                state.touches.touching.insert(pair);
                pairs.push((part, other));
                fired.push((part, names.touched, other));
                fired.push((other, names.touched, part));
            }
        }
    }
    state.touches.pairs = pairs;
    for (part, event, other) in fired.drain(..) {
        if state.dom.get(part).is_some() {
            core::fire_event(state, part, event, vec![Value::Instance(other)]);
        }
    }
    state.touches.fired = fired;
    moved.clear();
    state.touches.moved = moved;
    near.clear();
    state.touches.near = near;
}
