import fs from "node:fs";
import path from "node:path";
import { createHash } from "node:crypto";
import { fileURLToPath } from "node:url";

export const here = path.dirname(fileURLToPath(import.meta.url));
export const studio = "0.747.0.7471481";
export const digest = text => createHash("sha256").update(text).digest("hex");
const source = file => fs.readFileSync(file, "utf8").replace(/\r\n/g, "\n");
const prelude = source(path.join(here, "prelude.luau"));
export const preludeHash = digest(prelude);

export function scenarios() {
	const root = path.join(here, "scenarios");
	const found = [];
	function visit(dir) {
		for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
			const file = path.join(dir, entry.name);
			if (entry.isDirectory()) { visit(file); continue; }
			if (!entry.name.endsWith(".luau")) continue;
			const text = source(file);
			const name = path.relative(root, file).split(path.sep).join("/").slice(0, -5);
			const header = text.match(/^(?:\s*--[^\n]*\n)*?\s*--\s*physics:\s*([^\n]*)/);
			if (!header) throw new Error(`${name}: missing physics header`);
			const options = Object.fromEntries(header[1].trim().split(/\s+/).map(word => {
				const [key, value] = word.split("=");
				return [key, value ?? true];
			}));
			const frames = Number(options.frames);
			const perfFrom = Number(options["perf-from"] ?? 1);
			const { context } = options;
			if (!Number.isSafeInteger(frames) || frames < 1 || !["client", "server", "loopback"].includes(context))
				throw new Error(`${name}: invalid frames or context`);
			if (!Number.isSafeInteger(perfFrom) || perfFrom < 1 || perfFrom > frames) throw new Error(`${name}: invalid perf-from frame`);
			const version = options["studio-version"] ?? "0.747";
			if (version !== studio && !studio.startsWith(version + ".")) throw new Error(`${name}: requests Studio ${version}, checkout pins ${studio}`);
			const tags = new Set(String(options.tags || "").split(",").filter(Boolean));
			for (const tag of ["perf", "chaotic"]) if (options[tag]) tags.add(tag);
			found.push({ name, frames, perfFrom, context, tags, hash: digest(text), text });
		}
	}
	visit(root);
	return found.sort((a, b) => a.name.localeCompare(b.name, "en"));
}

function section(text, side) {
	let part = "both";
	return text.split("\n").map(line => {
		const marker = line.match(/^--- (server|client)\s*$/);
		if (marker) { part = marker[1]; return ""; }
		return part === "both" || part === side ? line : "";
	}).join("\n");
}

// The same code runs at the same scheduler point in both engines. A session supplies a cleanup
// callback so a loopback server can leave its scene intact until its client has sampled it.
export const factory = `local makePhysics = (function()\n${prelude}\nend)()
local function runCase(frames, perf, write, firstTimedFrame, setPhase, scenario)
	local PH = makePhysics(frames, perf, write, firstTimedFrame, setPhase)
	local previous = _G.PH
	_G.PH = PH
	game:GetService("RunService").Heartbeat:Wait()
	local ok, problem = pcall(scenario, PH)
	PH.close()
	_G.PH = previous
	if not ok then error(problem, 0) end
	PH.flush()
end`;
export function caseFunction(s, side) {
	return `function(write, perf, setPhase)\nrunCase(${s.frames}, perf, write, ${s.perfFrom ?? 1}, setPhase, function(PH)\n${section(s.text, side)}\nend)\nend`;
}

export function reeRun(s, scratch, extra = [], repeats = 1, profiled = false) {
	const seconds = Math.ceil((s.frames + 2) * repeats / 60) + 10;
	const args = ["--roots", path.join(scratch, "empty"), "--seconds", String(seconds), "--run-context", s.context, ...extra];
	function body(side) {
		const paired = s.context === "loopback";
		const writer = paired ? `function(value) print((string.gsub("${side}> " .. value, "\\n", "\\n${side}> "))) end` : "print";
		const phase = profiled === "timing"
			? `function(on, frame) if not on and (frame == ${s.perfFrom} or frame == ${s.frames}) then print("PH-FRAME " .. frame) end end`
			: profiled ? `function(on) Context.ProfilePhase(if on then "physics-${side}" else "outside-window") end` : "nil";
		return `local write = ${profiled ? "function() end" : writer}\nlocal scenario = ${caseFunction(s, side)}\nscenario(write, false, ${phase})`;
	}
	// Match the capture place before a loopback client joins and before the harness's first yield.
	const bootstrap = (s.context === "client" ? "" : "if game:GetService(\"RunService\"):IsServer() then game:GetService(\"Players\").CharacterAutoLoads = false end\n") + factory;
	let text;
	if (s.context === "loopback") {
		// The last side to finish prints @done. The server and client have distinct Lua globals.
		text = `${bootstrap}\nreturn {\nServer = function(Context)\n${body("server")}\nlocal marker = Instance.new("Folder")\nmarker.Name = "__PhysicsServerDone"\nmarker.Parent = game:GetService("ReplicatedStorage")\nend,\nClient = function(Context)\n${body("client")}\ngame:GetService("ReplicatedStorage"):WaitForChild("__PhysicsServerDone")\nprint("@done")\nend,\n}`;
	} else {
		if (repeats === 1) text = `${bootstrap}\nreturn function(Context)\n${body(s.context)}\nprint("@done")\nend`;
		else {
			const cleanup = source(path.join(here, "scene-cleanup.luau"));
			text = `${bootstrap}\n${cleanup}\nreturn function(Context)\nlocal scenario = ${caseFunction(s, s.context)}\nlocal function phase(on) Context.ProfilePhase(if on then "physics-${s.context}" else "outside-window") end\nfor _ = 1, ${repeats} do\nlocal clean = sceneCleanup()\nscenario(function() end, false, phase)\nclean()\nend\nprint("@done")\nend`;
		}
	}
	return { harness: path.join(scratch, s.name.replaceAll("/", "_") + ".luau"), text, seconds, args };
}
