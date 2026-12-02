import fs from "node:fs";
import path from "node:path";
import { spawnSync } from "node:child_process";
import { runBatch } from "../parity/run.mjs";
import { reeRun } from "./scenario.mjs";
import { timingTakes } from "./truth.mjs";

export function median(values) {
	const sorted = [...values].sort((a, b) => a - b);
	const middle = Math.floor(sorted.length / 2);
	return sorted.length % 2 ? sorted[middle] : (sorted[middle - 1] + sorted[middle]) / 2;
}

function withWallProfile(file, run) {
	const options = { RUR_LUAU_PROFILE: file, RUR_LUAU_PROFILE_CLOCK: "host", RUR_LUAU_PROFILE_UNIT: "ms" };
	const saved = new Map(Object.keys(options).map(key => [key, process.env[key]]));
	Object.assign(process.env, options);
	try { return run(); }
	finally {
		for (const [key, value] of saved) {
			if (value === undefined) delete process.env[key];
			else process.env[key] = value;
		}
	}
}

export function timingWindow(s, summary) {
	const marks = summary.output.filter(e => e.kind === "print" && /^PH-FRAME \d+$/.test(e.message));
	const at = n => marks.find(e => e.message === "PH-FRAME " + n);
	if (!at(s.perfFrom) || !at(s.frames)) throw new Error("ree omitted a physics timing window boundary");
	// A PostSimulation print timestamps the end of the zero-based scheduler step.
	const first = Math.round(at(s.perfFrom).time * summary.fps) - 1;
	const last = Math.round(at(s.frames).time * summary.fps) - 1;
	const frames = summary.physicsTiming.frames.filter(f => f.frame >= first && f.frame <= last);
	if (frames.length !== s.frames - s.perfFrom + 1 || last - first + 1 !== frames.length) throw new Error("ree physics timing window is incomplete");
	let ns = 0, simulated = 0, skipped = 0;
	for (const [i, f] of frames.entries()) {
		if (f.frame !== first + i || !(f.dt > 0) || !Number.isSafeInteger(f.wallNs) || f.wallNs < 0 || typeof f.skipped !== "boolean") throw new Error("invalid ree physics timing sample");
		ns += f.wallNs; simulated += f.dt;
		if (f.skipped) skipped++;
	}
	return { wall: { [s.context]: ns / 1e6 }, simulated, frames: frames.length, skipped, first, last, repeats: 1 };
}

function nativeSample(s, ree, scratch, extra) {
	const run = reeRun(s, scratch, extra, 1, "timing");
	fs.writeFileSync(run.harness, run.text);
	const result = spawnSync(ree, ["run", "--harness", run.harness, ...run.args], {
		env: { ...process.env, REE_PHYSICS_TIMING: "1" }, encoding: "utf8", windowsHide: true,
		timeout: 300_000, maxBuffer: 128 * 1024 * 1024,
	});
	if (result.error || result.status !== 0) throw result.error || new Error("ree timing failed: " + result.stderr.slice(-500));
	const summary = JSON.parse(result.stdout.trim().split("\n").at(-1));
	if (!summary.done) throw new Error("ree timing run did not finish");
	return summary.physicsTiming ? timingWindow(s, summary) : null;
}

export function performance(s, truth, ree, scratch, extra) {
	const byTake = timingTakes(truth).map(take => {
		const times = Object.values(take).map(v => v.timing);
		if (times.some(t => !t || !(t.simulated > 0) || !(t.wall > 0))) throw new Error("capture has no complete physics timing");
		// In paired play the two real processes overlap. Their per-role times are retained separately.
		return Object.fromEntries(Object.entries(take).map(([side, { timing: t }]) => [side, { ...t, msPerSecond: 1000 * t.wall / t.simulated }]));
	});
	if (byTake.length < 2) throw new Error("Capture two exclusive timing takes with capture --perf");
	const sides = Object.keys(byTake[0]);
	const windowFrames = s.frames - s.perfFrom + 1;
	let sequence = 0;
	function sample(repeats) {
		const wall = Object.fromEntries(sides.map(side => [side, 0]));
		// Paired repetitions get fresh connected worlds. Single-role scenarios reset their own
		// scene between repetitions in one process. The counters only run in the declared window.
		const launches = s.context === "loopback" ? repeats : 1;
		for (let i = 0; i < launches; i++) {
			const file = path.join(scratch, `perf-${sequence++}.folded`);
			const [ran] = withWallProfile(file, () => runBatch(ree, [reeRun(s, scratch, extra, repeats / launches, true)]));
			if (ran.errors.length) throw new Error([...ran.errors, ...ran.messages].join(", "));
			for (const line of fs.readFileSync(file, "utf8").split(/\r?\n/)) {
				const match = /^physics-(server|client);\(ree engine step: physics\) (\d+)$/.exec(line);
				if (match && Object.hasOwn(wall, match[1])) wall[match[1]] += Number(match[2]);
			}
		}
		return { wall, simulated: windowFrames * repeats / 60, repeats };
	}
	const exact = extra.includes("--physics") && s.context !== "loopback" ? nativeSample(s, ree, scratch, extra) : null;
	let samples, method;
	if (exact) {
		samples = [exact, nativeSample(s, ree, scratch, extra), nativeSample(s, ree, scratch, extra)];
		method = "host physics step / PreSimulation–PostSimulation";
	} else {
		const limit = s.context === "loopback" ? 64 : Math.max(2, Math.min(512, Math.floor(65000 / s.frames)));
		let repeats = 2;
		let first = sample(repeats);
		while (Math.min(...Object.values(first.wall)) < 5 && repeats < limit) {
			repeats = Math.min(limit, repeats * 2);
			first = sample(repeats);
		}
		samples = [first, sample(repeats), sample(repeats)];
		method = "sampled physics zone / PreSimulation–PostSimulation";
	}
	const bySide = {};
	for (const side of sides) {
		const reeTimes = samples.map(t => t.wall[side] / t.simulated);
		const robloxTimes = byTake.map(t => t[side].msPerSecond);
		const reeMs = median(reeTimes), robloxMs = median(robloxTimes);
		bySide[side] = { reeMs, robloxMs, ratio: reeMs > 0 ? reeMs / robloxMs : null,
			reeRange: [Math.min(...reeTimes), Math.max(...reeTimes)], robloxRange: [Math.min(...robloxTimes), Math.max(...robloxTimes)] };
	}
	const primary = bySide[s.context === "loopback" ? "server" : s.context];
	return { ...primary, byTake, bySide, samples, method,
		...(primary.ratio == null ? { reason: "below profiler resolution" } : {}) };
}
