import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const PORT = Number(process.env.SYNC_PORT || 5178);
const DATA_DIR = path.join(__dirname, 'hub_storage');
const VAULTS_DIR = path.join(DATA_DIR, 'vaults');
const BLOBS_DIR = path.join(DATA_DIR, 'blobs');
const WEB_HTML_PATH = path.join(__dirname, 'pc-web.html');
const ICON_PATH = path.join(__dirname, '..', 'prototype', 'apple-touch-icon.png');

fs.mkdirSync(VAULTS_DIR, { recursive: true });
fs.mkdirSync(BLOBS_DIR, { recursive: true });

function getLanUrls() {
  const urls = [];
  const nets = os.networkInterfaces();
  for (const list of Object.values(nets)) {
    for (const net of list || []) {
      if (net.family === 'IPv4' && !net.internal && !net.address.startsWith('198.18.')) {
        urls.push(`http://${net.address}:${PORT}`);
      }
    }
  }
  if (urls.length === 0) {
    for (const list of Object.values(nets)) {
      for (const net of list || []) {
        if (net.family === 'IPv4' && !net.internal) {
          urls.push(`http://${net.address}:${PORT}`);
        }
      }
    }
  }
  return urls;
}

function sanitizeHex(str) {
  return String(str || '').trim().toLowerCase().replace(/[^a-f0-9]/g, '');
}

function vaultFilePath(vaultId) {
  return path.join(VAULTS_DIR, `${vaultId}.json`);
}

function loadVault(vaultId) {
  const fp = vaultFilePath(vaultId);
  if (!fs.existsSync(fp)) {
    return { items: [], deletedIds: [] };
  }
  try {
    const raw = JSON.parse(fs.readFileSync(fp, 'utf8'));
    return {
      items: Array.isArray(raw.items) ? raw.items : [],
      deletedIds: Array.isArray(raw.deletedIds) ? raw.deletedIds : []
    };
  } catch {
    return { items: [], deletedIds: [] };
  }
}

function saveVault(vaultId, data) {
  const fp = vaultFilePath(vaultId);
  const tmp = `${fp}.tmp`;
  fs.writeFileSync(tmp, JSON.stringify(data, null, 2), 'utf8');
  fs.renameSync(tmp, fp);
}

// Auto-clean expired unpinned items older than grace window (24h past expiration)
function sweepExpiredVaults() {
  const now = Date.now();
  const graceMs = 24 * 3600 * 1000;
  const referencedBlobs = new Set();

  for (const file of fs.readdirSync(VAULTS_DIR)) {
    if (!file.endsWith('.json')) continue;
    const vaultId = file.slice(0, -5);
    const v = loadVault(vaultId);
    const before = v.items.length;
    v.items = v.items.filter((it) => {
      if (it.pinned || !it.expiresAtMs) return true;
      return it.expiresAtMs + graceMs > now;
    });
    if (v.items.length !== before) {
      saveVault(vaultId, v);
    }
    for (const it of v.items) {
      if (it.sha256) referencedBlobs.add(it.sha256.toLowerCase());
    }
  }

  for (const bfile of fs.readdirSync(BLOBS_DIR)) {
    if (!bfile.endsWith('.bin')) continue;
    const sha = bfile.slice(0, -4).toLowerCase();
    const full = path.join(BLOBS_DIR, bfile);
    try {
      const st = fs.statSync(full);
      if (!referencedBlobs.has(sha) && now - st.mtimeMs > 3600 * 1000) {
        fs.unlinkSync(full);
      }
    } catch {}
  }
}
setInterval(sweepExpiredVaults, 10 * 60 * 1000);

function readBodyBuffer(req, maxBytes = 512 * 1024 * 1024) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let total = 0;
    req.on('data', (chunk) => {
      total += chunk.length;
      if (total > maxBytes) {
        reject(new Error('Payload too large'));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on('end', () => resolve(Buffer.concat(chunks)));
    req.on('error', reject);
  });
}

function setCors(res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, HEAD, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, X-Vault-Id');
}

const server = http.createServer(async (req, res) => {
  setCors(res);
  if (req.method === 'OPTIONS') {
    res.writeHead(204);
    res.end();
    return;
  }

  const urlPath = decodeURIComponent((req.url || '/').split('?')[0]);

  // 1. PC Browser Web UI & Assets
  if (req.method === 'GET' && (urlPath === '/' || urlPath === '/index.html' || urlPath === '/pc')) {
    fs.readFile(WEB_HTML_PATH, (err, buf) => {
      if (err) {
        res.writeHead(500, { 'Content-Type': 'text/plain; charset=utf-8' });
        res.end('PC Web UI missing');
        return;
      }
      res.writeHead(200, {
        'Content-Type': 'text/html; charset=utf-8',
        'Cache-Control': 'no-store'
      });
      res.end(buf);
    });
    return;
  }

  if (req.method === 'GET' && (urlPath === '/apple-touch-icon.png' || urlPath === '/favicon.png' || urlPath === '/favicon.ico')) {
    fs.readFile(ICON_PATH, (err, buf) => {
      if (err) {
        res.writeHead(404);
        res.end();
        return;
      }
      res.writeHead(200, { 'Content-Type': 'image/png' });
      res.end(buf);
    });
    return;
  }

  if (req.method === 'GET' && urlPath === '/api/v1/host-info') {
    res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8' });
    res.end(JSON.stringify({
      ok: true,
      port: PORT,
      hostname: os.hostname(),
      lanUrls: getLanUrls()
    }));
    return;
  }

  // 2. Authenticated Vault Endpoints (Keyed by SHA-256 Derived Vault ID)
  const vaultId = sanitizeHex(req.headers['x-vault-id']);
  if (urlPath.startsWith('/api/v1/')) {
    if (!vaultId || vaultId.length < 16) {
      res.writeHead(401, { 'Content-Type': 'application/json; charset=utf-8' });
      res.end(JSON.stringify({ ok: false, error: 'Missing X-Vault-Id header' }));
      return;
    }

    if (req.method === 'GET' && urlPath === '/api/v1/vault') {
      const vault = loadVault(vaultId);
      res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8' });
      res.end(JSON.stringify({
        ok: true,
        serverTimeMs: Date.now(),
        items: vault.items,
        deletedIds: vault.deletedIds
      }));
      return;
    }

    if (req.method === 'POST' && urlPath === '/api/v1/vault/upsert') {
      try {
        const buf = await readBodyBuffer(req, 8 * 1024 * 1024);
        const incoming = JSON.parse(buf.toString('utf8'));
        if (!incoming || !incoming.id) throw new Error('Invalid item');
        const idLower = String(incoming.id).toLowerCase();
        const vault = loadVault(vaultId);

        vault.deletedIds = vault.deletedIds.filter((d) => d !== idLower);
        const idx = vault.items.findIndex((it) => String(it.id).toLowerCase() === idLower);
        const normalized = {
          id: idLower,
          type: incoming.type || 'note',
          title: incoming.title || '未命名',
          content: incoming.content || '',
          domain: incoming.domain || null,
          fileExt: incoming.fileExt || null,
          originalFileName: incoming.originalFileName || incoming.title || null,
          sizeMB: Number(incoming.sizeMB || 0.02),
          createdAtMs: Number(incoming.createdAtMs || Date.now()),
          ttlHours: incoming.ttlHours ?? null,
          expiresAtMs: incoming.expiresAtMs ?? null,
          pinned: Boolean(incoming.pinned),
          topped: Boolean(incoming.topped),
          sha256: incoming.sha256 ? sanitizeHex(incoming.sha256) : null,
          hasBlob: Boolean(incoming.hasBlob),
          previewBase64: incoming.previewBase64 || null,
          originDevice: incoming.originDevice || 'PC',
          updatedAtMs: Number(incoming.updatedAtMs || Date.now())
        };

        if (idx >= 0) {
          if (normalized.updatedAtMs >= (vault.items[idx].updatedAtMs || 0)) {
            vault.items[idx] = { ...vault.items[idx], ...normalized };
          }
        } else {
          vault.items.unshift(normalized);
        }
        vault.items.sort((a, b) => {
          if (Boolean(a.topped) !== Boolean(b.topped)) return a.topped ? -1 : 1;
          return (b.createdAtMs || 0) - (a.createdAtMs || 0);
        });
        saveVault(vaultId, vault);

        res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8' });
        res.end(JSON.stringify({ ok: true }));
      } catch (e) {
        res.writeHead(400, { 'Content-Type': 'application/json; charset=utf-8' });
        res.end(JSON.stringify({ ok: false, error: e.message }));
      }
      return;
    }

    if (req.method === 'POST' && urlPath === '/api/v1/vault/delete') {
      try {
        const buf = await readBodyBuffer(req, 64 * 1024);
        const body = JSON.parse(buf.toString('utf8'));
        const idLower = String(body.id || '').toLowerCase();
        if (idLower) {
          const vault = loadVault(vaultId);
          vault.items = vault.items.filter((it) => String(it.id).toLowerCase() !== idLower);
          if (!vault.deletedIds.includes(idLower)) {
            vault.deletedIds.push(idLower);
            if (vault.deletedIds.length > 500) vault.deletedIds = vault.deletedIds.slice(-500);
          }
          saveVault(vaultId, vault);
        }
        res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8' });
        res.end(JSON.stringify({ ok: true }));
      } catch (e) {
        res.writeHead(400, { 'Content-Type': 'application/json; charset=utf-8' });
        res.end(JSON.stringify({ ok: false, error: e.message }));
      }
      return;
    }

    // 3. Content-Addressed SHA-256 Binary Blobs (Deduplicated & Integrity-Verified!)
    if (urlPath.startsWith('/api/v1/blobs/')) {
      const sha = sanitizeHex(urlPath.slice('/api/v1/blobs/'.length));
      if (sha.length !== 64) {
        res.writeHead(400, { 'Content-Type': 'application/json; charset=utf-8' });
        res.end(JSON.stringify({ ok: false, error: 'Invalid SHA-256' }));
        return;
      }
      const blobPath = path.join(BLOBS_DIR, `${sha}.bin`);

      if (req.method === 'HEAD') {
        if (fs.existsSync(blobPath)) {
          const st = fs.statSync(blobPath);
          res.writeHead(200, { 'Content-Length': st.size });
        } else {
          res.writeHead(404);
        }
        res.end();
        return;
      }

      if (req.method === 'PUT') {
        try {
          const data = await readBodyBuffer(req);
          const actualSha = crypto.createHash('sha256').update(data).digest('hex');
          if (actualSha !== sha) {
            res.writeHead(422, { 'Content-Type': 'application/json; charset=utf-8' });
            res.end(JSON.stringify({ ok: false, error: 'SHA-256 mismatch', expected: sha, actual: actualSha }));
            return;
          }
          if (!fs.existsSync(blobPath)) {
            const tmp = `${blobPath}.${process.pid}.tmp`;
            fs.writeFileSync(tmp, data);
            fs.renameSync(tmp, blobPath);
          }
          res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8' });
          res.end(JSON.stringify({ ok: true, sha256: sha, bytes: data.length }));
        } catch (e) {
          res.writeHead(500, { 'Content-Type': 'application/json; charset=utf-8' });
          res.end(JSON.stringify({ ok: false, error: e.message }));
        }
        return;
      }

      if (req.method === 'GET') {
        if (!fs.existsSync(blobPath)) {
          res.writeHead(404, { 'Content-Type': 'application/json; charset=utf-8' });
          res.end(JSON.stringify({ ok: false, error: 'Blob not found' }));
          return;
        }
        const st = fs.statSync(blobPath);
        res.writeHead(200, {
          'Content-Type': 'application/octet-stream',
          'Content-Length': st.size,
          'X-Content-SHA256': sha
        });
        fs.createReadStream(blobPath).pipe(res);
        return;
      }
    }
  }

  res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
  res.end('Not found');
});

server.listen(PORT, '0.0.0.0', () => {
  console.log(`FluxDrop PC Web & Sync Hub running at http://127.0.0.1:${PORT}`);
  for (const url of getLanUrls()) {
    console.log(`iPhone Pairing Endpoint (LAN): ${url}`);
  }
});
