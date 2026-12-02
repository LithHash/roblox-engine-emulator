import assert from "node:assert/strict";
import test from "node:test";
import { studio, preludeHash } from "./scenario.mjs";
import { parseTrace, compare } from "./trace.mjs";
import { decode, expandFixture, fixture, serializeFixture } from "./truth.mjs";
import { regression } from "./run.mjs";
import { timingWindow } from "./performance.mjs";
import { frameCadence } from "./capture.mjs";

const s = { name: "test/cube", context: "server", frames: 2, tags: new Set(), hash: "fixture" };
const row = (frame, x = 0, sign = 1) => `f${frame} cube ${x} 0 0 0 0 0 ${sign} 0 0 0 0 0 0`;
const lines = values => [...values, "PH-END " + values.length].join("\n");
const trace = (values, frames = 2) => parseTrace(lines(values), frames);
const cube = x => [row(0), row(1, x), row(2, x)];

test("complete frames, finite values and a counted footer are required", () => {
	assert.throws(() => parseTrace(row(0), 2), /footer/);
	assert.throws(() => trace([row(0), row(2)]), /missing/);
	assert.throws(() => trace([row(0), row(0), row(2)]), /duplicate/);
	assert.throws(() => trace([row(0), row(1).replace("0 0", "nan 0"), row(2)]), /finite/);
	assert.throws(() => trace(["PH-PERF 1 0.001 0.016 unavailable", ...cube(1)]), /performance/);
});

test("float rounding, quaternion sign, spread and the first divergent quantity", () => {
	const a = trace(cube(1)), b = trace(cube(3));
	assert.equal(compare(s, trace([row(0), row(1, 1 + 2 ** -23, -1), row(2, 1)]), [a,a]).status, "exact");
	assert.equal(compare(s, trace(cube(2)), [a,b]).status, "within-spread");
	const result = compare(s, trace(cube(4)), [a,b]);
	assert.equal(result.status, "diverged");
	assert.equal(result.first.frame, 1);
	assert.equal(result.items.cube.max.position, 3);
	assert.equal(result.items.cube.final.position, 3);
	assert.equal(result.items.cube.spread.position, 2);
});

test("events preserve multiplicity and align an omitted early firing", () => {
	const part = cube(0);
	const a = trace([...part, "e0 touch floor", "e2 touch floor"]);
	const b = trace([...part, "e2 touch floor", "e2 touch wall"]);
	const result = compare(s, b, [a,a]);
	assert.deepEqual(result.events, { matched: 1, missing: 1, extra: 1 });
	assert.equal(result.first.frame, 0);
	assert.deepEqual(result.eventDetails.find(e => e.value === "floor").offsets, [0]);
	const mid = trace([...part, "e1 touch floor"]);
	assert.equal(compare(s, mid, [trace([...part, "e0 touch floor"]), trace([...part, "e2 touch floor"])]).status, "within-spread");
	const clock = dt => trace([...part, "e1 clock 1 " + dt]);
	assert.equal(compare(s, clock(0.016), [clock(0.015), clock(0.017)]).status, "within-spread");
	assert.equal(compare(s, clock(0.018), [clock(0.015), clock(0.017)]).first.field, "event payload");
});

test("a missing note, extra part or humanoid state difference cannot pass", () => {
	const a = trace([...cube(0), "n1 grounded true"]);
	assert.equal(compare(s, trace(cube(0)), [a,a]).status, "diverged");
	const h = value => trace([0,1,2].map(n => `h${n} rig ${value} Air 0 0 0 false`));
	assert.equal(compare(s, h("Jumping"), [h("Running"),h("Running")]).first.field, "humanoid");
	assert.equal(compare(s, trace(cube(0)), [h("Running"),h("Running")]).status, "diverged");
	const control = ["n0 control ready"];
	const notes = compare(s, trace([...control, "n1 value 4"]), [trace(control), trace([...control, "n1 value 2"])]);
	assert.equal(notes.max.position, null);
	assert.deepEqual(notes.first.roblox, [null, "2"]);
});

test("chaotic scenes compare movement, final positions, settling and speed statistics", () => {
	const scene = { ...s, frames: 8, tags: new Set(["chaotic"]) };
	const path = (x, last = 0) => trace(Array.from({ length: 9 }, (_, i) => row(i, i === 1 ? x : i === 8 ? last : 0)), 8);
	const a = path(1);
	const sameOutcome = compare(scene, path(-1), [a,a]);
	assert.equal(sameOutcome.status, "exact");
	assert.equal(sameOutcome.items.cube.firstFrame, null);
	assert.equal(sameOutcome.items.cube.trajectoryFirstFrame, 1);
	assert.equal(compare(scene, path(0), [a,a]).status, "diverged");
	assert.equal(compare(scene, path(-1, 2), [a,a]).first.frame, 8);
	const gone = x => trace([row(0), row(1, x), ...Array.from({ length: 7 }, (_, i) => `f${i + 2} cube gone`)], 8);
	const differentMovement = compare(scene, gone(2), [gone(0),gone(0)]);
	assert.equal(differentMovement.first.field, "moved");
	assert.equal(differentMovement.items.cube.firstFrame, 8);
});

test("compact fixtures round trip distinct takes, disappearances, late traces and events", () => {
	const a = [...cube(1), "f1 late gone", "f2 late gone", "n2 result true", "e1 touch floor"];
	const b = [...cube(2), "f1 late gone", "f2 late gone", "n2 result false"];
	const raw = arr => ({ studio, preludeHash, hash: s.hash, sides: { server: lines(arr) } });
	const data = fixture(s, [raw(a),raw(b),raw(a)]);
	assert.equal(data.traces.length, 2);
	const [first, second] = decode(s, JSON.parse(JSON.stringify(data)), "server");
	for (const [original, stored] of [[trace(a),first], [trace(b),second]]) {
		for (const key of ["items","events","notes"]) assert.deepEqual(stored[key], original[key]);
	}
	assert.throws(() => fixture(s, [raw(a), {...raw(b), hash:"old"}]), /keys differ/);
	const large = { ...data, columns: [...data.columns, Array.from({ length: 24000 }, (_, i) => i), "Running"] };
	const saved = JSON.parse(serializeFixture(large));
	assert.equal(saved.columns.at(-1), "Running");
	assert.equal(saved.columns.at(-2), null);
	assert.deepEqual(expandFixture(saved), large);
	assert.throws(() => expandFixture({ ...saved, columns: [] }), /numeric truth/);
});

test("CI protects earlier matches and rejects a failed capture of a known gap", () => {
	const known = { matched: ["flight"], gaps: { drop: "contact" } };
	assert.equal(regression({ name: "flight", status: "diverged" }, known, false), true);
	assert.equal(regression({ name: "drop", status: "error", error: "stale truth" }, known, true), true);
	assert.equal(regression({ name: "drop", status: "diverged" }, known, true), false);
	assert.equal(regression({ name: "new", status: "diverged" }, known, true), false);
	assert.equal(regression({ name: "scored", status: "diverged" }, known, true, true), true);
	assert.equal(regression({ name: "new", status: "error", error: "stale truth" }, known, true), true);
	assert.equal(regression({ name: "new", status: "diverged" }, known, false), false);
});

test("the native timing window excludes setup and settling, and counts skipped steps", () => {
	const scene = { ...s, frames: 4, perfFrom: 3 };
	const summary = { fps: 60, output: [
		{ kind: "print", message: "PH-FRAME 3", time: 24 / 60 }, { kind: "print", message: "PH-FRAME 4", time: 25 / 60 },
	], physicsTiming: { frames: [22,23,24,25].map(frame => ({ frame, dt: 1 / 60, wallNs: frame, skipped: frame === 23 })) } };
	const sample = timingWindow(scene, summary);
	assert.deepEqual([sample.first, sample.last, sample.frames, sample.skipped], [23,24,2,1]);
	assert.equal(sample.wall.server, 47 / 1e6);
	assert.equal(sample.simulated, 2 / 60);
	summary.physicsTiming.frames.splice(1,1);
	assert.throws(() => timingWindow(scene, summary), /incomplete/);
	const captured = lines(["n0 control 0", "PH-PERF 3 0.001 0.016 0.001 0 0 60", "PH-PERF 4 0.001 0.016 0.001 0 1 60"]) + "\nPH-TIME 0.002 0.032 2";
	assert.equal(parseTrace(captured, 4, 3).timing.from, 3);
	assert.throws(() => parseTrace(captured, 4, 1));
});

test("shared captures keep every PostSimulation delta and identify a slow take", () => {
	const atLimit = frameCadence("0.0166666675,0 0.0333333351,0.05", 2);
	assert.deepEqual(atLimit.dt, [0.0166666675, 0.0333333351]);
	assert.equal(atLimit.slow, null);
	assert.equal(frameCadence("0.0375000015,0.03", 1).slow.frame, 1);
	assert.equal(frameCadence("0.0166666675,0.051", 1).slow.frame, 1);
	assert.throws(() => frameCadence("0.016,0.016", 2), /deltas/);
	assert.throws(() => frameCadence("nan,0.016", 1), /invalid/);
});
