#!/usr/bin/env node
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { runBatch } from "../parity/run.mjs";
import { here, scenarios, reeRun, studio, digest } from "./scenario.mjs";
import { throughQueue } from "./capture.mjs";
import { atomic, budget, bytes, cacheDirectory, decode, readTruth, restoreCapture, saveCaptures, timingTakes } from "./truth.mjs";
import { parseTrace, compare, quantities } from "./trace.mjs";
import { performance as timePhysics } from "./performance.mjs";

const statuses = ["error", "diverged", "within-spread", "exact"];
const passes = status => ["exact", "within-spread"].includes(status);
const read = f => JSON.parse(fs.readFileSync(f, "utf8"));
const fmt = n => Number.isFinite(n) ? String(+n.toPrecision(4)) : "—";
const command = "node tools/physics/run.mjs";
const guide = [
	`${command} run                    Score all captured scenarios`,
	`${command} capture                Capture missing or stale scenarios twice`,
	`${command} explain group/name     Print the first difference side by side`,
	`${command} perf                   Time the performance scenarios`,
].join("\n");

function options(argv) {
	const opts = { names: [], takes: 2, workers: 4 };
	const verb = argv[0];
	if (["capture", "run", "score", "explain", "perf", "help"].includes(verb)) {
		argv = argv.slice(1);
		if (verb === "explain") {
			if (!argv[0] || argv[0].startsWith("--")) throw new Error(`Choose a scenario, e.g. ${command} explain seed/ball-drop`);
			opts.explain = argv[0];
			argv = argv.slice(1);
		} else if (verb !== "run" && verb !== "score") opts[verb] = true;
	}
	for (let i = 0; i < argv.length; i++) {
		const arg = argv[i];
		if (!arg.startsWith("--")) { opts.names.push(arg); continue; }
		const key = arg.slice(2);
		if (["perf", "capture", "ci", "pending", "help"].includes(key)) opts[key] = true;
		else if (["takes", "workers", "ree", "json", "explain", "out"].includes(key) && argv[i + 1] && !argv[i + 1].startsWith("--")) opts[key] = argv[++i];
		else throw new Error(`Invalid or incomplete option ${arg}. Run ${command} help for the accepted options.`);
	}
	for (const [key, min, max] of [["takes", 2, 100], ["workers", 1, 4]]) {
		opts[key] = Number(opts[key]);
		if (!Number.isSafeInteger(opts[key]) || opts[key] < min || opts[key] > max) throw new Error(`--${key} must be ${min} through ${max}`);
	}
	if (opts.pending && !opts.capture) throw new Error("--pending requires --capture");
	if (verb === "capture" && !opts.names.length) opts.pending = true;
	return opts;
}

function selected(all, names) {
	if (!names.length) return all;
	const set = new Set();
	for (const name of names) {
		let hits = all.filter(s => s.name === name || s.name.startsWith(name + "/"));
		if (!hits.length) {
			hits = all.filter(s => s.name.split("/").at(-1) === name);
			if (hits.length > 1) throw new Error(`ambiguous scenario ${name}; use group/name`);
		}
		if (!hits.length) throw new Error(`No scenario named ${name}. Use a path from tools/physics/scenarios, without .luau.`);
		for (const s of hits) set.add(s);
	}
	return [...set];
}

function capture(items, opts, scratch) {
	const cache = cacheDirectory();
	if (opts.perf) items = items.filter(s => s.tags.has("perf"));
	let restored = 0;
	if (opts.pending) items = items.filter(s => {
		try {
			const truth = readTruth(s, true);
			if ((opts.perf ? timingTakes(truth) : truth.takes).length >= opts.takes) return false;
		} catch { /* Missing or stale. */ }
		if (!restoreCapture(s, opts.takes, cache, opts.perf)) return true;
		restored++;
		return false;
	});
	if (restored) console.log(`Restored ${restored} measured scenarios from the local truth cache.`);
	if (!items.length) { console.log("All selected truth is current."); return; }
	const manifest = path.join(scratch, "capture.json");
	atomic(manifest, JSON.stringify({ names: items.map(s => s.name), takes: opts.takes, workers: opts.workers, scratch, timing: Boolean(opts.perf), ree: opts.ree && path.resolve(opts.ree) }));
	throughQueue(manifest, Boolean(opts.perf));
	const problems = read(path.join(scratch, "capture-errors.json"));
	for (const s of items) {
		if (problems[s.name]) continue;
		try { saveCaptures(s, scratch, opts.takes, cache); }
		catch (err) { problems[s.name] = err.message; }
	}
	if (Object.keys(problems).length) throw new Error(Object.entries(problems).map(([name, error]) => name + ": " + error).join("\n"));
	console.log(`${items.length} scenarios, ${opts.takes} takes each, ${bytes()} bytes of truth`);
}

function score(s, ran) {
	if (ran.errors.length) throw new Error([...ran.errors, ...ran.messages.filter(m => /error/i.test(m)).slice(0, 3)].join("\n"));
	const truth = readTruth(s), sides = {};
	for (const side of s.context === "loopback" ? ["server", "client"] : [s.context]) {
		const prefix = side + "> ";
		const lines = s.context === "loopback" ? ran.lines.filter(l => l.startsWith(prefix)).map(l => l.slice(prefix.length)) : ran.lines;
		const actual = parseTrace(lines.join("\n"), s.frames);
		sides[side] = compare(s, actual, decode(s, truth, side));
	}
	const results = Object.values(sides);
	const status = statuses.find(st => results.some(r => r.status === st));
	const first = Object.entries(sides).filter(([, r]) => r.first).map(([side, r]) => ({ side, ...r.first })).sort((a,b) => a.frame - b.frame)[0] ?? null;
	const aggregate = field => Object.fromEntries(Object.keys(results[0][field]).map(k => {
		const values = results.map(r => r[field][k]).filter(Number.isFinite);
		return [k, values.length ? Math.max(...values) : null];
	}));
	const events = Object.fromEntries(["matched", "missing", "extra"].map(k => [k, results.reduce((sum,r) => sum + r.events[k], 0)]));
	return { name: s.name, context: s.context, frames: s.frames, tags: [...s.tags], takes: truth.takes.length,
		status, first, max: aggregate("max"), final: aggregate("final"), spread: aggregate("spread"), events, sides };
}

export function regression(row, known, active, previouslyMatched = false) {
	if (known.matched.includes(row.name) || previouslyMatched) return !passes(row.status);
	if (Object.hasOwn(known.gaps, row.name)) return row.status === "error";
	return active && row.status === "error" && row.error !== "missing truth";
}

function order(a, b) {
	return statuses.indexOf(a.status) - statuses.indexOf(b.status) || (b.max?.position ?? 0) - (a.max?.position ?? 0) || a.name.localeCompare(b.name, "en");
}

function markdown(report) {
	const { totals, engine } = report;
	const out = ["# Physics scoreboard", "", `${report.rows.length} scenarios on Studio ${studio} and ree (${engine}, binary SHA-256 \`${report.build?.slice(0, 12) ?? "unavailable"}\`). ${totals.exact} exact, ${totals["within-spread"]} within spread, ${totals.diverged} diverged, ${totals.error} errors.`, "",
		"Errors are relative to Roblox take 1. Spread is the largest distance between Roblox takes. A dash means no measurement. The time ratio divides ree milliseconds per simulated second by Roblox’s. A diverged scene can do different work on the two engines.", "",
		"| Scenario | Status | Takes | First divergent frame | Max / final position error (studs) | Max rotation error (°) | Max velocity error (studs/s / rad/s) | Roblox position spread (studs) | Events matched / missing / extra | ree / Roblox time |",
		"| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |"];
	for (const r of report.rows) {
		const detail = r.error ? ` (${r.error.replace(/[\r\n|]/g, " ").slice(0, 120)})` : "";
		const events = r.events;
		out.push(`| ${r.name} | ${r.status}${detail} | ${r.takes ?? "—"} | ${r.first?.frame ?? "—"} | ${fmt(r.max?.position)} / ${fmt(r.final?.position)} | ${fmt(r.max?.rotation)} | ${fmt(r.max?.linear)} / ${fmt(r.max?.angular)} | ${fmt(r.spread?.position)} | ${events ? [events.matched, events.missing, events.extra].join(" / ") : "—"} | ${fmt(r.perf?.ratio)} |`);
	}
	return out.join("\n") + "\n";
}

function explain(r) {
	if (!r.first) { console.log(r.name, r.status, r.error ?? ""); return; }
	const d = r.first;
	console.log(`\n${r.name}, frame ${d.frame} (${d.side}), ${d.label}, ${d.field}`);
	if (d.outside?.length) console.log("Outside tolerance: " + d.outside.join(", "));
	const headers = ["quantity", "ree", ...d.roblox.map((_, i) => "Roblox " + (i + 1))];
	console.log(headers.join("\t"));
	if (d.field === "pose and velocities" || d.field === "humanoid") {
		const fields = quantities[d.field === "humanoid" ? "h" : "f"];
		fields.forEach((f,i) => console.log([f, ...[d.ree, ...d.roblox].map(v => v?.[i] ?? "absent")].join("\t")));
	} else console.log([d.field, d.ree, ...d.roblox].map(v => JSON.stringify(v)).join("\t"));
}

export function main(argv) {
	const opts = options(argv);
	if (opts.help) {
		console.log(guide + "\n\nOptions: --takes N, --workers 1..4, --ree executable, --out directory, --json file, --ci. Use --capture to retake the full selection.");
		return;
	}
	const all = scenarios(), items = selected(all, opts.explain ? [opts.explain] : opts.names);
	const scratch = fs.mkdtempSync(path.join(os.tmpdir(), "ree-physics-"));
	let keep = false;
	try {
		if (opts.capture) { capture(items, opts, scratch); console.log("Next: " + command); return; }
		if (opts.perf) {
			const needsTiming = items.filter(s => {
				if (!s.tags.has("perf")) return false;
				try { return timingTakes(readTruth(s)).length < opts.takes; } catch { return true; }
			});
			if (needsTiming.length) capture(needsTiming, { ...opts, pending: true }, scratch);
		}
		const ree = path.resolve(opts.ree || process.env.REE_BIN || path.join(here, "../../target/release", process.platform === "win32" ? "ree.exe" : "ree"));
		// Older launchers ignore unrecognized engine arguments. A launcher with the switch
		// validates its value before checking for the harness, even if its help text predates it.
		const probe = spawnSync(ree, ["run", "--physics", "detect"], { encoding: "utf8", windowsHide: true });
		if (probe.error) throw new Error(`Build ree with cargo build --release, or pass --ree <executable> (${probe.error.code})`);
		const diagnostic = probe.stdout + probe.stderr;
		const active = /--physics[^\n]*\bon\b[^\n]*\boff\b/i.test(diagnostic);
		if (!active && !/(--harness.*required|unknown.*--physics)/i.test(diagnostic)) throw new Error("Cannot identify the ree physics switch: " + diagnostic.trim());
		process.env.REE_PHYSICS = "1";
		const extra = active ? ["--physics", "on"] : [];
		fs.mkdirSync(path.join(scratch, "empty"));
		const previousFile = path.join(here, "scoreboard.json");
		const previous = fs.existsSync(previousFile) ? read(previousFile) : null;
		const build = opts.ci ? null : digest(fs.readFileSync(ree));
		const saved = new Map((previous?.build === build ? previous?.rows ?? [] : []).map(r => [r.name, r.perf]));
		const rows = [];
		// Cap the amount of JSON held by one process for large multi-body scenes.
		for (let i = 0; i < items.length; i += 32) {
			const batch = items.slice(i, i + 32);
			const runs = runBatch(ree, batch.map(s => reeRun(s, scratch, extra)));
			for (const [j, s] of batch.entries()) {
				const missing = [...new Set(runs[j].messages.filter(message => /\bmissing:|is not a valid member of/.test(message)))];
				try {
					const row = score(s, runs[j]);
					if (s.tags.has("perf") && (opts.perf || saved.get(s.name))) {
						const truth = readTruth(s);
						const key = digest(JSON.stringify([truth.studio, truth.scenarioHash, truth.preludeHash, timingTakes(truth)]));
						if (opts.perf) {
							try { row.perf = { ...timePhysics(s, truth, ree, scratch, extra), key }; }
							catch (error) { row.perf = { error: error.message, key }; }
						}
						else if (saved.get(s.name)?.key === key) row.perf = saved.get(s.name);
					}
					rows.push({ ...row, missing });
				} catch (err) { rows.push({ name: s.name, context: s.context, tags: [...s.tags], status: "error", error: err.message, missing }); }
			}
		}
		rows.sort(order);
		const totals = Object.fromEntries(statuses.map(st => [st, rows.filter(r => r.status === st).length]));
		const report = { studio, engine: active ? "physics on" : "legacy free flight", build, totals, rows };
		const worst = rows[0];
		console.log(`${rows.length} scenarios: ${totals.exact} exact, ${totals["within-spread"]} within spread, ${totals.diverged} diverged, ${totals.error} errors. Worst: ${worst?.name ?? "none"}${worst?.error ? " — " + worst.error : worst?.first ? " at frame " + worst.first.frame + ", max " + fmt(worst.max.position) + " studs" : ""}.`);
		if (opts.explain) explain(rows[0]);
		if (opts.json) atomic(path.resolve(opts.json), JSON.stringify(report) + "\n");
		if (opts.out || (!opts.ci && !opts.explain && !opts.names.length && !opts.json)) {
			const out = path.resolve(opts.out || here);
			atomic(path.join(out, "scoreboard.md"), markdown(report));
			atomic(path.join(out, "scoreboard.json"), JSON.stringify(report) + "\n");
		}
		const timingErrors = rows.filter(r => r.perf?.error);
		if (opts.perf) for (const r of rows.filter(r => r.perf)) {
			if (r.perf.error) console.error(`${r.name} timing failed: ${r.perf.error}`);
			else console.log(`${r.name}: ${fmt(r.perf.ratio)}× Roblox (${fmt(r.perf.reeMs)} / ${fmt(r.perf.robloxMs)} ms per simulated second)${r.perf.reason ? " — " + r.perf.reason : ""}`);
		}
		if (!argv.length) console.log("\n" + guide);
		if (opts.ci) {
			const known = read(path.join(here, "known.json"));
			const previouslyMatched = new Set((previous?.rows ?? []).filter(r => passes(r.status)).map(r => r.name));
			const missing = [...new Set([...known.matched, ...Object.keys(known.gaps), ...previouslyMatched])].filter(name => !all.some(s => s.name === name));
			const failed = rows.filter(r => regression(r, known, active, previouslyMatched.has(r.name)));
			if (failed.length || missing.length || bytes() > budget) throw new Error(`physics regression: ${[...failed.map(r => r.name), ...missing].join(", ")} (truth ${bytes()} bytes)`);
		} else if (totals.error || (opts.perf && timingErrors.length)) process.exitCode = 1;
		if (!opts.ci && worst) {
			const missing = rows.find(r => /^(missing|stale) truth/.test(r.error ?? ""));
			const next = missing ? " capture " + missing.name : timingErrors.length ? " perf " + timingErrors[0].name : worst.first && !opts.explain ? " explain " + worst.name : " run";
			console.log("Next: " + command + next);
		}
	} catch (error) {
		if (opts.capture || (opts.perf && fs.existsSync(path.join(scratch, "capture.json")))) {
			keep = true;
			throw new Error(`${error.message}\nCapture diagnostics: ${scratch}`);
		}
		throw error;
	} finally {
		// mkdtemp above created this folder solely for this invocation.
		if (!keep && path.dirname(fs.realpathSync(scratch)) === fs.realpathSync(os.tmpdir())) fs.rmSync(scratch, { recursive: true, force: true, maxRetries: 5, retryDelay: 100 });
	}
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
	const args = process.argv.slice(2);
	try { main(args); } catch (error) {
		console.error(error.message);
		if (!args.length) console.error("\n" + guide);
		process.exitCode = 1;
	}
}
