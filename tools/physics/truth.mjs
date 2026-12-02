import fs from "node:fs";
import path from "node:path";
import { randomUUID } from "node:crypto";
import { gunzipSync } from "node:zlib";
import { packColumns, unpackColumns } from "./columns.mjs";
import { here, studio, preludeHash, digest } from "./scenario.mjs";
import { parseTrace } from "./trace.mjs";

export const expected = path.join(here, "expected");
export const budget = 20_000_000;
const format = 1;
const compressionThreshold = 2048;
export const truthPath = s => path.join(expected, s.name + ".json");
const read = file => JSON.parse(fs.readFileSync(file, "utf8"));

export function cacheDirectory() {
	if (process.env.REE_PHYSICS_TRUTH_CACHE) return process.env.REE_PHYSICS_TRUTH_CACHE;
	return null;
}

export function atomic(file, data) {
	fs.mkdirSync(path.dirname(file), { recursive: true });
	const temp = file + "." + randomUUID() + ".tmp";
	fs.writeFileSync(temp, data, { flag: "wx" });
	fs.renameSync(temp, file);
}

export function bytes(dir = expected) {
	if (!fs.existsSync(dir)) return 0;
	return fs.readdirSync(dir, { withFileTypes: true }).reduce((sum, e) => {
		const file = path.join(dir, e.name);
		return sum + (e.isDirectory() ? bytes(file) : fs.statSync(file).size);
	}, 0);
}

// Numeric columns stay readable in the fixture. A scalar repeats for the whole span;
// [value, count] within a column repeats one value. Columns shared by two takes are kept once.
function pack(values) {
	if (values.every(v => v === values[0])) return values[0];
	const packed = [];
	for (let i = 0; i < values.length;) {
		let end = i + 1;
		while (end < values.length && values[end] === values[i]) end++;
		if (end - i >= 3) packed.push([values[i], end - i]);
		else for (let j = i; j < end; j++) packed.push(values[i]);
		i = end;
	}
	return packed;
}
function unpack(column, n) {
	if (!Array.isArray(column)) return Array(n).fill(column);
	const result = [];
	for (const item of column) {
		if (Array.isArray(item)) {
			if (!Number.isSafeInteger(item[1]) || item[1] < 1 || item[1] > n - result.length) throw new Error("invalid repeated truth column");
			for (let i = 0; i < item[1]; i++) result.push(item[0]);
		} else result.push(item);
	}
	if (result.length !== n) throw new Error("truth column length differs from its span");
	return result;
}

export function fixture(s, captures) {
	if (captures.length < 2) throw new Error("at least two takes are required");
	const columns = [], byColumn = new Map(), traces = [], byTrace = new Map();
	function column(values) {
		const c = pack(values);
		const key = JSON.stringify(c);
		if (!byColumn.has(key)) { byColumn.set(key, columns.length); columns.push(c); }
		return byColumn.get(key);
	}
	function encode(t) {
		const items = [...t.items].map(([label, { kind, rows }]) => {
			const values = [...rows.values()], spans = [];
			for (let i = 0; i < values.length;) {
				let end = i + 1;
				while (end < values.length && Boolean(values[i]) === Boolean(values[end])) end++;
				const rows = values.slice(i, end);
				spans.push(values[i] ? [end - i, ...values[i].map((_, j) => column(rows.map(r => r[j])))] : [end - i]);
				i = end;
			}
			return [label, kind, rows.keys().next().value, spans];
		});
		const trace = { items, events: [...t.events], notes: [...t.notes] };
		const key = digest(JSON.stringify(trace));
		if (!byTrace.has(key)) { byTrace.set(key, traces.length); traces.push(trace); }
		return byTrace.get(key);
	}
	const takes = captures.map(raw => {
		if (raw.studio !== studio || raw.hash !== s.hash || raw.preludeHash !== preludeHash) throw new Error("capture and checkout keys differ");
		const sides = s.context === "loopback" ? ["server", "client"] : [s.context];
		return Object.fromEntries(sides.map(side => {
			const t = parseTrace(raw.sides[side], s.frames, s.perfFrom);
			if (s.tags.has("perf") && raw.mode !== "trace" && !t.timing) throw new Error("missing exclusive performance sample");
			const clock = raw.cadence?.[side];
			if (raw.mode && (!clock || clock.dt.length !== s.frames || clock.wall.length !== s.frames || (raw.mode === "trace" && clock.slow)))
				throw new Error("incomplete or slow shared PostSimulation cadence");
			const timing = t.timing && { ...t.timing };
			if (timing && t.samples.every(row => row.length === 7)) {
				const avg = i => t.samples.reduce((sum, row) => sum + row[i], 0) / t.samples.length;
				const moving = t.samples.map(row => row[5]);
				Object.assign(timing, { statsStep: avg(3), contacts: avg(4), moving: avg(5), minMoving: Math.min(...moving), maxMoving: Math.max(...moving), fps: avg(6) });
			}
			return [side, { trace: encode(t), ...(timing ? { timing } : {}),
				...(clock ? { cadence: { dtColumn: column(clock.dt), maxDt: Math.max(...clock.dt), maxWall: Math.max(...clock.wall) } } : {}) }];
		}));
	});
	return { format, studio, scenarioHash: s.hash, preludeHash, ...(captures[0].mode ? { captureMode: captures[0].mode } : {}), columns, traces, takes };
}

export function timingTakes(truth) {
	if (truth.timingTakes) return truth.timingTakes;
	if (truth.captureMode === "trace" || !truth.takes.every(t => Object.values(t).every(v => v.timing))) return [];
	return truth.takes.map(take => Object.fromEntries(Object.entries(take).map(([side, { timing }]) => [side, { timing }])));
}

const numericColumn = column => Array.isArray(column) && column.every(v =>
	Number.isFinite(v) || (Array.isArray(v) && v.length === 2 && Number.isFinite(v[0]) && Number.isSafeInteger(v[1]) && v[1] > 0));

// Labels, events, notes and categories stay readable. The 64 two-take games fixtures used
// 6.95 MB before encoding numeric columns and about 2.21 MB with their exact decimals restored.
export function serializeFixture(truth) {
	const plain = JSON.stringify(truth) + "\n";
	if (truth.numericStorage === "plain" || Buffer.byteLength(plain) < compressionThreshold) return plain;
	const packed = packColumns(truth.columns);
	if (!packed) return plain;
	const compressed = JSON.stringify({ ...truth, format: 2, ...packed }) + "\n";
	return Buffer.byteLength(compressed) < 0.9 * Buffer.byteLength(plain) ? compressed : plain;
}

export function expandFixture(raw) {
	if (raw.format === 2) {
		const { floatColumns, ...truth } = raw;
		return { ...truth, format, columns: unpackColumns(truth.columns, floatColumns) };
	}
	if (!Object.hasOwn(raw, "gzipNumericColumns")) return raw;
	const { gzipNumericColumns, ...truth } = raw;
	const numeric = JSON.parse(gunzipSync(Buffer.from(gzipNumericColumns, "base64"), { maxOutputLength: 256 * 1024 * 1024 }));
	if (!Array.isArray(numeric) || !numeric.every(numericColumn) || truth.columns.filter(c => c === null).length !== numeric.length)
		throw new Error("invalid compressed numeric truth columns");
	let next = 0;
	truth.columns = truth.columns.map(column => column === null ? numeric[next++] : column);
	return truth;
}

export function readTruth(s, compact = false) {
	const file = truthPath(s);
	if (!fs.existsSync(file)) throw new Error("missing truth");
	const truth = read(file);
	if (![format, 2].includes(truth.format) || truth.studio !== studio || truth.scenarioHash !== s.hash || truth.preludeHash !== preludeHash)
		throw new Error(`stale truth (captured Studio ${truth.studio}, scenario ${truth.scenarioHash?.slice(0, 12)}, prelude ${truth.preludeHash?.slice(0, 12)})`);
	if (!Array.isArray(truth.takes) || truth.takes.length < 2) throw new Error("incomplete truth");
	if (compact && truth.format !== 2) {
		const size = fs.statSync(file).size;
		if (size >= compressionThreshold) {
			const text = serializeFixture(expandFixture(truth));
			if (Buffer.byteLength(text) < size) atomic(file, text);
		}
	}
	return expandFixture(truth);
}

export function decode(s, truth, side) {
	const byTrace = new Map();
	return truth.takes.map(take => {
		const { trace, timing } = take[side];
		if (!byTrace.has(trace)) {
			const t = truth.traces[trace], items = new Map();
			for (const [label, kind, start, spans] of t.items) {
				const rows = new Map();
				let frame = start;
				for (const [n, ...indices] of spans) {
					if (!Number.isSafeInteger(n) || n < 1 || frame + n > s.frames + 1) throw new Error("invalid truth span");
					const values = indices.map(i => {
						if (!Number.isSafeInteger(i) || i < 0 || i >= truth.columns.length) throw new Error("invalid truth column index");
						return unpack(truth.columns[i], n);
					});
					for (let i = 0; i < n; i++) rows.set(frame++, values.length ? values.map(col => col[i]) : null);
				}
				if (frame !== s.frames + 1) throw new Error("incomplete truth item");
				items.set(label, { kind, rows });
			}
			byTrace.set(trace, { items, notes: new Map(t.notes), events: new Map(t.events) });
		}
		return { ...byTrace.get(trace), timing };
	});
}

function publish(s, truth) {
	let previous;
	try { previous = readTruth(s); } catch { /* A successful capture can replace missing or stale truth. */ }
	if (previous && truth.captureMode === "timing") truth = { ...previous, timingTakes: timingTakes(truth) };
	else if (previous && timingTakes(previous).length && !timingTakes(truth).length) truth.timingTakes = timingTakes(previous);
	if (previous?.numericStorage === "plain") truth.numericStorage = "plain";
	const text = serializeFixture(truth);
	const file = truthPath(s);
	const total = bytes() - (fs.existsSync(file) ? fs.statSync(file).size : 0) + Buffer.byteLength(text);
	if (total > budget) throw new Error(`expected fixtures need ${total} bytes, budget ${budget}`);
	atomic(file, text);
}

export function saveCaptures(s, dir, count, cache) {
	const raws = Array.from({ length: count }, (_, i) => read(path.join(dir, s.name, i + ".json")));
	const truth = fixture(s, raws);
	if (cache) {
		const folder = path.join(cache, studio, s.hash, preludeHash, randomUUID());
		for (const [i, raw] of raws.entries()) atomic(path.join(folder, i + ".json"), JSON.stringify(raw));
		atomic(path.join(folder, "complete.json"), JSON.stringify({ count, mode: raws[0].mode ?? "legacy-exclusive" }));
	}
	publish(s, truth);
}

export function restoreCapture(s, count, cache, timing = false) {
	if (!cache) return false;
	const parent = path.join(cache, studio, s.hash, preludeHash);
	if (!fs.existsSync(parent)) return false;
	for (const dir of fs.readdirSync(parent, { withFileTypes: true })) {
		if (!dir.isDirectory()) continue;
		const folder = path.join(parent, dir.name), marker = path.join(folder, "complete.json");
		if (!fs.existsSync(marker)) continue;
		const info = read(marker);
		if (info.count < count || (timing && info.mode === "trace")) continue;
		const raws = Array.from({ length: count }, (_, i) => read(path.join(folder, i + ".json")));
		publish(s, fixture(s, raws));
		return true;
	}
	return false;
}
