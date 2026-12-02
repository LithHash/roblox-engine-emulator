//! Contact response (stage 2 of #86), on with `--physics on`: loose assemblies that can collide fall and collide with anchored
//! parts and with each other.
//!
//! Measured in Studio 0.747 (tools/physics seed/ball-drop, seed/ramp, seed/stack):
//! - Contacts are found where the frame starts, and a frame in contact is one step: gravity, the impulses, the move. A part that
//!   wasn't touching moves its whole frame first (a falling ball sinks 0.36 studs into the floor before it bounces).
//! - Where two loose bodies touch, or one touches on its first frame, the frame is four steps of 1/240 s, finding contacts before
//!   each (stack: the top box bounces off the middle one in the frame the middle one lands).
//! - A contact bounces to Elasticity times the approach speed where the frame started (stack: the bottom box, rising then, stops
//!   dead). Friction is Coulomb's. Two parts' Friction and Elasticity average by their weights.
//! - Overlap past 0.05 studs is pushed out, 94% a frame, without changing the velocity.
//! - A body slow for half a second sleeps: its velocity reads 0 and it costs nothing until something wakes it.

use glam::{Affine3A, Mat3, Quat, Vec3};
use rustc_hash::{FxHashMap, FxHashSet};

use super::{broadphase, frame, gravity, grid, joints, query};
use crate::{Engine, InstanceId, State, value::Value};

/// Overlap left alone (studs): ball-drop's ball rests 0.013 in, stack's boxes 0.048
const SLOP: f32 = 0.05;
/// Share of the overlap past SLOP pushed out in a frame (ball-drop: 0.9425 at 0.11 to 0.63 studs deep)
const PUSH: f32 = 0.9425;
const VELOCITY_ITERATIONS: usize = 10;
const PUSH_ITERATIONS: usize = 6;
/// A body slower than these for SLEEP_FRAMES frames sleeps
const SLEEP_SPEED: f32 = 0.1;
const SLEEP_SPIN: f32 = 0.1;
const SLEEP_FRAMES: u16 = 30;
/// A face's corners this close outside the other face still join its contact (studs), so a face lands on all of them
const NEAR: f32 = 0.05;
/// A static part (anchored, or held) in a contact
const NONE: u32 = u32::MAX;

/// The contact state of one engine (in [`State`]).
#[derive(Default)]
pub struct Contacts {
    /// The assemblies gravity.rs left to the solver this frame: the part it listed, and its parts in `parts`
    queued: Vec<(InstanceId, u32, u32)>,
    parts: Vec<InstanceId>,
    /// Sleeping parts and their world boxes
    asleep: FxHashMap<InstanceId, (Vec3, Vec3)>,
    /// Frames each body (by its listed part) has been slow
    still: FxHashMap<InstanceId, u16>,
    /// The parts a constraint attaches, found once a step when first asked
    ends: FxHashSet<InstanceId>,
    pub(crate) ends_found: bool,
    // (per-frame buffers, kept)
    bodies: Vec<Body>,
    pieces: Vec<Piece>,
    points: Vec<Point>,
    pairs: Vec<Pair>,
    /// Each touching pair's impulses this frame and last, by point
    kept: Vec<Kept>,
    index: FxHashMap<(InstanceId, InstanceId), (u32, u32)>,
    old_kept: Vec<Kept>,
    old_index: FxHashMap<(InstanceId, InstanceId), (u32, u32)>,
    owner: FxHashMap<InstanceId, u32>,
    link: Vec<u32>,
    deep: Vec<bool>,
    near: Vec<InstanceId>,
    woken: Vec<InstanceId>,
    mass_parts: Vec<(Affine3A, Vec3, f32, Mat3)>,
}

impl Contacts {
    pub(crate) fn queued(&self) -> bool {
        !self.queued.is_empty()
    }
}

/// An assembly the solver moves this frame.
struct Body {
    part: InstanceId,
    start: u32,
    len: u32,
    /// Its pieces in `pieces`, its pairs in `pairs`
    pieces: (u32, u32),
    pairs: (u32, u32),
    first: bool,
    mode: Mode,
    inv_mass: f32,
    inv_inertia: Mat3,
    /// Its centre of mass at the start of the frame, and now
    centre: Vec3,
    at: Vec3,
    turn: Quat,
    v: Vec3,
    w: Vec3,
    /// Its velocity where the frame started
    v0: Vec3,
    w0: Vec3,
    /// Push velocity (moves without changing the velocity) and how far it moved the body this frame
    pv: Vec3,
    pw: Vec3,
    shove: Vec3,
    twist: Vec3,
    touching: bool,
}

#[derive(Clone, Copy, PartialEq)]
enum Mode {
    /// Touching nothing: free flight
    Fly,
    /// One step with the contacts where the frame starts
    Once,
    /// Four steps, finding contacts before each
    Steps,
}

/// A part of a body that can collide: where it is now, and where the frame started.
struct Piece {
    part: InstanceId,
    body: u32,
    solid: query::Solid,
    frame: Affine3A,
    surface: [f32; 4],
    group: f64,
    lo: Vec3,
    hi: Vec3,
}

/// Piece `k` and what it may meet this frame: piece `theirs`, or the static part `other` (its shape in `solid`).
struct Pair {
    k: u32,
    other: InstanceId,
    theirs: u32,
    solid: query::Solid,
}

struct Kept {
    at: Vec3,
    ln: f32,
    lt: Vec3,
}

/// A contact point between body `a` and body `b` (or a static part).
struct Point {
    /// The part of `a` and what it touches; where
    key: (InstanceId, InstanceId),
    at: Vec3,
    a: u32,
    b: u32,
    /// From b to a
    n: Vec3,
    ra: Vec3,
    rb: Vec3,
    /// A static part's velocity at the point
    vb: Vec3,
    depth: f32,
    bounce: f32,
    friction: f32,
    t1: Vec3,
    t2: Vec3,
    mn: f32,
    mt1: f32,
    mt2: f32,
    ln: f32,
    lt1: f32,
    lt2: f32,
    lp: f32,
}

/// Gravity's step hands an assembly that can collide to the solver, unless it sleeps.
pub(crate) fn queue(state: &mut State, part: InstanceId, component: &[InstanceId]) {
    let contacts = &mut state.contacts;
    if !contacts.asleep.is_empty() && component.iter().any(|other| contacts.asleep.contains_key(other)) {
        if component.iter().all(|other| contacts.asleep.contains_key(other)) {
            return;
        }
        for other in component {
            contacts.asleep.remove(other);
        }
        contacts.still.remove(&part);
    }
    let start = contacts.parts.len() as u32;
    contacts.parts.extend_from_slice(component);
    contacts.queued.push((part, start, component.len() as u32));
}

/// Whether a constraint in the Workspace attaches one of the parts.
pub(crate) fn constrained(state: &mut State, setup: &gravity::Setup, workspace: InstanceId, component: &[InstanceId]) -> bool {
    if !state.contacts.ends_found {
        state.contacts.ends_found = true;
        let mut ends = std::mem::take(&mut state.contacts.ends);
        ends.clear();
        for &class in &setup.holding {
            if state.dom.count_of_class(class) == 0 {
                continue;
            }
            let Some(slots) = state.dom.tracked_slots(class) else { continue };
            for &slot in slots {
                let Some(constraint) = state.dom.id_at_slot(slot) else { continue };
                if setup.enabled.is_some_and(|name| state.dom.boolean(constraint, name) == Some(false)) {
                    continue;
                }
                if !state.dom.is_descendant_of(constraint, workspace) {
                    continue;
                }
                for name in [setup.attachment0, setup.attachment1].into_iter().flatten() {
                    let attachment = state.dom.raw_get(constraint, name).and_then(Value::as_instance);
                    if let Some(part) = attachment.and_then(|attachment| state.dom.parent_of(attachment)) {
                        ends.insert(part);
                    }
                }
            }
        }
        state.contacts.ends = ends;
    }
    !state.contacts.ends.is_empty() && component.iter().any(|part| state.contacts.ends.contains(part))
}

/// A script moved the part `part`, set its velocity or pushed it: it wakes, and when it moved (`disturbs`) so does what sleeps
/// against it.
pub(crate) fn wake(state: &mut State, part: InstanceId, disturbs: bool) {
    if state.contacts.asleep.is_empty() {
        return;
    }
    state.contacts.asleep.remove(&part);
    state.contacts.still.remove(&part);
    if !disturbs {
        return;
    }
    let Some(setup) = state.gravity.setup.clone() else { return };
    let size = setup.size.and_then(|name| state.dom.raw_get(part, name)).and_then(frame::vector_of);
    let contacts = &mut state.contacts;
    let mut woken = std::mem::take(&mut contacts.woken);
    woken.clear();
    match size {
        Some(size) => {
            let at = frame::affine_of(state.dom.raw_get(part, setup.cframe));
            let m = at.matrix3;
            let half = size * 0.5;
            let reach = Vec3::new(
                m.x_axis.x.abs() * half.x + m.y_axis.x.abs() * half.y + m.z_axis.x.abs() * half.z,
                m.x_axis.y.abs() * half.x + m.y_axis.y.abs() * half.y + m.z_axis.y.abs() * half.z,
                m.x_axis.z.abs() * half.x + m.y_axis.z.abs() * half.y + m.z_axis.z.abs() * half.z,
            ) + Vec3::splat(0.1);
            let centre = Vec3::from(at.translation);
            let (lo, hi) = (centre - reach, centre + reach);
            woken.extend(contacts.asleep.iter().filter(|(_, (a, b))| a.cmple(hi).all() && lo.cmple(*b).all()).map(|(&other, _)| other));
        }
        None => {}
    }
    for other in &woken {
        contacts.asleep.remove(other);
        contacts.still.remove(other);
    }
    woken.clear();
    contacts.woken = woken;
}

/// Everything sleeping wakes (a model left the Workspace).
pub(crate) fn wake_all(state: &mut State) {
    state.contacts.asleep.clear();
    state.contacts.still.clear();
}

/// Whether anything sleeps.
pub(crate) fn sleeping(state: &State) -> bool {
    !state.contacts.asleep.is_empty()
}

/// A freed part is forgotten.
pub(crate) fn freed(state: &mut State, part: InstanceId) {
    let contacts = &mut state.contacts;
    contacts.asleep.remove(&part);
    contacts.still.remove(&part);
}

/// The solver's step over the assemblies gravity.rs queued: contacts where the frame starts, then the impulses and the moves.
pub fn step(engine: &Engine, g: Vec3, dt: f32) {
    // (the index takes in what moved or came since the last step, so contacts are found where the frame starts)
    broadphase::index_parts(engine);
    let hooks = engine.hooks.borrow();
    let mut state = engine.state.borrow_mut();
    let state = &mut *state;
    let Some(setup) = state.gravity.setup.clone() else { return };
    let mut c = std::mem::take(&mut state.contacts);
    run(engine, state, &hooks, &setup, &mut c, g, dt);
    c.queued.clear();
    c.parts.clear();
    c.bodies.clear();
    c.pieces.clear();
    c.points.clear();
    c.pairs.clear();
    c.near.clear();
    let held = c.owner.len();
    crate::dom::clear_map(&mut c.owner, held);
    state.contacts = c;
}

fn run(engine: &Engine, state: &mut State, hooks: &crate::Hooks, setup: &gravity::Setup, c: &mut Contacts, g: Vec3, dt: f32) {
    let reflection = &engine.reflection;
    std::mem::swap(&mut c.kept, &mut c.old_kept);
    std::mem::swap(&mut c.index, &mut c.old_index);
    c.kept.clear();
    c.index.clear();
    for index in 0..c.queued.len() {
        let (part, start, len) = c.queued[index];
        add_body(engine, state, setup, c, part, start, len);
    }
    find_pairs(engine, state, setup, c, dt);

    // islands: bodies that may meet this frame
    let count = c.bodies.len();
    c.link.clear();
    c.link.extend(0..count as u32);
    for index in 0..c.pairs.len() {
        let pair = &c.pairs[index];
        if pair.theirs != NONE {
            let (a, b) = (c.pieces[pair.k as usize].body, c.pieces[pair.theirs as usize].body);
            let (a, b) = (root(&mut c.link, a), root(&mut c.link, b));
            c.link[a as usize] = b;
        }
    }

    // contacts where the frame starts; an island where two bodies touch, or a body touches on its first frame, takes four steps
    // and finds its contacts again before each
    let mut hits = [Hit::default(); 8];
    for index in 0..c.pairs.len() {
        touch(state, setup, c, index, &mut hits);
    }
    c.deep.clear();
    c.deep.resize(count, false);
    for index in 0..c.points.len() {
        let point = &c.points[index];
        if point.b != NONE || c.bodies[point.a as usize].first {
            let island = root(&mut c.link, point.a);
            c.deep[island as usize] = true;
        }
    }
    for index in 0..count {
        let island = root(&mut c.link, index as u32);
        let body = &mut c.bodies[index];
        body.mode = if c.deep[island as usize] {
            Mode::Steps
        } else if body.touching {
            Mode::Once
        } else {
            Mode::Fly
        };
    }

    // bodies touching nothing fly as free flight does
    for index in 0..count {
        let body = &c.bodies[index];
        if body.mode != Mode::Fly {
            continue;
        }
        let (part, start, len) = (body.part, body.start as usize, body.len as usize);
        c.still.remove(&part);
        gravity::fly(state, reflection, hooks, setup, &c.parts[start..start + len], part, g, dt);
        if state.touches.listened > 0 {
            state.touches.moved.extend_from_slice(&c.parts[start..start + len]);
        }
    }

    // impulses since the last step
    for body in c.bodies.iter_mut().filter(|body| body.mode != Mode::Fly) {
        let (start, len) = (body.start as usize, body.len as usize);
        for other in &c.parts[start..start + len] {
            if let Some((push, twist)) = state.gravity.impulses.remove(other) {
                body.v += push * body.inv_mass;
                body.w += body.inv_inertia * twist;
            }
        }
    }

    let bodies = &c.bodies;
    c.points.retain(|point| bodies[point.a as usize].mode == Mode::Once);
    if !c.points.is_empty() {
        advance(c, Mode::Once, g, dt, PUSH);
    }
    if c.deep.contains(&true) {
        let h = dt / 4.0;
        let rate = 1.0 - (1.0 - PUSH).powf(0.25);
        for _ in 0..4 {
            for piece in &mut c.pieces {
                let body = &c.bodies[piece.body as usize];
                if body.mode == Mode::Steps {
                    let motion = Affine3A::from_rotation_translation(body.turn, body.at) * Affine3A::from_translation(-body.centre);
                    piece.solid.frame = motion * piece.frame;
                }
            }
            c.points.clear();
            for index in 0..c.pairs.len() {
                if c.bodies[c.pieces[c.pairs[index].k as usize].body as usize].mode == Mode::Steps {
                    touch(state, setup, c, index, &mut hits);
                }
            }
            for body in c.bodies.iter_mut().filter(|body| body.mode == Mode::Steps) {
                body.shove = Vec3::ZERO;
                body.twist = Vec3::ZERO;
            }
            advance(c, Mode::Steps, g, h, rate);
        }
    }

    // write back, and sleep what stayed slow
    for index in 0..count {
        let body = &c.bodies[index];
        if body.mode == Mode::Fly {
            continue;
        }
        let (part, start, len) = (body.part, body.start as usize, body.len as usize);
        let slow = body.v.length() < SLEEP_SPEED && body.w.length() < SLEEP_SPIN;
        let still = c.still.entry(part).or_default();
        *still = if slow { still.saturating_add(1) } else { 0 };
        let sleeps = *still >= SLEEP_FRAMES;
        let (v, w) = if sleeps { (Vec3::ZERO, Vec3::ZERO) } else { (body.v, body.w) };
        let component = &c.parts[start..start + len];
        gravity::place(state, reflection, hooks, setup, component, part, Some(body.centre), body.at - body.centre, body.turn, v, w);
        if state.touches.listened > 0 {
            state.touches.moved.extend_from_slice(component);
        }
        if sleeps {
            for &other in component {
                let solid = query::solid(state, engine, other);
                let (centre, reach) = query::world_reach(&solid);
                c.asleep.insert(other, (centre - reach, centre + reach));
            }
        }
    }
}

fn root(link: &mut [u32], mut at: u32) -> u32 {
    while link[at as usize] != at {
        link[at as usize] = link[link[at as usize] as usize];
        at = link[at as usize];
    }
    at
}

/// One step of `h` for the bodies in `mode` and the points in the list: gravity, the impulses, the move.
fn advance(c: &mut Contacts, mode: Mode, g: Vec3, h: f32, rate: f32) {
    let decay = (-gravity::SPIN_DECAY * h).exp();
    for body in c.bodies.iter_mut().filter(|body| body.mode == mode) {
        body.v += g * h;
        body.w *= decay;
    }
    for point in &c.points {
        let impulse = point.n * point.ln + point.t1 * point.lt1 + point.t2 * point.lt2;
        apply(&mut c.bodies, point, impulse);
    }
    // (back and forth, so no point's place in the list tips a body)
    let count = c.points.len();
    for pass in 0..VELOCITY_ITERATIONS {
        for at in 0..count {
            let index = if pass % 2 == 0 { at } else { count - 1 - at };
            solve_velocity(&mut c.bodies, &mut c.points[index], h);
        }
    }
    // (kept for the next step's points)
    let mut index = 0;
    while index < c.points.len() {
        let key = c.points[index].key;
        let from = c.kept.len() as u32;
        while index < c.points.len() && c.points[index].key == key {
            let point = &c.points[index];
            c.kept.push(Kept { at: point.at, ln: point.ln, lt: point.t1 * point.lt1 + point.t2 * point.lt2 });
            index += 1;
        }
        c.index.insert(key, (from, c.kept.len() as u32 - from));
    }
    for _ in 0..PUSH_ITERATIONS {
        for index in 0..c.points.len() {
            solve_push(&mut c.bodies, &mut c.points[index], rate, h);
        }
    }
    for body in c.bodies.iter_mut().filter(|body| body.mode == mode) {
        body.at += (body.v + body.pv) * h;
        body.shove += body.pv * h;
        let spin = body.w + body.pw;
        let angle = spin.length() * h;
        if angle > 0.0 {
            body.turn = (Quat::from_axis_angle(spin / spin.length(), angle) * body.turn).normalize();
        }
        body.twist += body.pw * h;
        body.pv = Vec3::ZERO;
        body.pw = Vec3::ZERO;
    }
}

/// The points of pair `index`, where its shapes are now.
fn touch(state: &State, setup: &gravity::Setup, c: &mut Contacts, index: usize, hits: &mut [Hit; 8]) {
    let pair = &c.pairs[index];
    let (k, other, theirs) = (pair.k, pair.other, pair.theirs);
    let solid = if theirs == NONE { pair.solid } else { c.pieces[theirs as usize].solid };
    let count = collide(&c.pieces[k as usize].solid, &solid, hits);
    if count > 0 {
        add_points(state, setup, c, k, (theirs != NONE).then_some(theirs), other, &solid, &hits[..count]);
    }
}

/// Lists an assembly as a body: its motion where the frame starts, its mass and its pieces.
fn add_body(engine: &Engine, state: &mut State, setup: &gravity::Setup, c: &mut Contacts, part: InstanceId, start: u32, len: u32) {
    let reflection = &engine.reflection;
    let first = !state.gravity.velocity.contains_key(&part);
    let read = |state: &State, name: Option<crate::NameId>| name.and_then(|name| state.dom.raw_get(part, name)).and_then(frame::vector_of);
    // (a first step reads what a script set, as free flight does)
    let (v, w) = if first {
        let v = read(state, setup.assembly_linear).filter(|v| *v != Vec3::ZERO).or_else(|| read(state, Some(setup.velocity))).unwrap_or(Vec3::ZERO);
        let w = read(state, setup.assembly_angular).filter(|w| *w != Vec3::ZERO).or_else(|| read(state, setup.rot_velocity)).unwrap_or(Vec3::ZERO);
        (v, w)
    } else {
        (state.gravity.velocity[&part], state.gravity.spin.get(&part).copied().unwrap_or(Vec3::ZERO))
    };
    let mass = if len == 1 {
        gravity::body_in(state, setup, &[part], &mut c.mass_parts)
    } else {
        let assembly = joints::assembly_parts(state, reflection, part);
        gravity::body_in(state, setup, &assembly, &mut c.mass_parts)
    };
    let inv_mass = if mass.mass > 0.0 { 1.0 / mass.mass } else { 0.0 };
    let inv_inertia = if mass.inertia.determinant().abs() > 1e-12 { mass.inertia.inverse() } else { Mat3::ZERO };
    let index = c.bodies.len() as u32;
    let first_piece = c.pieces.len() as u32;
    for at in start..start + len {
        let other = c.parts[at as usize];
        c.owner.insert(other, index);
        if state.dom.boolean(other, setup.can_collide) == Some(false) {
            continue;
        }
        c.pieces.push(piece(engine, state, setup, other, index));
    }
    c.bodies.push(Body {
        part,
        start,
        len,
        pieces: (first_piece, c.pieces.len() as u32),
        pairs: (0, 0),
        first,
        mode: Mode::Fly,
        inv_mass,
        inv_inertia,
        centre: mass.centre,
        at: mass.centre,
        turn: Quat::IDENTITY,
        v,
        w,
        v0: v,
        w0: w,
        pv: Vec3::ZERO,
        pw: Vec3::ZERO,
        shove: Vec3::ZERO,
        twist: Vec3::ZERO,
        touching: false,
    });
}

fn piece(engine: &Engine, state: &State, setup: &gravity::Setup, part: InstanceId, body: u32) -> Piece {
    let solid = query::solid(state, engine, part);
    let (centre, reach) = query::world_reach(&solid);
    Piece { part, body, solid, frame: solid.frame, surface: gravity::surface(state, setup, part), group: group(state, setup, part), lo: centre - reach, hi: centre + reach }
}

fn group(state: &State, setup: &gravity::Setup, part: InstanceId) -> f64 {
    match setup.collision_group_id.and_then(|name| state.dom.raw_get(part, name)) {
        Some(Value::Number(id)) => *id,
        _ => -1.0,
    }
}

/// The pairs that may meet this frame: each body's pieces, reached out by how far they move, against what the spatial index holds
/// near them. A sleeping body touched wakes and joins the list; one only near stays put.
fn find_pairs(engine: &Engine, state: &mut State, setup: &gravity::Setup, c: &mut Contacts, dt: f32) {
    let Some(world) = state.spatial.world(engine.world().workspace) else { return };
    let mut near = std::mem::take(&mut c.near);
    let mut hits = [Hit::default(); 8];
    let mut index = 0;
    while index < c.bodies.len() {
        let first_pair = c.pairs.len() as u32;
        let (from, to) = c.bodies[index].pieces;
        let (v, w) = (c.bodies[index].v, c.bodies[index].w);
        for k in from..to {
            let (lo, hi) = (c.pieces[k as usize].lo, c.pieces[k as usize].hi);
            if !(lo.is_finite() && hi.is_finite()) {
                continue;
            }
            let reach = Vec3::splat((v.length() + w.length() * (hi - lo).length() * 0.5) * dt + 0.1);
            near.clear();
            broadphase::visit_box(state, world, lo - reach, hi + reach, grid::UNANCHORED, |other, _| {
                near.push(other);
                true
            });
            for &other in &near {
                let owner = c.owner.get(&other).copied();
                if owner == Some(index as u32) || state.dom.boolean(other, setup.can_collide) == Some(false) {
                    continue;
                }
                let mine = &c.pieces[k as usize];
                if !crate::services::physics::ids_collide(engine, mine.group, group(state, setup, other)) {
                    continue;
                }
                let mine_part = mine.part;
                let theirs = match owner {
                    Some(owner) => {
                        let body = &c.bodies[owner as usize];
                        let Some(j) = (body.pieces.0..body.pieces.1).find(|&j| c.pieces[j as usize].part == other) else { continue };
                        // (an earlier body found it already)
                        let (from, to) = body.pairs;
                        if (owner as usize) < index && c.pairs[from as usize..to as usize].iter().any(|pair| pair.other == mine_part && c.pieces[pair.k as usize].part == other) {
                            continue;
                        }
                        j
                    }
                    None if c.asleep.contains_key(&other) => {
                        let solid = query::solid(state, engine, other);
                        if collide(&c.pieces[k as usize].solid, &solid, &mut hits) == 0 {
                            NONE
                        } else {
                            match wake_body(engine, state, setup, c, other) {
                                Some(j) => j,
                                None => continue,
                            }
                        }
                    }
                    None => NONE,
                };
                let solid = if theirs == NONE { query::solid(state, engine, other) } else { c.pieces[theirs as usize].solid };
                c.pairs.push(Pair { k, other, theirs, solid });
            }
        }
        c.bodies[index].pairs = (first_pair, c.pairs.len() as u32);
        index += 1;
    }
    near.clear();
    c.near = near;
}

/// Wakes the sleeping assembly of `part` and lists it as a body: its piece for `part`.
fn wake_body(engine: &Engine, state: &mut State, setup: &gravity::Setup, c: &mut Contacts, part: InstanceId) -> Option<u32> {
    let linked = joints::linked_parts_and_anchored_ready(state, &engine.reflection, part);
    let start = c.parts.len() as u32;
    c.parts.extend_from_slice(linked.as_slice());
    let len = c.parts.len() as u32 - start;
    for at in start..start + len {
        let other = c.parts[at as usize];
        c.asleep.remove(&other);
    }
    // (the part gravity lists it by: its first that the step lists, else this one)
    let listed = c.parts[start as usize..].iter().copied().find(|other| c.still.contains_key(other)).unwrap_or(part);
    add_body(engine, state, setup, c, listed, start, len);
    let (from, to) = c.bodies.last()?.pieces;
    (from..to).find(|&j| c.pieces[j as usize].part == part)
}

/// Contact points of piece `k` against piece `theirs` (or the static part `other`).
#[allow(clippy::too_many_arguments)]
fn add_points(state: &State, setup: &gravity::Setup, c: &mut Contacts, k: u32, theirs: Option<u32>, other: InstanceId, solid: &query::Solid, hits: &[Hit]) {
    let mine = &c.pieces[k as usize];
    let a = mine.body;
    let theirs_surface = match theirs {
        Some(j) => c.pieces[j as usize].surface,
        None => gravity::surface(state, setup, other),
    };
    let [fa, ea, fwa, ewa] = mine.surface;
    let [fb, eb, fwb, ewb] = theirs_surface;
    let friction = if fwa + fwb > 0.0 { (fa * fwa + fb * fwb) / (fwa + fwb) } else { (fa + fb) * 0.5 };
    let elasticity = if ewa + ewb > 0.0 { (ea * ewa + eb * ewb) / (ewa + ewb) } else { (ea + eb) * 0.5 };
    let b = theirs.map_or(NONE, |j| c.pieces[j as usize].body);
    // (a static part's own motion: a conveyor's velocity)
    let (static_at, static_v, static_w) = if b == NONE {
        let vector = |name: Option<crate::NameId>| name.and_then(|name| state.dom.raw_get(other, name)).and_then(frame::vector_of).unwrap_or(Vec3::ZERO);
        (frame::translation(&solid.frame), vector(Some(setup.velocity)), vector(setup.rot_velocity))
    } else {
        (Vec3::ZERO, Vec3::ZERO, Vec3::ZERO)
    };
    let key = (mine.part, other);
    let kept = match c.index.get(&key) {
        Some(&range) => Some((&c.kept, range)),
        None => c.old_index.get(&key).map(|&range| (&c.old_kept, range)),
    };
    let kept = kept.map(|(list, range)| (list.as_slice(), range));
    c.bodies[a as usize].touching = true;
    if b != NONE {
        c.bodies[b as usize].touching = true;
    }
    for hit in hits {
        let body_a = &c.bodies[a as usize];
        let ra = hit.p - body_a.at;
        let (rb, vb) = if b == NONE { (hit.p - static_at, static_v + static_w.cross(hit.p - static_at)) } else { (hit.p - c.bodies[b as usize].at, Vec3::ZERO) };
        let n = hit.n;
        let relative = velocity_at(&c.bodies, a, ra) - if b == NONE { vb } else { velocity_at(&c.bodies, b, rb) };
        let approach = relative.dot(n);
        // (the bounce is from the approach where the frame started)
        let then = |body: u32, r: Vec3| c.bodies[body as usize].v0 + c.bodies[body as usize].w0.cross(r);
        let before = (then(a, ra) - if b == NONE { vb } else { then(b, rb) }).dot(n);
        let bounce = if before < 0.0 { -elasticity * before } else { 0.0 };
        // (the tangents along the sliding, else any)
        let slide = relative - n * approach;
        let (t1, t2) = if slide.length_squared() > 1e-8 {
            let t1 = slide.normalize();
            (t1, n.cross(t1))
        } else {
            n.any_orthonormal_pair()
        };
        // (the impulses this point took last step start it off)
        let (ln, lt) = kept.and_then(|(list, (from, len))| list[from as usize..(from + len) as usize].iter().find(|kept| kept.at.distance_squared(hit.p) < 0.01)).map_or((0.0, Vec3::ZERO), |kept| (kept.ln, kept.lt));
        let mut point = Point { key, at: hit.p, a, b, n, ra, rb, vb, depth: hit.depth, bounce, friction, t1, t2, mn: 0.0, mt1: 0.0, mt2: 0.0, ln, lt1: lt.dot(t1), lt2: lt.dot(t2), lp: 0.0 };
        point.mn = effective_mass(&c.bodies, &point, n);
        point.mt1 = effective_mass(&c.bodies, &point, t1);
        point.mt2 = effective_mass(&c.bodies, &point, t2);
        c.points.push(point);
    }
}

fn velocity_at(bodies: &[Body], body: u32, r: Vec3) -> Vec3 {
    let body = &bodies[body as usize];
    body.v + body.w.cross(r)
}

fn effective_mass(bodies: &[Body], point: &Point, direction: Vec3) -> f32 {
    let part = |body: u32, r: Vec3| {
        if body == NONE {
            return 0.0;
        }
        let body = &bodies[body as usize];
        let arm = r.cross(direction);
        body.inv_mass + (body.inv_inertia * arm).dot(arm)
    };
    let total = part(point.a, point.ra) + part(point.b, point.rb);
    if total > 0.0 { 1.0 / total } else { 0.0 }
}

/// Applies `impulse` at the point: to `a` along it, to `b` against it.
fn apply(bodies: &mut [Body], point: &Point, impulse: Vec3) {
    let a = &mut bodies[point.a as usize];
    a.v += impulse * a.inv_mass;
    a.w += a.inv_inertia * point.ra.cross(impulse);
    if point.b != NONE {
        let b = &mut bodies[point.b as usize];
        b.v -= impulse * b.inv_mass;
        b.w -= b.inv_inertia * point.rb.cross(impulse);
    }
}

fn solve_velocity(bodies: &mut [Body], point: &mut Point, h: f32) {
    let relative = |bodies: &[Body], point: &Point| velocity_at(bodies, point.a, point.ra) - if point.b == NONE { point.vb } else { velocity_at(bodies, point.b, point.rb) };
    let vn = relative(bodies, point).dot(point.n);
    // (a corner still apart may close its gap this step)
    let target = if point.depth < 0.0 { point.depth / h } else { point.bounce };
    let total = (point.ln + point.mn * (target - vn)).max(0.0);
    let change = total - point.ln;
    point.ln = total;
    apply(bodies, point, point.n * change);
    let most = point.friction * point.ln;
    for second in [false, true] {
        let (t, mass, sum) = if second { (point.t2, point.mt2, point.lt2) } else { (point.t1, point.mt1, point.lt1) };
        let vt = relative(bodies, point).dot(t);
        let total = (sum - mass * vt).clamp(-most, most);
        let change = total - sum;
        if second { point.lt2 = total } else { point.lt1 = total }
        apply(bodies, point, t * change);
    }
}

/// The push that moves the overlap past SLOP out, `rate` of it this substep, without touching the velocity.
fn solve_push(bodies: &mut [Body], point: &mut Point, rate: f32, h: f32) {
    let moved = |body: u32, r: Vec3| if body == NONE { Vec3::ZERO } else { bodies[body as usize].shove + bodies[body as usize].twist.cross(r) };
    let gained = (moved(point.a, point.ra) - moved(point.b, point.rb)).dot(point.n);
    let left = point.depth - gained - SLOP;
    if left <= 0.0 && point.lp == 0.0 {
        return;
    }
    let target = rate * left.max(0.0) / h;
    let push = |bodies: &[Body], body: u32, r: Vec3| if body == NONE { Vec3::ZERO } else { bodies[body as usize].pv + bodies[body as usize].pw.cross(r) };
    let vn = (push(bodies, point.a, point.ra) - push(bodies, point.b, point.rb)).dot(point.n);
    let total = (point.lp + point.mn * (target - vn)).max(0.0);
    let change = total - point.lp;
    point.lp = total;
    let impulse = point.n * change;
    let a = &mut bodies[point.a as usize];
    a.pv += impulse * a.inv_mass;
    a.pw += a.inv_inertia * point.ra.cross(impulse);
    if point.b != NONE {
        let b = &mut bodies[point.b as usize];
        b.pv -= impulse * b.inv_mass;
        b.pw -= b.inv_inertia * point.rb.cross(impulse);
    }
}

/// A contact point: where, the normal from the second shape to the first, how deep.
#[derive(Clone, Copy, Default)]
struct Hit {
    p: Vec3,
    n: Vec3,
    depth: f32,
}

/// A convex shape's corners, faces (outward normal, corners in order) and edges.
#[derive(Clone, Copy)]
struct Poly {
    verts: [Vec3; 8],
    nv: usize,
    faces: [(Vec3, [u8; 4], u8); 6],
    nf: usize,
    edges: [(u8, u8); 12],
    ne: usize,
    dirs: [Vec3; 6],
    nd: usize,
}

const BOX_FACES: [(usize, f32, [u8; 4]); 6] = [(0, 1.0, [1, 3, 7, 5]), (0, -1.0, [0, 2, 6, 4]), (1, 1.0, [2, 3, 7, 6]), (1, -1.0, [0, 1, 5, 4]), (2, 1.0, [4, 5, 7, 6]), (2, -1.0, [0, 1, 3, 2])];
const BOX_EDGES: [(u8, u8); 12] = [(0, 1), (2, 3), (4, 5), (6, 7), (0, 2), (1, 3), (4, 6), (5, 7), (0, 4), (1, 5), (2, 6), (3, 7)];

/// A solid as a convex shape: a wedge's or corner wedge's hull, else its box (a cylinder's too, for now).
fn poly(solid: &query::Solid) -> Poly {
    let frame = &solid.frame;
    let axes = [Vec3::from(frame.matrix3.x_axis), Vec3::from(frame.matrix3.y_axis), Vec3::from(frame.matrix3.z_axis)];
    let mut shape = Poly { verts: [Vec3::ZERO; 8], nv: 0, faces: [(Vec3::ZERO, [0; 4], 0); 6], nf: 0, edges: [(0, 0); 12], ne: 0, dirs: [Vec3::ZERO; 6], nd: 0 };
    match solid.hull() {
        Some(hull) => {
            for (to, from) in shape.verts.iter_mut().zip(hull.vertices()) {
                *to = frame.transform_point3(*from);
            }
            shape.nv = hull.vertices().len();
            for face in hull.faces() {
                let corners = face.corners();
                let mut list = [0u8; 4];
                list[..corners.len()].copy_from_slice(corners);
                shape.faces[shape.nf] = (frame.transform_vector3(face.normal).normalize_or_zero(), list, corners.len() as u8);
                shape.nf += 1;
            }
            for &(a, b) in hull.edges() {
                shape.edges[shape.ne] = (a, b);
                shape.ne += 1;
                let direction = (shape.verts[b as usize] - shape.verts[a as usize]).normalize_or_zero();
                if shape.nd < 6 && !shape.dirs[..shape.nd].iter().any(|d| d.cross(direction).length_squared() < 1e-8) {
                    shape.dirs[shape.nd] = direction;
                    shape.nd += 1;
                }
            }
        }
        None => {
            let half = solid.half_extents();
            let centre = Vec3::from(frame.translation);
            for (corner, vertex) in shape.verts.iter_mut().enumerate() {
                let sign = |bit: usize| if corner & bit == 0 { -1.0 } else { 1.0 };
                *vertex = centre + axes[0] * (sign(1) * half.x) + axes[1] * (sign(2) * half.y) + axes[2] * (sign(4) * half.z);
            }
            shape.nv = 8;
            for (axis, sign, corners) in BOX_FACES {
                shape.faces[shape.nf] = (axes[axis] * sign, corners, 4);
                shape.nf += 1;
            }
            shape.edges = BOX_EDGES;
            shape.ne = 12;
            shape.dirs[..3].copy_from_slice(&axes);
            shape.nd = 3;
        }
    }
    shape
}

fn interval(shape: &Poly, axis: Vec3) -> (f32, f32) {
    shape.verts[..shape.nv].iter().fold((f32::INFINITY, f32::NEG_INFINITY), |(lo, hi), v| {
        let at = v.dot(axis);
        (lo.min(at), hi.max(at))
    })
}

/// How `a` and `b` touch (normal from b to a), into `out`: how many points.
fn collide(a: &query::Solid, b: &query::Solid, out: &mut [Hit; 8]) -> usize {
    use query::Shape::Ball;
    let centre = |solid: &query::Solid| frame::translation(&solid.frame);
    let hit = match (a.shape, b.shape) {
        (Ball(ra), Ball(rb)) => {
            let offset = centre(a) - centre(b);
            let distance = offset.length();
            if distance >= ra + rb {
                return 0;
            }
            let n = if distance > 1e-6 { offset / distance } else { Vec3::Y };
            Hit { p: centre(b) + n * (rb - (ra + rb - distance) * 0.5), n, depth: ra + rb - distance }
        }
        (Ball(radius), _) => match ball_poly(centre(a), radius, &poly(b)) {
            Some(hit) => hit,
            None => return 0,
        },
        (_, Ball(radius)) => match ball_poly(centre(b), radius, &poly(a)) {
            Some(hit) => Hit { n: -hit.n, ..hit },
            None => return 0,
        },
        _ => return polys(&poly(a), &poly(b), out),
    };
    out[0] = hit;
    1
}

/// A sphere against a convex shape: the point nearest its centre, the normal from the shape to the sphere.
fn ball_poly(c: Vec3, radius: f32, shape: &Poly) -> Option<Hit> {
    let mut best = (f32::NEG_INFINITY, 0);
    for (index, (normal, corners, _)) in shape.faces[..shape.nf].iter().enumerate() {
        let distance = normal.dot(c - shape.verts[corners[0] as usize]);
        if distance > best.0 {
            best = (distance, index);
        }
    }
    if best.0 >= radius {
        return None;
    }
    if best.0 <= 0.0 {
        // (the centre is inside: out through the nearest face)
        let n = shape.faces[best.1].0;
        let depth = radius - best.0;
        return Some(Hit { p: c - n * (best.0 + radius) * 0.5, n, depth });
    }
    let mut nearest = (f32::INFINITY, Vec3::ZERO);
    for (normal, corners, count) in &shape.faces[..shape.nf] {
        let corners = &corners[..*count as usize];
        let distance = normal.dot(c - shape.verts[corners[0] as usize]);
        if distance <= 0.0 {
            continue;
        }
        let projected = c - *normal * distance;
        let q = if inside_face(shape, *normal, corners, projected) {
            projected
        } else {
            let mut best = (f32::INFINITY, projected);
            for i in 0..corners.len() {
                let (p, q) = (shape.verts[corners[i] as usize], shape.verts[corners[(i + 1) % corners.len()] as usize]);
                let point = closest_on_segment(p, q, c);
                let gap = point.distance_squared(c);
                if gap < best.0 {
                    best = (gap, point);
                }
            }
            best.1
        };
        let gap = q.distance_squared(c);
        if gap < nearest.0 {
            nearest = (gap, q);
        }
    }
    let distance = nearest.0.sqrt();
    if distance >= radius || distance <= 1e-9 {
        return None;
    }
    let n = (c - nearest.1) / distance;
    Some(Hit { p: (nearest.1 + c - n * radius) * 0.5, n, depth: radius - distance })
}

fn inside_face(shape: &Poly, normal: Vec3, corners: &[u8], q: Vec3) -> bool {
    let (mut above, mut below) = (false, false);
    for i in 0..corners.len() {
        let (p, r) = (shape.verts[corners[i] as usize], shape.verts[corners[(i + 1) % corners.len()] as usize]);
        let side = (r - p).cross(normal).dot(q - p);
        above |= side > 1e-6;
        below |= side < -1e-6;
    }
    !(above && below)
}

fn closest_on_segment(a: Vec3, b: Vec3, p: Vec3) -> Vec3 {
    let ab = b - a;
    let length = ab.length_squared();
    if length <= 0.0 { a } else { a + ab * ((p - a).dot(ab) / length).clamp(0.0, 1.0) }
}

/// Where the least overlap came from
#[derive(Clone, Copy, PartialEq)]
enum Axis {
    FaceA,
    FaceB,
    Edge(usize, usize),
}

/// Two convex shapes by separating axes: the axis of least overlap (a face's, unless an edge pair's is clearly less), then the
/// incident face clipped against the reference face's sides, at most four points.
fn polys(a: &Poly, b: &Poly, out: &mut [Hit; 8]) -> usize {
    let mut best = (f32::INFINITY, Vec3::ZERO, Axis::FaceB);
    let test = |axis: Vec3, source: Axis, best: &mut (f32, Vec3, Axis)| -> bool {
        let (a0, a1) = interval(a, axis);
        let (b0, b1) = interval(b, axis);
        let (up, down) = (b1 - a0, a1 - b0);
        if up <= 0.0 || down <= 0.0 {
            return false;
        }
        let (depth, n) = if up <= down { (up, axis) } else { (down, -axis) };
        let better = match source {
            Axis::Edge(..) => depth < best.0 * 0.95 - 0.01,
            Axis::FaceA => depth < best.0 - 1e-4,
            Axis::FaceB => depth < best.0,
        };
        if better {
            *best = (depth, n, source);
        }
        true
    };
    for (normal, ..) in &b.faces[..b.nf] {
        if !test(*normal, Axis::FaceB, &mut best) {
            return 0;
        }
    }
    for (normal, ..) in &a.faces[..a.nf] {
        if !test(*normal, Axis::FaceA, &mut best) {
            return 0;
        }
    }
    for i in 0..a.nd {
        for j in 0..b.nd {
            let cross = a.dirs[i].cross(b.dirs[j]);
            if cross.length_squared() > 1e-6 && !test(cross.normalize(), Axis::Edge(i, j), &mut best) {
                return 0;
            }
        }
    }
    let (depth, n, source) = best;
    match source {
        Axis::Edge(i, j) => {
            // (the deepest edge of each along the pair's directions)
            let edge = |shape: &Poly, direction: Vec3, sign: f32| {
                let mut chosen = (f32::NEG_INFINITY, Vec3::ZERO, Vec3::ZERO);
                for &(p, q) in &shape.edges[..shape.ne] {
                    let (p, q) = (shape.verts[p as usize], shape.verts[q as usize]);
                    if (q - p).normalize_or_zero().cross(direction).length_squared() > 1e-6 {
                        continue;
                    }
                    let along = sign * (p + q).dot(n);
                    if along > chosen.0 {
                        chosen = (along, p, q);
                    }
                }
                (chosen.1, chosen.2)
            };
            let (p1, q1) = edge(a, a.dirs[i], -1.0);
            let (p2, q2) = edge(b, b.dirs[j], 1.0);
            let (on_a, on_b) = segments(p1, q1, p2, q2);
            out[0] = Hit { p: (on_a + on_b) * 0.5, n, depth };
            1
        }
        Axis::FaceA | Axis::FaceB => {
            // reference face on the shape the axis came from, incident face on the other
            let (reference, incident, facing) = if source == Axis::FaceB { (b, a, n) } else { (a, b, -n) };
            let pick = |shape: &Poly, toward: Vec3| (0..shape.nf).max_by(|&x, &y| shape.faces[x].0.dot(toward).total_cmp(&shape.faces[y].0.dot(toward))).unwrap_or(0);
            let (ref_normal, ref_corners, ref_count) = reference.faces[pick(reference, facing)];
            let (_, inc_corners, inc_count) = incident.faces[pick(incident, -facing)];
            let mut polygon = [Vec3::ZERO; 16];
            let mut count = inc_count as usize;
            for (to, &corner) in polygon.iter_mut().zip(&inc_corners[..count]) {
                *to = incident.verts[corner as usize];
            }
            let ref_corners = &ref_corners[..ref_count as usize];
            let middle = ref_corners.iter().map(|&corner| reference.verts[corner as usize]).sum::<Vec3>() / ref_corners.len() as f32;
            for i in 0..ref_corners.len() {
                let (p, q) = (reference.verts[ref_corners[i] as usize], reference.verts[ref_corners[(i + 1) % ref_corners.len()] as usize]);
                let mut side = ref_normal.cross(q - p);
                if side.dot(middle - p) > 0.0 {
                    side = -side;
                }
                count = clip(&mut polygon, count, side, side.dot(p));
                if count == 0 {
                    break;
                }
            }
            let plane = ref_normal.dot(reference.verts[ref_corners[0] as usize]);
            let mut found = 0;
            let mut candidates = [Hit::default(); 16];
            for &p in &polygon[..count] {
                let separation = ref_normal.dot(p) - plane;
                if separation < NEAR {
                    candidates[found] = Hit { p: p - ref_normal * separation * 0.5, n, depth: -separation };
                    found += 1;
                }
            }
            if found == 0 {
                // (nothing clipped: the incident shape's deepest corner)
                let deepest = incident.verts[..incident.nv].iter().copied().min_by(|x, y| x.dot(facing).total_cmp(&y.dot(facing))).unwrap_or(Vec3::ZERO);
                out[0] = Hit { p: deepest + facing * depth * 0.5, n, depth };
                return 1;
            }
            reduce(&candidates[..found], out)
        }
    }
}

/// Clips `polygon` (its first `count` corners) to `side . p <= offset`: how many corners are left.
fn clip(polygon: &mut [Vec3; 16], count: usize, side: Vec3, offset: f32) -> usize {
    let input = *polygon;
    let mut kept = 0;
    for i in 0..count {
        let (p, q) = (input[i], input[(i + 1) % count]);
        let (dp, dq) = (side.dot(p) - offset, side.dot(q) - offset);
        if dp <= 0.0 && kept < 16 {
            polygon[kept] = p;
            kept += 1;
        }
        if (dp < 0.0) != (dq < 0.0) && count > 1 && kept < 16 {
            polygon[kept] = p + (q - p) * (dp / (dp - dq));
            kept += 1;
        }
    }
    kept
}

/// At most four of the points: the deepest, the furthest from it, and the two that span the most area with them.
fn reduce(points: &[Hit], out: &mut [Hit; 8]) -> usize {
    if points.len() <= 4 {
        out[..points.len()].copy_from_slice(points);
        return points.len();
    }
    let first = (0..points.len()).max_by(|&x, &y| points[x].depth.total_cmp(&points[y].depth)).unwrap_or(0);
    let p0 = points[first].p;
    let second = (0..points.len()).max_by(|&x, &y| points[x].p.distance_squared(p0).total_cmp(&points[y].p.distance_squared(p0))).unwrap_or(0);
    let p1 = points[second].p;
    let n = points[0].n;
    let area = |i: usize| (p1 - p0).cross(points[i].p - p0).dot(n);
    let third = (0..points.len()).max_by(|&x, &y| area(x).total_cmp(&area(y))).unwrap_or(0);
    let fourth = (0..points.len()).min_by(|&x, &y| area(x).total_cmp(&area(y))).unwrap_or(0);
    let mut count = 0;
    for index in [first, second, third, fourth] {
        if !out[..count].iter().any(|hit| hit.p == points[index].p) {
            out[count] = points[index];
            count += 1;
        }
    }
    count
}

/// The nearest points of segments p1-q1 and p2-q2.
fn segments(p1: Vec3, q1: Vec3, p2: Vec3, q2: Vec3) -> (Vec3, Vec3) {
    let (d1, d2, r) = (q1 - p1, q2 - p2, p1 - p2);
    let (a, e, f) = (d1.dot(d1), d2.dot(d2), d2.dot(r));
    if a <= 1e-12 && e <= 1e-12 {
        return (p1, p2);
    }
    let (s, t) = if a <= 1e-12 {
        (0.0, (f / e).clamp(0.0, 1.0))
    } else {
        let c = d1.dot(r);
        if e <= 1e-12 {
            ((-c / a).clamp(0.0, 1.0), 0.0)
        } else {
            let b = d1.dot(d2);
            let denominator = a * e - b * b;
            let mut s = if denominator > 1e-12 { ((b * f - c * e) / denominator).clamp(0.0, 1.0) } else { 0.0 };
            let mut t = (b * s + f) / e;
            if t < 0.0 {
                t = 0.0;
                s = (-c / a).clamp(0.0, 1.0);
            } else if t > 1.0 {
                t = 1.0;
                s = ((b - c) / a).clamp(0.0, 1.0);
            }
            (s, t)
        }
    };
    (p1 + d1 * s, p2 + d2 * t)
}
