import assert from 'node:assert/strict';
import { existsSync } from 'node:fs';
import { open } from 'node:fs/promises';
import test from 'node:test';
import { expected, cat, nil, axml, zip } from './fixture.mjs';
import { readApkManifest } from '../src/apk.mjs';

const apkPath = new URL('../../build/app/outputs/flutter-apk/app-release.apk', import.meta.url);

test('Flutter release APK reads a bounded number of bytes, including its late manifest',
  { skip: !existsSync(apkPath) && 'Build the local ARM64 APK to verify it' }, async () => {
    const file = await open(apkPath);
    try {
      const { size } = await file.stat();
      let fetched = 0;
      const actual = await readApkManifest(size, async (start, end) => {
        assert(start >= 0 && end <= size && start < end);
        fetched += end - start;
        const { buffer, bytesRead } = await file.read(Buffer.alloc(end - start), 0, end - start, start);
        assert.equal(bytesRead, end - start);
        return buffer;
      });
      assert.equal(actual.packageName, expected.packageName);
      assert(actual.version.length && actual.versionCode > 0);
      assert(fetched < 512 * 1024);
    } finally {
      await file.close();
    }
  });

const parse = b => readApkManifest(b.length, async (s, e) => b.subarray(s, e));

test('stored and deflated entries, UTF-8 and UTF-16, ZIP comments, nonzero buffer offsets', async () => {
  for (const method of [0, 8]) {
    for (const utf8 of [true, false]) {
      const archive = zip(axml({ utf8 }), { method, flags: 0x800, comment: Buffer.alloc(65535) });
      assert.deepEqual(await parse(cat(Buffer.alloc(3), archive).subarray(3)), expected);
    }
  }
  const name = '小习惯'.repeat(45);
  assert.deepEqual(await parse(zip(axml({ utf8: true, name, code: 35 }))),
    { ...expected, version: name, versionCode: 35 });
});

test('truncation, duplicate entries, encryption, wrong local name, bad CRC and short reads fail', async () => {
  const xml = axml(), valid = zip(xml);
  const wrongName = Buffer.from(valid);
  wrongName[30] ^= 1;
  const badCRC = zip(xml, { method: 0 });
  badCRC[49 + 20] ^= 1;
  for (const bytes of [Buffer.alloc(50), wrongName, badCRC, valid.subarray(0, -1),
    zip(xml, { name: 'not-manifest' }), zip(xml, { duplicate: true }), zip(xml, { flags: 1 }),
    zip(xml, { method: 99 })]) {
    await assert.rejects(parse(bytes));
  }
  await assert.rejects(readApkManifest(valid.length, async () => valid.subarray(1)));
});

test('rejects oversized directory or manifest and caps real inflation despite a false size', async () => {
  const oversized = 1024 * 1024 + 1;
  await assert.rejects(parse(zip(axml(), { declared: oversized })));
  await assert.rejects(parse(zip(Buffer.alloc(oversized), { declared: 256 })), /解压失败/);
  const end = zip(axml()).subarray(-22);
  end.writeUInt32LE(3 * 1024 * 1024, 12);
  end.writeUInt32LE(100, 16);
  let reads = 0;
  await assert.rejects(readApkManifest(3 * 1024 * 1024 + 122, async () => {
    reads++;
    return cat(Buffer.alloc(65535), end);
  }));
  assert.equal(reads, 1);
});

test('AXML must have a complete manifest root and unambiguous typed Android attributes', async () => {
  for (const options of [{ code: 0 }, { code: nil }, { codeType: 3 }, { pkg: 'bad/name' },
    { name: '1\n2' }, { name: '' }, { ns: 3 }, { id: 0 }, { duplicate: true }, { root: 5 }]) {
    await assert.rejects(parse(zip(axml(options))), JSON.stringify(options));
  }
  const broken = axml();
  broken.writeUInt32LE(0, 12);
  const missingEnd = axml().subarray(0, -24);
  missingEnd.writeUInt32LE(missingEnd.length, 4);
  for (const xml of [broken, missingEnd, Buffer.from('<manifest/>')]) await assert.rejects(parse(zip(xml)));
});
