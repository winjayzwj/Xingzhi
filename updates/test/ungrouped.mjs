// Seed the previous multi-app SQLite layout, then swap the running Worker in place.
import { DurableObject } from 'cloudflare:workers';

export default {
  fetch(request, env) { return env.RELEASES.getByName('android').fetch(request); }
};
export class ReleaseStore extends DurableObject {
  async fetch(request) {
    const rows = await request.json();
    const db = this.ctx.storage.sql;
    db.exec('CREATE TABLE apps (slug TEXT PRIMARY KEY, name TEXT, platform TEXT, packageName TEXT, repo TEXT, uid TEXT, autoSync INTEGER, syncResult TEXT, syncedKey TEXT)');
    db.exec('CREATE TABLE sessions (hash TEXT PRIMARY KEY, expires INTEGER, keyId TEXT)');
    db.exec('CREATE TABLE builds (id TEXT PRIMARY KEY, slug TEXT REFERENCES apps(slug), version TEXT, versionCode INTEGER, status TEXT, externalUrl TEXT)');
    for (const [slug,name,platform,repo] of rows) {
      db.exec('INSERT INTO apps VALUES (?,?,?,?,?,?,?,?,?)',slug,name,platform,'',repo,'uid-'+slug,1,'{"status":"current"}','tag-'+slug);
    }
    db.exec("INSERT INTO builds VALUES ('active-id',?,'1.0.14',14,'active','https://example.org/download')",rows[0][0]);
    return new Response('ok');
  }
}
