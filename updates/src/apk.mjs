import { Buffer } from 'node:buffer';
import { crc32, inflateRawSync } from 'node:zlib';

const MANIFEST = Buffer.from('AndroidManifest.xml');
const MAX_XML = 1024 * 1024;
const ANDROID = 'http://schemas.android.com/apk/res/android';
const NONE = 0xffffffff;

function check(ok) {
  if (!ok) throw new Error('APK 文件或 AndroidManifest.xml 无效');
}

// Fetch only the ZIP32 directory and the one named entry. Signing blocks may
// occupy the gap between local entries and the central directory.
export async function readApkManifest(size, readRange) {
  check(Number.isSafeInteger(size) && size >= 22 && size < NONE);
  const tailStart = Math.max(0, size - 22 - 65535);
  async function read(start, end) {
    check(start >= 0 && end > start && end <= size);
    const bytes = await readRange(start, end);
    check(bytes instanceof Uint8Array && bytes.length === end - start);
    return Buffer.from(bytes.buffer, bytes.byteOffset, bytes.length);
  }
  const tail = await read(tailStart, size);
  function range(start, end) {
    check(start >= 0 && end > start && end <= size);
    return start >= tailStart ? tail.subarray(start - tailStart, end - tailStart) : read(start, end);
  }
  let e = tail.length - 22;
  while (e >= 0 && (tail.readUInt32LE(e) !== 0x06054b50 ||
    e + 22 + tail.readUInt16LE(e + 20) !== tail.length)) e--;
  check(e >= 0 && tail.readUInt32LE(e + 4) === 0);
  const count = tail.readUInt16LE(e + 10);
  const length = tail.readUInt32LE(e + 12);
  const offset = tail.readUInt32LE(e + 16);
  check(count > 0 && count <= 16384 && tail.readUInt16LE(e + 8) === count);
  check(length <= 2 * MAX_XML && offset + length === tailStart + e);
  const dir = await range(offset, offset + length);
  let pos = 0, entry;
  for (let i = 0; i < count; i++) {
    check(pos + 46 <= length && dir.readUInt32LE(pos) === 0x02014b50);
    const start = pos + 46;
    const end = start + dir.readUInt16LE(pos + 28);
    const local = dir.readUInt32LE(pos + 42);
    check(start < end && dir.readUInt16LE(pos + 34) === 0 && local + 30 <= offset);
    if (end - start === MANIFEST.length && dir.subarray(start, end).equals(MANIFEST)) {
      check(!entry);
      entry = dir.subarray(pos, start);
    }
    pos = end + dir.readUInt16LE(pos + 30) + dir.readUInt16LE(pos + 32);
  }
  check(entry && pos === length);
  const flags = entry.readUInt16LE(8);
  const method = entry.readUInt16LE(10);
  const compressed = entry.readUInt32LE(20);
  const expanded = entry.readUInt32LE(24);
  const local = entry.readUInt32LE(42);
  check(!(flags & ~0x080e) && (method === 0 || method === 8));
  check(compressed > 0 && compressed <= MAX_XML && expanded >= 8 && expanded <= MAX_XML);
  const end = local + 30 + MANIFEST.length;
  check(end + compressed <= offset);
  const header = await range(local, end);
  check(header.readUInt32LE(0) === 0x04034b50 && header.readUInt16LE(26) === MANIFEST.length);
  check(header.subarray(30).equals(MANIFEST) && header.readUInt32LE(6) === entry.readUInt32LE(8));
  // With a trailing data descriptor the local header can omit CRC and lengths.
  for (const p of [14, 18, 22]) {
    const value = header.readUInt32LE(p);
    check(value === entry.readUInt32LE(p + 2) || ((flags & 8) && value === 0));
  }
  const start = end + header.readUInt16LE(28);
  check(start + compressed <= offset);
  const payload = await range(start, start + compressed);
  let xml = payload;
  if (method === 8) {
    try {
      xml = inflateRawSync(payload, { maxOutputLength: expanded });
    } catch {
      throw new Error('APK 清单解压失败');
    }
  }
  check(xml.length === expanded && crc32(xml) === entry.readUInt32LE(16));
  return parseXml(xml);
}

// Android ResStringPool has UTF-16 unit counts, plus byte counts in UTF-8 mode.
// Decode just the names and values needed for the manifest, never arbitrary text.
function stringPool(b) {
  const count = b.readUInt32LE(8);
  const utf8 = (b.readUInt32LE(16) & 0x100) !== 0;
  const base = b.readUInt32LE(20);
  check(count > 0 && count <= 65535 && base >= 28 + count * 4 && base < b.length);
  check(b.readUInt32LE(12) === 0 && b.readUInt32LE(24) === 0);
  const decoder = new TextDecoder(utf8 ? 'utf-8' : 'utf-16le', { fatal: true, ignoreBOM: true });
  return i => {
    check(i < count);
    let p = base + b.readUInt32LE(28 + i * 4);
    function length8() {
      const n = b.readUInt8(p++);
      return n < 128 ? n : ((n & 127) << 8) | b.readUInt8(p++);
    }
    const units = utf8 ? length8() : b.readUInt16LE(p);
    check(units > 0 && units <= 1024);
    if (!utf8) p += 2;
    const bytes = utf8 ? length8() : units * 2;
    const end = p + bytes;
    check(end < b.length && (utf8 ? b[end] : b.readUInt16LE(end)) === 0);
    const value = decoder.decode(b.subarray(p, end));
    check(value.length === units && !value.includes('\0'));
    return value;
  };
}

function rootAttributes(node, text, resources) {
  check(node.readUInt32LE(16) === NONE && text(node.readUInt32LE(20)) === 'manifest');
  const count = node.readUInt16LE(28);
  check(count <= 128 && node.length === 36 + count * 20);
  let packageName, version, versionCode;
  for (let p = 36; p < node.length; p += 20) {
    const ns = node.readUInt32LE(p);
    const nameId = node.readUInt32LE(p + 4);
    const name = text(nameId);
    const resource = nameId < resources.length / 4 ? resources.readUInt32LE(4 * nameId) : 0;
    const raw = node.readUInt32LE(p + 8);
    check(node.readUInt16LE(p + 12) === 8 && node[p + 14] === 0);
    check(name !== 'versionCodeMajor' && resource !== 0x01010576);
    const type = node[p + 15];
    const value = node.readUInt32LE(p + 16);
    if (name === 'package') {
      check(!packageName && !resource && ns === NONE && type === 3);
      packageName = text(value);
      check(raw === NONE || text(raw) === packageName);
    } else if (name === 'versionCode' || resource === 0x0101021b) {
      check(!versionCode && name === 'versionCode' && resource === 0x0101021b && text(ns) === ANDROID);
      check((type === 0x10 || type === 0x11) && value > 0 && value <= 0x7fffffff);
      versionCode = value;
    } else if (name === 'versionName' || resource === 0x0101021c) {
      check(!version && name === 'versionName' && resource === 0x0101021c && text(ns) === ANDROID);
      check(type === 3);
      version = text(value);
      check(raw === NONE || text(raw) === version);
    }
  }
  check(packageName && /^[A-Za-z]\w*(\.[A-Za-z]\w*)+$/.test(packageName));
  check(version && version === version.trim() && !/[\x00-\x1f\x7f]/.test(version) && versionCode);
  return { packageName, version, versionCode };
}

function parseXml(xml) {
  check(xml.readUInt32LE(0) === 0x00080003 && xml.readUInt32LE(4) === xml.length);
  let text, resources, root, depth = 0;
  const nodes = [];
  for (let p = 8; p < xml.length;) {
    check(p + 8 <= xml.length);
    const kind = xml.readUInt16LE(p);
    const header = xml.readUInt16LE(p + 2);
    const length = xml.readUInt32LE(p + 4);
    check(length >= 8 && length % 4 === 0 && p + length <= xml.length);
    const chunk = xml.subarray(p, p + length);
    if (kind === 1) {
      check(p === 8 && header === 28 && length >= header);
      text = stringPool(chunk);
    } else if (kind === 0x180) {
      check(text && !resources && header === 8);
      resources = chunk.subarray(8);
    } else {
      check(resources && header === 16 && length >= 24);
      const name = chunk.readUInt32LE(20);
      const ns = chunk.readUInt32LE(16);
      if (kind === 0x102 || kind === 0x100) {
        check(nodes.length < 128);
        if (kind === 0x102) {
          check(length >= 36 && chunk.readUInt32LE(24) === 0x00140014);
          check(length === 36 + 20 * chunk.readUInt16LE(28));
          if (depth++ === 0) {
            check(!root);
            root = rootAttributes(chunk, text, resources);
          }
        } else check(length === 24);
        nodes.push({ kind, ns, name });
      } else {
        const prev = nodes.pop();
        check(prev && length === 24 && kind === prev.kind + 1 && ns === prev.ns && name === prev.name);
        if (kind === 0x103) depth--;
      }
    }
    p += length;
  }
  check(root && nodes.length === 0);
  return root;
}
