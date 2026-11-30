/**
 * 闪存舱 · FluxDrop — 100% Free Serverless Cloud Sync Backend
 * Stack: Cloudflare Workers + Cloudflare D1 (Metadata) + Cloudflare R2 (Zero-Egress Encrypted/Addressed Blobs)
 * by KevinStudio · 等待上架 iOS，后续会适配 Android、HarmonyOS
 *
 * Deploy (Free Cloudflare Account):
 *   1. npx wrangler d1 create fluxdrop-db
 *   2. npx wrangler r2 bucket create fluxdrop-blobs
 *   3. npx wrangler deploy
 */

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, PUT, HEAD, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, X-Vault-Id'
};

async function sha256Hex(buffer) {
  const digest = await crypto.subtle.digest('SHA-256', buffer);
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

async function ensureSchema(db) {
  await db.batch([
    db.prepare(`CREATE TABLE IF NOT EXISTS vault_items (
      vault_id TEXT NOT NULL,
      id TEXT NOT NULL,
      payload_json TEXT NOT NULL,
      expires_at_ms INTEGER,
      pinned INTEGER DEFAULT 0,
      updated_at_ms INTEGER NOT NULL,
      PRIMARY KEY (vault_id, id)
    )`),
    db.prepare(`CREATE TABLE IF NOT EXISTS vault_tombstones (
      vault_id TEXT NOT NULL,
      id TEXT NOT NULL,
      deleted_at_ms INTEGER NOT NULL,
      PRIMARY KEY (vault_id, id)
    )`)
  ]);
}

export default {
  async fetch(request, env) {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    const url = new URL(request.url);
    const vaultId = (request.headers.get('X-Vault-Id') || '').trim().toLowerCase().replace(/[^a-f0-9]/g, '');
    if (!vaultId || vaultId.length < 16) {
      return Response.json({ ok: false, error: 'Missing X-Vault-Id' }, { status: 401, headers: CORS_HEADERS });
    }

    await ensureSchema(env.DB);

    if (request.method === 'GET' && url.pathname === '/api/v1/vault') {
      const rows = await env.DB.prepare('SELECT payload_json FROM vault_items WHERE vault_id = ? ORDER BY updated_at_ms DESC')
        .bind(vaultId).all();
      const dels = await env.DB.prepare('SELECT id FROM vault_tombstones WHERE vault_id = ? ORDER BY deleted_at_ms DESC LIMIT 300')
        .bind(vaultId).all();
      const items = (rows.results || []).map((r) => JSON.parse(r.payload_json));
      const deletedIds = (dels.results || []).map((r) => r.id);
      return Response.json({ ok: true, serverTimeMs: Date.now(), items, deletedIds }, { headers: CORS_HEADERS });
    }

    if (request.method === 'POST' && url.pathname === '/api/v1/vault/upsert') {
      const item = await request.json();
      const id = String(item.id || '').toLowerCase();
      const updatedAtMs = Number(item.updatedAtMs || Date.now());
      await env.DB.batch([
        env.DB.prepare('DELETE FROM vault_tombstones WHERE vault_id = ? AND id = ?').bind(vaultId, id),
        env.DB.prepare(`INSERT INTO vault_items (vault_id, id, payload_json, expires_at_ms, pinned, updated_at_ms)
          VALUES (?, ?, ?, ?, ?, ?)
          ON CONFLICT(vault_id, id) DO UPDATE SET
            payload_json = excluded.payload_json,
            expires_at_ms = excluded.expires_at_ms,
            pinned = excluded.pinned,
            updated_at_ms = excluded.updated_at_ms
          WHERE excluded.updated_at_ms >= vault_items.updated_at_ms`)
          .bind(vaultId, id, JSON.stringify(item), item.expiresAtMs || null, item.pinned ? 1 : 0, updatedAtMs)
      ]);
      return Response.json({ ok: true }, { headers: CORS_HEADERS });
    }

    if (request.method === 'POST' && url.pathname === '/api/v1/vault/delete') {
      const body = await request.json();
      const id = String(body.id || '').toLowerCase();
      await env.DB.batch([
        env.DB.prepare('DELETE FROM vault_items WHERE vault_id = ? AND id = ?').bind(vaultId, id),
        env.DB.prepare('INSERT OR REPLACE INTO vault_tombstones (vault_id, id, deleted_at_ms) VALUES (?, ?, ?)')
          .bind(vaultId, id, Date.now())
      ]);
      return Response.json({ ok: true }, { headers: CORS_HEADERS });
    }

    if (url.pathname.startsWith('/api/v1/blobs/')) {
      const sha = url.pathname.slice('/api/v1/blobs/'.length).toLowerCase().replace(/[^a-f0-9]/g, '');
      if (sha.length !== 64) {
        return Response.json({ ok: false, error: 'Invalid SHA-256' }, { status: 400, headers: CORS_HEADERS });
      }
      const objectKey = `blobs/${sha}.bin`;

      if (request.method === 'HEAD') {
        const head = await env.BLOBS.head(objectKey);
        return new Response(null, { status: head ? 200 : 404, headers: CORS_HEADERS });
      }

      if (request.method === 'PUT') {
        const buf = await request.arrayBuffer();
        const actual = await sha256Hex(buf);
        if (actual !== sha) {
          return Response.json({ ok: false, error: 'SHA-256 mismatch' }, { status: 422, headers: CORS_HEADERS });
        }
        const existing = await env.BLOBS.head(objectKey);
        if (!existing) {
          await env.BLOBS.put(objectKey, buf, { httpMetadata: { contentType: 'application/octet-stream' } });
        }
        return Response.json({ ok: true, sha256: sha }, { headers: CORS_HEADERS });
      }

      if (request.method === 'GET') {
        const obj = await env.BLOBS.get(objectKey);
        if (!obj) return Response.json({ ok: false, error: 'Not found' }, { status: 404, headers: CORS_HEADERS });
        return new Response(obj.body, {
          status: 200,
          headers: { ...CORS_HEADERS, 'Content-Type': 'application/octet-stream', 'X-Content-SHA256': sha }
        });
      }
    }

    return new Response('FluxDrop Cloud Sync Worker Ready', { status: 200, headers: CORS_HEADERS });
  },

  // Daily Automatic TTL Cleanup so Free R2 10GB Storage Never Fills Up!
  async scheduled(_event, env) {
    await ensureSchema(env.DB);
    const cutoff = Date.now() - 24 * 3600 * 1000;
    await env.DB.prepare('DELETE FROM vault_items WHERE pinned = 0 AND expires_at_ms IS NOT NULL AND expires_at_ms < ?')
      .bind(cutoff).run();
  }
};
