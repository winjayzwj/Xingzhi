import { crc32, deflateRawSync } from 'node:zlib';
const expected = { packageName: 'com.winjay.xingzhi', version: '1.0.0', versionCode: 1 };
const cat = (...parts) => Buffer.concat(parts);
function ints(width, values) {
  const b = Buffer.alloc(values.length * width);
  values.forEach((n, i) => b.writeUIntLE(n, i * width, width));
  return b;
}
const u16 = (...values) => ints(2, values);
const u32 = (...values) => ints(4, values);
const nil = 0xffffffff;

// Minimal binary XML + single-entry ZIP fixture, usable without a Flutter SDK.
function axml({ utf8 = false, code = 1, name = expected.version, pkg = expected.packageName,
  codeType = 16, id = 0x0101021b, duplicate = false, ns = 2, root = 4 } = {}) {
  const chunk = (type, header, body) => cat(u16(type, header), u32(body.length + 8), body);
  const strings = ['versionCode', 'versionName', 'http://schemas.android.com/apk/res/android',
    'android', 'manifest', 'package', pkg, name];
  const offsets = [];
  let pos = 0;
  const pool = strings.map(s => {
    offsets.push(pos);
    const data = Buffer.from(s, utf8 ? 'utf8' : 'utf16le');
    const len = n => n < 128 ? Buffer.from([n]) : Buffer.from([128 | (n >> 8), n & 255]);
    const entry = utf8 ? cat(len(s.length), len(data.length), data, Buffer.alloc(1))
      : cat(u16(s.length), data, u16(0));
    pos += entry.length;
    return entry;
  });
  const dictionary = chunk(1, 28, cat(u32(strings.length, 0, utf8 ? 256 : 0,
    28 + 4 * offsets.length, 0, ...offsets), ...pool, Buffer.alloc((4 - pos % 4) % 4)));
  const node = (kind, a, b, extra = Buffer.alloc(0)) => chunk(kind, 16, cat(u32(1, nil, a, b), extra));
  const attr = (space, key, type, value) => cat(u32(space, key, type === 3 ? value : nil),
    u16(8, type << 8), u32(value));
  const fields = [attr(ns, 0, codeType, code), attr(2, 1, 3, 7), attr(nil, 5, 3, 6)];
  if (duplicate) fields.push(fields[0]);
  return chunk(3, 8, cat(dictionary, chunk(0x180, 8, u32(id, 0x0101021c)),
    node(0x100, 3, 2), node(0x102, nil, root, cat(u16(20, 20, fields.length, 0, 0, 0), ...fields)),
    node(0x103, nil, root), node(0x101, 3, 2)));
}

function zip(xml, { method = 8, flags = 0, duplicate = false, declared = xml.length,
  name = 'AndroidManifest.xml', comment = Buffer.alloc(0) } = {}) {
  const data = method === 0 ? xml : deflateRawSync(xml);
  const common = cat(u16(20, flags, method, 0, 0), u32(crc32(xml), data.length, declared), u16(name.length, 0));
  const file = cat(u32(0x04034b50), common, Buffer.from(name), data);
  const entry = cat(u32(0x02014b50), u16(20), common, u16(0, 0, 0), u32(0, 0), Buffer.from(name));
  const count = duplicate ? 2 : 1;
  const dir = duplicate ? cat(entry, entry) : entry;
  return cat(file, dir, u32(0x06054b50, 0), u16(count, count), u32(dir.length, file.length),
    u16(comment.length), comment);
}

export { expected, cat, nil, axml, zip };
