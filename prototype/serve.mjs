import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const htmlPath = path.join(__dirname, 'standalone.html');
const iconPath = path.join(__dirname, 'apple-touch-icon.png');
const promoVideoPath = path.join(__dirname, '..', '闪存舱_FluxDrop_演进与介绍宣传片.mp4');
const PORT = Number(process.env.PORT || 5173);

const server = http.createServer((req, res) => {
  const urlPath = decodeURIComponent((req.url || '/').split('?')[0]);
  if (urlPath === '/' || urlPath === '/index.html' || urlPath === '/standalone.html') {
    fs.readFile(htmlPath, (err, data) => {
      if (err) {
        res.writeHead(500, { 'Content-Type': 'text/plain; charset=utf-8' });
        res.end('Failed to read prototype file.');
        return;
      }
      res.writeHead(200, {
        'Content-Type': 'text/html; charset=utf-8',
        'Cache-Control': 'no-store'
      });
      res.end(data);
    });
    return;
  }
  if (urlPath === '/promo.mp4' || urlPath === '/闪存舱_FluxDrop_演进与介绍宣传片.mp4') {
    fs.stat(promoVideoPath, (err, stat) => {
      if (err || !stat.isFile()) {
        res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
        res.end('Promo video not found');
        return;
      }
      const range = req.headers.range;
      if (range) {
        const parts = range.replace(/bytes=/, '').split('-');
        const start = parseInt(parts[0], 10);
        const end = parts[1] ? parseInt(parts[1], 10) : stat.size - 1;
        const chunkSize = end - start + 1;
        res.writeHead(206, {
          'Content-Range': `bytes ${start}-${end}/${stat.size}`,
          'Accept-Ranges': 'bytes',
          'Content-Length': chunkSize,
          'Content-Type': 'video/mp4'
        });
        fs.createReadStream(promoVideoPath, { start, end }).pipe(res);
      } else {
        res.writeHead(200, {
          'Content-Length': stat.size,
          'Accept-Ranges': 'bytes',
          'Content-Type': 'video/mp4'
        });
        fs.createReadStream(promoVideoPath).pipe(res);
      }
    });
    return;
  }
  if (urlPath === '/apple-touch-icon.png' || urlPath === '/favicon.png' || urlPath === '/favicon.ico') {
    fs.readFile(iconPath, (err, data) => {
      if (err) {
        res.writeHead(404);
        res.end('Icon not found');
        return;
      }
      res.writeHead(200, {
        'Content-Type': 'image/png',
        'Cache-Control': 'public, max-age=3600'
      });
      res.end(data);
    });
    return;
  }
  res.writeHead(404);
  res.end('Not found');
});

server.listen(PORT, '0.0.0.0', () => {
  console.log(`FluxDrop Prototype running locally at http://127.0.0.1:${PORT}`);
  const nets = os.networkInterfaces();
  for (const list of Object.values(nets)) {
    for (const net of list || []) {
      if (net.family === 'IPv4' && !net.internal) {
        console.log(`iPhone LAN Access (Same Wi-Fi): http://${net.address}:${PORT}`);
      }
    }
  }
});
