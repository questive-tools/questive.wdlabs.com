// Zips whose files are stored uncompressed, as import.pl makes them.

const END = 0x06054b50;
const ENTRY = 0x02014b50;
const FILE = 0x04034b50;

// The files in a zip as { path: Uint8Array }, and its comment, which is the
// commit for one that git made.
export function readZip(buffer) {
  const view = new DataView(buffer);
  const text = (at, length) => new TextDecoder().decode(new Uint8Array(buffer, at, length));
  // The end record is last, before a comment of any length up to 64 KiB.
  let end = buffer.byteLength - 22;
  while (end >= 0 && view.getUint32(end, true) !== END) end--;
  if (end < 0) throw new Error('not a zip');

  const files = {};
  let at = view.getUint32(end + 16, true);
  for (let n = view.getUint16(end + 10, true); n > 0; n--) {
    if (view.getUint32(at, true) !== ENTRY) throw new Error('bad zip');
    const [method, size, name, extra, comment, header] = [
      view.getUint16(at + 10, true), view.getUint32(at + 24, true), view.getUint16(at + 28, true),
      view.getUint16(at + 30, true), view.getUint16(at + 32, true), view.getUint32(at + 42, true),
    ];
    const path = text(at + 46, name);
    if (!path.endsWith('/')) {
      if (method !== 0) throw new Error(`${path} is compressed`);
      const start = header + 30 + view.getUint16(header + 26, true) + view.getUint16(header + 28, true);
      files[path] = new Uint8Array(buffer.slice(start, start + size));
    }
    at += 46 + name + extra + comment;
  }
  return { files, comment: text(end + 22, view.getUint16(end + 20, true)) };
}

const TABLE = Uint32Array.from({ length: 256 }, (_, n) => {
  for (let bit = 0; bit < 8; bit++) n = n & 1 ? (n >>> 1) ^ 0xedb88320 : n >>> 1;
  return n;
});

export function crc32(data) {
  let crc = ~0;
  for (const byte of data) crc = TABLE[(crc ^ byte) & 0xff] ^ (crc >>> 8);
  return ~crc >>> 0;
}

function record(size, fields, ...rest) {
  const view = new DataView(new ArrayBuffer(size));
  for (const [at, bytes, value] of fields) view[`setUint${bytes * 8}`](at, value, true);
  return [new Uint8Array(view.buffer), ...rest];
}

// A zip of { path: Uint8Array }, as a Blob.
export function makeZip(files) {
  const parts = [];
  const entries = [];
  let at = 0;
  for (const [path, data] of Object.entries(files)) {
    const name = new TextEncoder().encode(path);
    // What the two headers share: the version to read it, a UTF-8 name,
    // stored, 1 January 1980, and what is in it.
    const fields = start => [
      [start, 2, 20], [start + 2, 2, 0x800], [start + 4, 2, 0], [start + 6, 2, 0], [start + 8, 2, 0x21],
      [start + 10, 4, crc32(data)], [start + 14, 4, data.length], [start + 18, 4, data.length], [start + 22, 2, name.length],
    ];
    parts.push(...record(30, [[0, 4, FILE], ...fields(4)], name, data));
    entries.push(...record(46, [[0, 4, ENTRY], [4, 2, 20], ...fields(6), [42, 4, at]], name));
    at += 30 + name.length + data.length;
  }
  const count = Object.keys(files).length;
  const size = entries.reduce((sum, part) => sum + part.length, 0);
  return new Blob([...parts, ...entries, ...record(22, [[0, 4, END], [8, 2, count], [10, 2, count], [12, 4, size], [16, 4, at]])],
    { type: 'application/zip' });
}
