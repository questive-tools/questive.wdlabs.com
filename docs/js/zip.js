// The files in a zip made by import.pl, which stores them uncompressed, as
// { path: Uint8Array }.
export function readZip(buffer) {
  const view = new DataView(buffer);
  // The end record is last, before a comment of any length up to 64 KiB.
  let end = buffer.byteLength - 22;
  while (end >= 0 && view.getUint32(end, true) !== 0x06054b50) end--;
  if (end < 0) throw new Error('not a zip');

  const files = {};
  let at = view.getUint32(end + 16, true);
  for (let n = view.getUint16(end + 10, true); n > 0; n--) {
    if (view.getUint32(at, true) !== 0x02014b50) throw new Error('bad zip');
    const [method, size, name, extra, comment, header] = [
      view.getUint16(at + 10, true), view.getUint32(at + 24, true), view.getUint16(at + 28, true),
      view.getUint16(at + 30, true), view.getUint16(at + 32, true), view.getUint32(at + 42, true),
    ];
    const path = new TextDecoder().decode(new Uint8Array(buffer, at + 46, name));
    if (!path.endsWith('/')) {
      if (method !== 0) throw new Error(`${path} is compressed`);
      const start = header + 30 + view.getUint16(header + 26, true) + view.getUint16(header + 28, true);
      files[path] = new Uint8Array(buffer.slice(start, start + size));
    }
    at += 46 + name + extra + comment;
  }
  return files;
}
