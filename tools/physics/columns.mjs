import { brotliCompressSync, brotliDecompressSync, constants } from "node:zlib";

const codecOptions = { params: { [constants.BROTLI_PARAM_QUALITY]: 5 } };
const maxBytes = 256 * 1024 * 1024;
const numeric = v => Number.isFinite(v) || (Array.isArray(v) && v.length === 2 && Number.isFinite(v[0]) && Number.isSafeInteger(v[1]) && v[1] > 0);

function decimalParts(f) {
	const [digits, exponent] = f.toExponential(8).split("e");
	return [Number(digits.replace(".", "")), Number(exponent) - 8];
}
const decimal = (coefficient, exponent) => Number(coefficient + "e" + exponent);

// Each metadata entry gives an index relative to the preceding entry in that list.
function sparse() {
	let previous = 0;
	const list = [];
	return { list, add(index, value) { list.push([index - previous, value]); previous = index; } };
}

export function packColumns(source) {
	const columns = [], lengths = [], words = [];
	const repeats = sparse(), corrections = sparse(), exceptions = sparse();
	const float = new Float32Array(1), bits = new Uint32Array(float.buffer);
	for (const column of source) {
		if (!Array.isArray(column) || !column.every(numeric)) { columns.push(column); continue; }
		columns.push(null);
		lengths.push(column.length);
		let previous = 0;
		for (const entry of column) {
			const index = words.length, value = Array.isArray(entry) ? entry[0] : entry;
			if (Array.isArray(entry)) repeats.add(index, entry[1]);
			float[0] = value;
			const f = float[0];
			if (!Number.isFinite(f)) float[0] = 0;
			words.push((bits[0] - previous) >>> 0);
			previous = bits[0];
			const rounded = Number(f.toPrecision(9));
			if (rounded === value) continue;
			// A quaternion is calculated in Luau before %.9g formatting. Carry its exact
			// decimal residual when a bare float32 would change the recorded observation.
			if (Number.isFinite(f) && f !== 0) {
				const [coefficient, exponent] = decimalParts(f);
				const change = Math.round((value - rounded) / 10 ** exponent);
				if (Math.abs(change) < 128 && decimal(coefficient + change, exponent) === value) {
					corrections.add(index, change); continue;
				}
			}
			exceptions.add(index, value);
		}
	}
	if (!words.length) return null;
	const size = words.length, planes = Buffer.allocUnsafe(size * 4);
	for (let i = 0; i < size; i++) for (let b = 0; b < 4; b++) planes[b * size + i] = words[i] >>> (8 * b);
	const header = Buffer.from(JSON.stringify([lengths, repeats.list, corrections.list, exceptions.list]) + "\n");
	return { columns, floatColumns: brotliCompressSync(Buffer.concat([header, planes]), codecOptions).toString("base64") };
}

function sparseMap(entries, limit, accepts) {
	if (!Array.isArray(entries)) throw new Error("invalid numeric truth metadata");
	let index = 0;
	const map = new Map();
	for (const entry of entries) {
		if (!Array.isArray(entry) || entry.length !== 2) throw new Error("invalid numeric truth entry");
		const [step, value] = entry;
		if (!Number.isSafeInteger(step) || step < 0 || (!step && map.size) || !accepts(value)) throw new Error("invalid numeric truth entry");
		index += step;
		if (index >= limit) throw new Error("numeric truth entry outside its column");
		map.set(index, value);
	}
	return map;
}

export function unpackColumns(columns, encoded) {
	const blob = brotliDecompressSync(Buffer.from(encoded, "base64"), { maxOutputLength: maxBytes });
	const boundary = blob.indexOf(10);
	if (boundary < 0) throw new Error("missing numeric truth header");
	const [lengths, repeated, corrected, exceptional] = JSON.parse(blob.subarray(0, boundary).toString());
	const planes = blob.subarray(boundary + 1), size = planes.length / 4;
	if (!Array.isArray(lengths) || lengths.length !== columns.filter(c => c === null).length ||
		!lengths.every(n => Number.isSafeInteger(n) && n >= 0) || lengths.reduce((n, k) => n + k, 0) !== size)
		throw new Error("invalid compressed numeric truth columns");
	const repeats = sparseMap(repeated, size, n => Number.isSafeInteger(n) && n > 0);
	const corrections = sparseMap(corrected, size, n => Number.isSafeInteger(n) && Math.abs(n) < 128);
	const exceptions = sparseMap(exceptional, size, Number.isFinite);
	const float = new Float32Array(1), bits = new Uint32Array(float.buffer);
	let next = 0, index = 0;
	return columns.map(column => {
		if (column !== null) return column;
		const values = new Array(lengths[next++]);
		let previous = 0;
		for (let i = 0; i < values.length; i++, index++) {
			const change = planes[index] | planes[size + index] << 8 | planes[2 * size + index] << 16 | planes[3 * size + index] << 24;
			bits[0] = previous + change;
			previous = bits[0];
			let value;
			if (exceptions.has(index)) value = exceptions.get(index);
			else if (corrections.has(index)) {
				const [coefficient, exponent] = decimalParts(float[0]);
				value = decimal(coefficient + corrections.get(index), exponent);
			} else value = Number(float[0].toPrecision(9));
			if (!Number.isFinite(value)) throw new Error("invalid numeric truth value");
			values[i] = repeats.has(index) ? [value, repeats.get(index)] : value;
		}
		return values;
	});
}
