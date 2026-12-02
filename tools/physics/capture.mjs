// One headless play session per capture. The server dispatches only the scenario functions compiled
// into its boot script. The client requests completed trace pages after the last physics sample.
import fs from "node:fs";
import path from "node:path";
import { spawn, spawnSync } from "node:child_process";
import { createInterface } from "node:readline";
import { once } from "node:events";
import { here, studio, preludeHash, factory, caseFunction, scenarios } from "./scenario.mjs";

const cleanup = fs.readFileSync(path.join(here, "scene-cleanup.luau"), "utf8");
const literal = JSON.stringify;
const remoteName = "__PhysicsCapture";

// The quantum accumulated by PostSimulation and elapsed host time are separate measurements.
// The PH callback identifies its last frame even if the scenario yields during setup or teardown.
const observe = `local function observeCase(scenario, write, timed, frames)
	local rs = game:GetService("RunService")
	local index, last, previous = 0, nil, nil
	local dt, wall = {}, {}
	local before = rs.PreSimulation:Connect(function() index += 1 end)
	local after = rs.PostSimulation:Connect(function(delta)
		local now = os.clock()
		dt[index] = delta
		wall[index] = if previous then now - previous else 0
		previous = now
	end)
	local ok, problem = pcall(scenario, write, timed, function(on, frame)
		if not on and frame == frames then last = index end
	end)
	if ok then rs.Heartbeat:Wait() end
	before:Disconnect()
	after:Disconnect()
	if not ok then error(problem, 0) end
	assert(last and last >= frames, "missing final capture clock")
	local pairs = table.create(frames)
	for f = 1, frames do
		local i = last - frames + f
		assert(dt[i] and wall[i], "missing PostSimulation clock")
		pairs[f] = string.format("%.9g,%.9g", dt[i], wall[i])
	end
	return table.concat(pairs, " ")
end`;

function serverScript(items, timing) {
	const entries = items.filter(s => s.context !== "client").map(s => `cases[${literal(s.name)}] = { ${caseFunction(s, "server")}, ${timing && s.tags.has("perf")}, ${s.frames} }`);
	return `${factory}
${observe}
${cleanup}
local cases = {}
${entries.join("\n")}
local active = nil
local remote = Instance.new("RemoteFunction")
remote.Name = "${remoteName}"
remote.OnServerInvoke = function(player, action, arg)
	if action == "begin" then
		assert(not active, "previous server case still active")
		local scenario = assert(cases[arg], "unknown case")
		local record = { chunks = {}, cleanup = sceneCleanup(), player = player }
		active = record
		task.spawn(function()
			local ok, result = pcall(observeCase, scenario[1], function(chunk) table.insert(record.chunks, chunk) end, scenario[2], scenario[3])
			if ok then record.cadence = result else record.error = tostring(result) end
			record.done = true
		end)
		return true
	end
	local record = assert(active)
	assert(record.player == player)
	if action == "finish" then
		while not record.done do task.wait() end
		return { count = #record.chunks, problem = record.error, studio = version(), cadence = record.cadence,
			head = table.concat(record.chunks, "\\n", 1, math.min(12, #record.chunks)) }
	elseif action == "page" then
		return table.concat(record.chunks, "\\n", arg, math.min(arg + 11, #record.chunks))
	elseif action == "close" then
		record.cleanup()
		active = nil
		return true
	end
	error("unknown action")
end
remote.Parent = game:GetService("ReplicatedStorage")`;
}

function clientJob(s, timing) {
	return `${factory}
${observe}
${cleanup}
local clean = sceneCleanup()
local chunks = {}
shared.__PhysicsChunks = chunks
local scenario = ${caseFunction(s, "client")}
local ok, result = pcall(observeCase, scenario, function(chunk) table.insert(chunks, chunk) end, ${timing && s.tags.has("perf")}, ${s.frames})
clean()
if not ok then error(result, 0) end
return { count = #chunks, studio = version(), cadence = result, head = table.concat(chunks, "\\n", 1, math.min(12, #chunks)) }`;
}

const serverCall = (action, arg) => `return game:GetService("ReplicatedStorage"):WaitForChild("${remoteName}", 20):InvokeServer("${action}", ${arg == null ? "nil" : literal(arg)})`;
const page = start => `local a = shared.__PhysicsChunks\nreturn table.concat(a, "\\n", ${start}, math.min(${start + 11}, #a))`;

function deferred() {
	let resolve, reject;
	const promise = new Promise((ok, fail) => { resolve = ok; reject = fail; });
	return { promise, resolve, reject };
}

function session(exe, args) {
	const child = spawn(exe, args, { stdio: ["pipe", "pipe", "inherit"], windowsHide: true });
	const ready = deferred();
	const jobs = new Map();
	const ended = once(child, "close");
	let stopped;
	let failed;
	function fail(problem) {
		failed = problem;
		ready.reject(problem);
		for (const job of jobs.values()) job.reject(problem);
		jobs.clear();
	}
	child.on("error", fail);
	child.stdin.on("error", fail);
	child.on("close", code => fail(new Error(`sim ended (${code}): ${JSON.stringify(stopped ?? {})}`)));
	const lines = createInterface({ input: child.stdout });
	lines.on("line", line => {
		let event;
		try { event = JSON.parse(line); } catch { process.stderr.write(line + "\n"); return; }
		if (event.type === "ready") { ready.resolve(); return; }
		if (event.type === "stopped") { stopped = event; return; }
		const job = jobs.get(event.client || 1);
		if (!job || !["completed", "error", "timeout", "cancelled", "transport_error"].includes(event.type)) return;
		jobs.delete(event.client || 1);
		if (event.type === "completed") job.resolve(event.value);
		else job.reject(new Error(event.message || event.error || JSON.stringify(event)));
	});
	return {
		ready: ready.promise,
		async run(client, job, seconds = 90) {
			if (failed) throw failed;
			if (jobs.has(client)) throw new Error("client already busy");
			const done = deferred();
			jobs.set(client, done);
			child.stdin.write(JSON.stringify({ client, job, timeoutSeconds: Math.min(300, seconds) }) + "\n");
			return done.promise;
		},
		async close() {
			child.stdin.end();
			const [code] = await ended;
			if (code !== 0 || !stopped?.success) throw new Error(`unclean sim shutdown (${code}): ${JSON.stringify(stopped)}`);
		},
	};
}

export function frameCadence(text, frames) {
	const rows = typeof text === "string" ? text.split(" ") : [];
	if (rows.length !== frames) throw new Error(`expected ${frames} PostSimulation deltas, got ${rows.length}`);
	const dt = [], wall = [];
	let slow = null;
	for (const [i, pair] of rows.entries()) {
		const values = pair.split(",").map(Number);
		const [step, elapsed] = values;
		if (values.length !== 2 || !(step > 0) || !Number.isFinite(step) || !Number.isFinite(elapsed) || elapsed < 0 || (i > 0 && elapsed === 0))
			throw new Error(`invalid PostSimulation cadence at frame ${i + 1}`);
		dt.push(step); wall.push(elapsed);
		if (!slow && (step > 1 / 30 + 1e-7 || elapsed > 0.0500001)) slow = { frame: i + 1, step, elapsed };
	}
	return { dt, wall, slow };
}

async function take(sim, client, s, timing) {
	const records = {}, cadence = {};
	const hasServer = s.context !== "client";
	const seconds = s.tags.has("perf") ? 300 : Math.max(45, Math.ceil(s.frames / 30) + 35);
	if (hasServer) await sim.run(client, serverCall("begin", s.name));
	try {
		for (const side of s.context === "loopback" ? ["client", "server"] : [s.context]) {
			const info = await sim.run(client, side === "server" ? serverCall("finish") : clientJob(s, timing), seconds);
			if (!info || (info.studio !== "?" && info.studio !== studio) || info.problem || !Number.isSafeInteger(info.count) || info.count < 1)
				throw new Error(`invalid ${side} capture (version ${info?.studio}, pages ${info?.count}): ${info?.problem || "check the running build and PH.run()"}`);
			if (typeof info.head !== "string") throw new Error("missing first trace page");
			cadence[side] = frameCadence(info.cadence, s.frames);
			const chunks = [info.head];
			for (let i = 13; i <= info.count; i += 12) {
				const chunk = await sim.run(client, side === "server" ? serverCall("page", i) : page(i));
				if (typeof chunk !== "string") throw new Error("missing trace page");
				chunks.push(chunk);
			}
			records[side] = chunks.join("\n");
		}
		return { sides: records, cadence };
	} finally {
		if (hasServer) await sim.run(client, serverCall("close"));
	}
}

function ancestorFile(make) {
	for (let dir = here; ; dir = path.dirname(dir)) {
		const candidates = make(dir);
		for (const file of candidates) if (fs.existsSync(file)) return file;
		if (dir === path.dirname(dir)) return null;
	}
}

function attestStudio(exe) {
	if (process.platform !== "win32") return;
	const command = "[Diagnostics.FileVersionInfo]::GetVersionInfo($env:REE_PHYSICS_CHECK_STUDIO).FileVersion";
	const read = spawnSync("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", command], {
		env: { ...process.env, REE_PHYSICS_CHECK_STUDIO: path.resolve(exe) }, windowsHide: true, encoding: "utf8", timeout: 15_000,
	});
	const actual = (read.stdout || "").trim().split(/\s*[,\.]\s*/).join(".");
	if (read.status !== 0 || actual !== studio) throw new Error(`Selected Studio is ${actual || "unidentified"}; select the simulator copy of ${studio}`);
}

export function throughQueue(manifest, timingSensitive) {
	const queue = process.env.REE_PHYSICS_QUEUE || ancestorFile(dir => {
		const folder = path.join(dir, ".tools");
		return fs.existsSync(folder) ? fs.readdirSync(folder).map(name => path.join(folder, name, "tools", "session-queue.mjs")) : [];
	});
	if (!queue) throw new Error("Set REE_PHYSICS_QUEUE to session-queue.mjs");
	const who = process.env.REE_PHYSICS_QUEUE_WHO || "phys-harness";
	const slot = timingSensitive ? [] : ["--shared"];
	const result = spawnSync(process.execPath, [queue, "run", "--kind", "sim", ...slot, "--who", who, "--", process.execPath, path.join(here, "capture.mjs"), manifest], { stdio: "inherit", windowsHide: true });
	if (result.error || result.status !== 0) throw result.error || new Error(`capture session failed (${result.status})`);
}

async function capture(file) {
	const { names, takes, scratch, workers, ree: requestedRee, timing: requestedTiming } = JSON.parse(fs.readFileSync(file, "utf8"));
	// Manifests already queued by older launchers used exclusive slots for tagged timing.
	const timing = requestedTiming ?? (process.env.AV_SESSION_SHARED !== "1");
	const wanted = new Set(names);
	const items = scenarios().filter(s => wanted.has(s.name));
	let exe = process.env.REE_PHYSICS_SIM, studioExe = process.env.REE_PHYSICS_STUDIO;
	if (!exe) throw new Error("Set REE_PHYSICS_SIM to the simulator executable and retry capture");
	if (!studioExe || !fs.existsSync(studioExe)) throw new Error("Set REE_PHYSICS_STUDIO to the simulator’s Studio " + studio + " executable and retry capture");
	attestStudio(studioExe);
	const server = path.join(scratch, "server.luau");
	fs.writeFileSync(server, serverScript(items, timing));
	const place = path.join(scratch, "empty.rbxl");
	const converter = path.join(scratch, "make-place.luau");
	fs.writeFileSync(converter, `local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local args = require("@lune/process").args
fs.writeFile(args[2], roblox.serializePlace(roblox.deserializePlace(fs.readFile(args[1]))))`);
	const ree = requestedRee || process.env.REE_BIN || path.join(here, "../../target/release", process.platform === "win32" ? "ree.exe" : "ree");
	const converted = spawnSync(ree, ["lune", converter, path.join(here, "empty.rbxlx"), place], { encoding: "utf8", windowsHide: true });
	if (converted.status !== 0 || !fs.existsSync(place)) throw new Error("Building the empty place failed: " + (converted.error?.message || converted.stderr || converted.stdout));
	const clients = Math.max(1, Math.min(4, workers, items.filter(s => s.context === "client" && !s.tags.has("perf")).length * takes));
	const sim = session(exe, ["session", place, "--studio", studioExe, "--clients", String(clients), "--launch-delay-ms", "500",
		"--server-script", server, "--session-dir", path.join(scratch, "session")]);
	const errors = {};
	let completed = 0, lastProgress = Date.now();
	async function record(s, n, client) {
		try {
			const destination = path.join(scratch, s.name, n + ".json");
			fs.mkdirSync(path.dirname(destination), { recursive: true });
			const rejected = [];
			let raw;
			for (let attempt = 1; attempt <= 4; attempt++) {
				const result = await take(sim, client, s, timing);
				const poor = Object.entries(result.cadence).find(([, clock]) => clock.slow);
				if (timing || !poor) { raw = result; break; }
				const [side, { slow }] = poor;
				rejected.push({ attempt, side, ...slow });
				const reason = `${side} frame ${slow.frame}, dt ${slow.step.toFixed(5)} s, wall ${slow.elapsed.toFixed(5)} s`;
				fs.writeFileSync(destination + ".rejected-" + attempt, JSON.stringify(result.cadence));
				if (attempt === 4) throw new Error(`four slow takes (${reason}). Retry capture when the host has capacity.`);
				console.error(`Dropped ${s.name} take ${n + 1} (${reason}), retrying.`);
			}
			fs.writeFileSync(destination, JSON.stringify({ hash: s.hash, preludeHash, studio, mode: timing ? "timing" : "trace", rejected, ...raw }));
			completed++;
			if (Date.now() - lastProgress >= 30_000) {
				console.error(`Captured ${completed}/${items.length * takes} takes, latest ${s.name}.`);
				lastProgress = Date.now();
			}
		} catch (error) {
			errors[s.name] = error.message;
			console.error(`${s.name} take ${n + 1}: ${error.message}`);
		}
	}
	try {
		await sim.ready;
		const jobs = Array.from({ length: takes }, (_, n) => items.map(s => ({ s, n }))).flat();
		const independent = jobs.filter(({ s }) => s.context === "client" && !s.tags.has("perf"));
		await Promise.all(Array.from({ length: clients }, async (_, i) => {
			while (independent.length) {
				const { s, n } = independent.shift();
				await record(s, n, i + 1);
			}
		}));
		for (const { s, n } of jobs.filter(({ s }) => s.context !== "client" || s.tags.has("perf"))) await record(s, n, 1);
	} finally {
		try { await sim.close(); }
		catch (error) {
			const report = path.join(scratch, "session", "native-result.json");
			const native = fs.existsSync(report) && JSON.parse(fs.readFileSync(report, "utf8"));
			const log = native?.server?.stdoutPath?.replace(/\.out$/, ".err");
			const detail = log && fs.existsSync(log) ? fs.readFileSync(log, "utf8").trim() : "";
			throw new Error([error.message, native?.failure, detail].filter(Boolean).join("\n"));
		}
	}
	// version() returns "?" in some playing clients and servers. The supervisor reads the
	// executable's version resource and reports native health independently of the Luau job.
	const native = JSON.parse(fs.readFileSync(path.join(scratch, "session", "native-result.json"), "utf8"));
	const actual = String(native.studioVersion).split(/\s*[,\.]\s*/).join(".");
	if (!native.success || actual !== studio || fs.realpathSync(native.studioExe) !== fs.realpathSync(studioExe))
		throw new Error(`Studio ${actual} supplied the capture; run the pinned simulator Studio ${studio}`);
	fs.writeFileSync(path.join(scratch, "capture-errors.json"), JSON.stringify(errors));
}

if (process.argv[1] && path.resolve(process.argv[1]) === path.join(here, "capture.mjs")) {
	capture(process.argv[2]).catch(error => { console.error(error.message); process.exitCode = 1; });
}
