// Parse every transmitted record before comparing or publishing a take. The footer catches a
// truncated transport even when the last surviving frame happens to contain a complete row.
const number = /^[-+]?(?:\d+\.?\d*|\.\d+)(?:e[-+]?\d+)?$/i;
const unescape = str => str.replace(/%([a-f\d]{2})/gi, (_, hex) => String.fromCharCode(parseInt(hex, 16)));
function finite(s) {
	if (!number.test(s) || !Number.isFinite(Number(s))) throw new Error(`invalid finite number ${s}`);
	return Number(s);
}

export function parseTrace(text, frames, perfFrom = 1) {
	const items = new Map(), events = new Map(), notes = new Map(), samples = [];
	let count = 0, end, timing;
	for (const line of text.split("\n")) {
		if (line.startsWith("PH-END ")) {
			if (end !== undefined || !/^PH-END \d+$/.test(line)) throw new Error("invalid trace footer");
			end = Number(line.slice(7));
			continue;
		}
		if (line.startsWith("PH-TIME ")) {
			const fields = line.slice(8).split(" ").map(finite);
			if (timing || fields.length !== 3 || fields[0] < 0 || !(fields[1] > 0) || fields[2] !== frames - perfFrom + 1) throw new Error("incomplete timing");
			timing = { wall: fields[0], simulated: fields[1], frames: fields[2], from: perfFrom };
			continue;
		}
		if (end !== undefined) throw new Error("trace data follows its footer");
		count++;
		if (line.startsWith("PH-PERF ")) {
			const fields = line.slice(8).split(" ");
			if (Number(fields[0]) !== samples.length + perfFrom || !(fields.length === 7 || (fields.length === 4 && fields[3] === "unavailable"))) throw new Error("invalid performance frame");
			samples.push(fields.filter(x => x !== "unavailable").map(finite));
			continue;
		}
		const match = /^([fhen])(\d+) (\S+) (.*)$/.exec(line);
		if (!match) throw new Error(`invalid trace line: ${line.slice(0, 100)}`);
		const [, kind, index, tag, body] = match;
		const label = unescape(tag), value = (kind === "e" || kind === "n") ? unescape(body) : body;
		const frame = Number(index);
		if (!Number.isSafeInteger(frame) || frame > frames) throw new Error(`outside scenario: ${line}`);
		if (kind === "e" || kind === "n") {
			const group = kind === "e" ? events : notes;
			if (!group.has(label)) group.set(label, []);
			group.get(label).push({ frame, value });
			continue;
		}
		if (!items.has(label)) items.set(label, { kind, rows: new Map() });
		const item = items.get(label);
		if (item.kind !== kind || item.rows.has(frame)) throw new Error(`duplicate or ambiguous ${label} at frame ${frame}`);
		if (item.rows.size && frame !== item.rows.keys().next().value + item.rows.size) throw new Error(`missing or out-of-order frame for ${label}`);
		let row = null;
		if (value !== "gone") {
			const fields = value.split(" ");
			if (kind === "f" && fields.length === 13) {
				row = fields.map(finite);
				if (!(Math.hypot(...row.slice(3, 7)) > 0.5)) throw new Error("invalid quaternion");
			} else if (kind === "h" && fields.length === 6 && ["true", "false"].includes(fields[5])) {
				row = [fields[0], fields[1], ...fields.slice(2, 5).map(finite), fields[5]];
			} else throw new Error(`invalid ${kind} sample for ${label} at frame ${frame}`);
		}
		item.rows.set(frame, row);
	}
	if (count !== end) throw new Error(`incomplete trace: received ${count}, footer ${end ?? "absent"}`);
	if ((timing && samples.length !== timing.frames) || (samples.length && !timing)) throw new Error("incomplete performance trace");
	for (const [label, { rows }] of items) {
		// A trace may be registered by a frame action. Once registered it stays present, including "gone".
		const first = rows.keys().next().value;
		if (rows.size !== frames - first + 1) throw new Error(`missing samples for ${label}`);
	}
	if (!items.size && !notes.size && !events.size) throw new Error("scenario emitted no observations");
	return { items, events, notes, timing, samples };
}

const emptyErrors = () => ({ position: null, rotation: null, linear: null, angular: null });
const keys = maps => new Set(maps.flatMap(m => [...m.keys()]));
const eps = value => Math.max(2 ** -149, 2 ** (Math.floor(Math.log2(Math.abs(value))) - 23));
const ulp = (a, b) => typeof a === "number" && typeof b === "number" && Math.abs(a - b) <= Math.max(eps(a), eps(b));
const distance = (a, b, i) => Math.hypot(a[i] - b[i], a[i + 1] - b[i + 1], a[i + 2] - b[i + 2]);
function angle(a, b) {
	if (a[3] === b[3] && a[4] === b[4] && a[5] === b[5] && a[6] === b[6]) return 0;
	const ma = Math.hypot(a[3], a[4], a[5], a[6]);
	const mb = Math.hypot(b[3], b[4], b[5], b[6]);
	const sign = a[3] * b[3] + a[4] * b[4] + a[5] * b[5] + a[6] * b[6] < 0 ? -1 : 1;
	const chord = Math.hypot(a[3] / ma - sign * b[3] / mb, a[4] / ma - sign * b[4] / mb,
		a[5] / ma - sign * b[5] / mb, a[6] / ma - sign * b[6] / mb);
	return 4 * Math.asin(Math.min(1, chord / 2)) * 180 / Math.PI;
}
function errors(a, b) {
	return { position: distance(a, b, 0), rotation: angle(a, b), linear: distance(a, b, 7), angular: distance(a, b, 10) };
}
function widen(target, value) {
	for (const key of Object.keys(target)) {
		if (value[key] != null) target[key] = Math.max(target[key] ?? 0, value[key]);
	}
	return target;
}

// 0 = identical within single-precision rounding, 1 = in the observed envelope, 2 = outside it.
function quantity(actual, truth) {
	if (truth.every(v => Object.is(actual, v) || actual === v || ulp(actual, v))) return 0;
	if (typeof actual === "number" && truth.every(v => typeof v === "number")) {
		const lo = Math.min(...truth), hi = Math.max(...truth);
		return (actual >= lo || ulp(actual, lo)) && (actual <= hi || ulp(actual, hi)) ? 1 : 2;
	}
	return truth.includes(actual) ? 1 : 2;
}
const rotationEpsilon = (2 ** -23) * 2 * 180 / Math.PI;
export const quantities = {
	f: "px py pz qx qy qz qw vx vy vz wx wy wz".split(" "),
	h: ["state", "floor", "moveX", "moveY", "moveZ", "jump"],
};
function rowFit(kind, actual, truth, outside) {
	const valid = truth.filter(Array.isArray);
	if (!Array.isArray(actual) || !valid.length) {
		const fit = quantity(actual == null ? actual : "present", truth.map(r => r == null ? r : "present"));
		if (fit === 2) outside?.push("presence");
		return fit;
	}
	let grade = valid.length === truth.length ? 0 : 1;
	for (let i = 0; i < actual.length; i++) {
		if (kind === "f" && i >= 3 && i < 7) continue;
		const fit = quantity(actual[i], valid.map(r => r[i]));
		if (fit === 2) outside?.push(quantities[kind][i]);
		grade = Math.max(grade, fit);
	}
	if (kind === "f") {
		const worst = Math.max(...valid.map(r => angle(actual, r)));
		if (worst > rotationEpsilon) {
			let spread = 0;
			for (let i = 1; i < valid.length; i++) for (let j = 0; j < i; j++) spread = Math.max(spread, angle(valid[i], valid[j]));
			const fit = worst <= spread + rotationEpsilon ? 1 : 2;
			if (fit === 2) outside?.push("rotation");
			grade = Math.max(grade, fit);
		}
	}
	return grade;
}

function outcomes(rows, frames) {
	const initial = [...rows.values()].find(Array.isArray);
	const last = rows.get(frames);
	if (!initial) return { present: false, moved: false };
	let settled = frames + 1, moved = false;
	const speedSquared = [0, 0, 0, 0], n = [0, 0, 0, 0];
	for (const [f, row] of rows) {
		if (!row) continue;
		if (distance(initial, row, 0) > 0.01 || angle(initial, row) > 0.1) moved = true;
		const speed = Math.hypot(...row.slice(7, 10)), spin = Math.hypot(...row.slice(10));
		if (speed > 0.01 || spin > 0.01) settled = frames + 1;
		else settled = Math.min(settled, f);
		const bin = Math.min(3, Math.floor(f * 4 / (frames + 1)));
		speedSquared[bin] += speed * speed;
		n[bin]++;
	}
	return { present: Boolean(last), ...(last ? { x: last[0], y: last[1], z: last[2] } : {}), moved,
		settled: last && settled <= frames - 4 ? settled : null,
		...Object.fromEntries(speedSquared.map((sum, i) => [`meanSpeedSquared${i + 1}`, sum / (n[i] || 1)])) };
}

function noteFit(value, values) {
	const tokens = v => typeof v === "string" ? v.split(/\s+/).map(s => number.test(s) ? Number(s) : s) : [];
	const fields = tokens(value), references = values.map(tokens);
	const compatible = references.filter(r => r.length === fields.length);
	if (!compatible.length) return 2;
	return Math.max(compatible.length === values.length ? 0 : 1, ...fields.map((v, i) => quantity(v, compatible.map(r => r[i]))));
}

function eventGroups(sequence) {
	const byPayload = new Map();
	for (const event of sequence) {
		const key = JSON.stringify(event.value.split(/\s+/).map(s => number.test(s) ? null : s));
		if (!byPayload.has(key)) byPayload.set(key, []);
		byPayload.get(key).push(event);
	}
	return byPayload;
}

function notesByFrame(sequence) {
	const byFrame = new Map();
	for (const { frame, value } of sequence) {
		if (!byFrame.has(frame)) byFrame.set(frame, []);
		byFrame.get(frame).push(value);
	}
	return byFrame;
}

// For an extra or omitted firing, align repeated identical payloads by their closest frame in order.
// Dynamic programming skips only on the longer side, so it always pairs the maximum possible count.
function align(a, b) {
	if (a.length === b.length) return a.map((_, i) => [i, i]);
	if (a.length > b.length) return align(b, a).map(([i, j]) => [j, i]);
	const slack = b.length - a.length;
	const choices = new Uint8Array(a.length * (slack + 1));
	let next = new Float64Array(slack + 1);
	for (let i = a.length - 1; i >= 0; i--) {
		const current = new Float64Array(slack + 1);
		for (let d = slack; d >= 0; d--) {
			const pair = Math.abs(a[i] - b[i + d]) + next[d];
			if (d < slack && current[d + 1] < pair) { current[d] = current[d + 1]; choices[i * (slack + 1) + d] = 1; }
			else current[d] = pair;
		}
		next = current;
	}
	let skipped = 0;
	return a.map((_, i) => {
		while (choices[i * (slack + 1) + skipped]) skipped++;
		return [i, i + skipped];
	});
}

export function compare(s, actual, takes) {
	let grade = 0, first = null;
	const items = Object.create(null), observations = [], eventDetails = [];
	const totals = { matched: 0, missing: 0, extra: 0 };
	const max = emptyErrors(), final = emptyErrors(), spread = emptyErrors();
	const chaotic = s.tags.has("chaotic");
	function assess(level, frame, label, field, value, truth) {
		grade = Math.max(grade, level);
		if (level === 2 && (!first || frame < first.frame)) first = { frame, label, field, ree: value ?? null, roblox: truth.map(v => v ?? null) };
	}
	for (const label of keys([actual.items, ...takes.map(t => t.items)])) {
		const a = actual.items.get(label), refs = takes.map(t => t.items.get(label));
		const kind = a?.kind || refs.find(Boolean).kind;
		const stat = { kind, firstFrame: null, max: emptyErrors(), final: null, spread: emptyErrors() };
		if (chaotic && kind === "f") stat.trajectoryFirstFrame = null;
		if (kind === "h") stat.moveDirection = { max: 0, final: null, spread: 0 };
		items[label] = stat;
		if (refs.some(r => r && r.kind !== kind)) {
			stat.firstFrame = 0;
			assess(2, 0, label, "trace kind", kind, refs.map(r => r?.kind));
		}
		for (let f = 0; f <= s.frames; f++) {
			const row = a?.rows.get(f), truth = refs.map(ref => ref?.kind === kind ? ref.rows.get(f) : undefined);
			const level = rowFit(kind, row, truth);
			if (level === 2) {
				if (chaotic && kind === "f") stat.trajectoryFirstFrame ??= f;
				else stat.firstFrame ??= f;
			}
			if (!chaotic || kind !== "f") {
				const earliest = level === 2 && (!first || f < first.frame);
				assess(level, f, label, kind === "f" ? "pose and velocities" : "humanoid", row, truth);
				if (earliest) { first.outside = []; rowFit(kind, row, truth, first.outside); }
			}
			const values = truth.filter(Array.isArray);
			if (kind === "h") {
				for (let i = 1; i < values.length; i++) for (let j = 0; j < i; j++)
					stat.moveDirection.spread = Math.max(stat.moveDirection.spread, distance(values[i], values[j], 2));
				if (row && truth[0]) {
					const err = distance(row, truth[0], 2);
					stat.moveDirection.max = Math.max(stat.moveDirection.max, err);
					if (f === s.frames) stat.moveDirection.final = err;
				}
			}
			if (kind !== "f" || !values.length) continue;
			for (let i = 1; i < values.length; i++) for (let j = 0; j < i; j++) widen(stat.spread, errors(values[i], values[j]));
			if (row && truth[0]) {
				const err = errors(row, truth[0]);
				widen(stat.max, err);
				if (f === s.frames) { stat.final = err; widen(final, err); }
			}
		}
		widen(max, stat.max); widen(spread, stat.spread);
		if (chaotic && kind === "f") {
			const value = outcomes(a?.rows ?? new Map(), s.frames);
			const truth = refs.map(r => outcomes(r?.kind === kind ? r.rows : new Map(), s.frames));
			stat.outcome = { ree: value, roblox: truth };
			for (const name of new Set([value, ...truth].flatMap(Object.keys))) {
				const values = truth.map(t => t[name]);
				const level = quantity(value[name], values);
				if (level === 2) stat.firstFrame ??= s.frames;
				assess(level, s.frames, label, name, value[name], values);
			}
		}
	}
	for (const label of keys([actual.notes, ...takes.map(t => t.notes)])) {
		const maps = [actual, ...takes].map(t => notesByFrame(t.notes.get(label) ?? []));
		for (const f of keys(maps)) {
			const [here, ...refs] = maps.map(m => m.get(f) ?? []);
			assess(quantity(here.length, refs.map(r => r.length)), f, label, "note count", here.length, refs.map(r => r.length));
			for (const [i, value] of here.entries()) {
				const values = refs.map(r => r[i] ?? null);
				const level = noteFit(value, values.filter(v => v !== null));
				if (level === 2) observations.push({ frame: f, label, ree: value, roblox: values });
				assess(level, f, label, "note", value, values);
			}
		}
	}
	for (const label of keys([actual.events, ...takes.map(t => t.events)])) {
		const groups = [actual, ...takes].map(t => eventGroups(t.events.get(label) ?? []));
		for (const key of keys(groups)) {
			const [events, ...referenceEvents] = groups.map(group => (group.get(key) ?? []).slice().sort((a,b) => a.frame - b.frame));
			const frames = events.map(e => e.frame), refs = referenceEvents.map(list => list.map(e => e.frame));
			const value = (referenceEvents.find(list => list.length)?.[0] ?? events[0]).value;
			const pairs = align(frames, refs[0]);
			const used = new Set(pairs.map(([i]) => i)), usedRef = new Set(pairs.map(([, j]) => j));
			const missing = refs[0].filter((_, j) => !usedRef.has(j)), extra = frames.filter((_, i) => !used.has(i));
			totals.matched += pairs.length; totals.missing += missing.length; totals.extra += extra.length;
			const byTake = refs.map(r => new Map(align(frames, r)));
			const offsets = pairs.map(([i, j]) => frames[i] - refs[0][j]);
			eventDetails.push({ label, value, offsets, missing, extra, roblox: refs });
			const countGrade = quantity(frames.length, refs.map(r => r.length));
			assess(countGrade, Math.min(missing[0] ?? Infinity, extra[0] ?? Infinity), label, "event count", frames.length, refs.map(r => r.length));
			frames.forEach((f, i) => {
				const takeFrames = refs.map((r, k) => byTake[k].has(i) ? r[byTake[k].get(i)] : null);
				const observed = takeFrames.filter(v => v !== null);
				if (!observed.length) return;
				if (!chaotic) assess(quantity(f, observed), Math.min(f, ...observed), label, "event frame", f, takeFrames);
				const payloads = referenceEvents.map((list, k) => byTake[k].has(i) ? list[byTake[k].get(i)].value : null);
				assess(noteFit(events[i].value, payloads.filter(v => v !== null)), f, label, "event payload", events[i].value, payloads);
			});
		}
	}
	return { status: ["exact", "within-spread", "diverged"][grade], first, max, final, spread, items, events: totals, eventDetails, notes: observations };
}
