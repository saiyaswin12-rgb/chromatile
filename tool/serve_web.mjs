// Serves the web build so the game can be played in a browser (GATE-S18).
//
//   flutter build web --release --no-web-resources-cdn   (once, ~3 min)
//   cd tool; npm run serve            → open http://localhost:8080
//
// Plain static file server for build/web on 127.0.0.1 only (no outside
// access). Stop it with Ctrl+C.
import { createServer } from 'node:http';
import { readFileSync, existsSync, statSync } from 'node:fs';
import { join, extname, resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const webDir = resolve(here, '..', 'build', 'web');
const port = Number(process.argv[2] ?? 8080);

if (!existsSync(join(webDir, 'index.html'))) {
  console.error('No build/web yet: run  flutter build web --release --no-web-resources-cdn');
  process.exit(2);
}
const mime = {
  '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript',
  '.wasm': 'application/wasm', '.json': 'application/json', '.ttf': 'font/ttf',
  '.otf': 'font/otf', '.png': 'image/png', '.css': 'text/css', '.frag': 'application/octet-stream',
};
createServer((req, res) => {
  let p = decodeURIComponent(new URL(req.url, 'http://x').pathname);
  if (p.endsWith('/')) p += 'index.html';
  const f = join(webDir, p);
  if (!f.startsWith(webDir) || !existsSync(f) || statSync(f).isDirectory()) {
    res.writeHead(404);
    res.end();
    return;
  }
  res.writeHead(200, { 'Content-Type': mime[extname(f)] ?? 'application/octet-stream' });
  res.end(readFileSync(f));
}).listen(port, '127.0.0.1', () => {
  console.log(`Chromatile: open http://localhost:${port}  (Ctrl+C to stop)`);
  console.log('Tip: open the browser\'s device toolbar (F12, then Ctrl+Shift+M) and pick a phone for the real layout.');
});
