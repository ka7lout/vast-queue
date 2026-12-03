// Parallel Remotion film render on one big box.
// node render.mjs <siteDir> <compositionId> <outDir> '<inputProps JSON>' [chunkFrames=240] [workers] [tabsPerWorker]
// - siteDir: a pre-bundled Remotion site (bundle() output, public files inside)
// - W worker processes, each with its own Chrome; they steal frame chunks (mkdir lock) until none is left
// - every chunk is an h264 crf15 mp4; at the end they are joined with the concat demuxer (no re-encode) -> outDir/video.mp4
// - progress: outDir/status.json (frames done, frames/min)
import { createRequire } from 'module'; import fs from 'fs'; import os from 'os'; import path from 'path'; import { spawn, execFileSync } from 'child_process';
const RQ = process.env.RQ || '/workspace/rq'; const req = createRequire(RQ + '/package.json');
const [site, comp, out, propsJson, chunkS, wS, tS] = process.argv.slice(2).filter((a) => a !== '--worker');
const isWorker = process.argv.includes('--worker'); const props = JSON.parse(propsJson || '{}'); const CH = +(chunkS || 240);
fs.mkdirSync(out + '/chunks', { recursive: true }); fs.mkdirSync(out + '/claims', { recursive: true });

if (isWorker) {
  const { getCompositions, renderMedia, openBrowser } = req('@remotion/renderer'); const tabs = +tS;
  const pi = await openBrowser('chrome', { chromiumOptions: { gl: process.env.GL || 'swangle' } });
  const c0 = (await getCompositions(site, { puppeteerInstance: pi, inputProps: props, timeoutInMilliseconds: 180000 })).find((x) => x.id === comp);
  const N = c0.durationInFrames, S0 = +(process.env.START || 0), E0 = Math.min(N, +(process.env.END || N)), K = Math.ceil((E0 - S0) / CH);   // START/END: test a slice only
  for (let k = 0; k < K; k++) {
    const o = `${out}/chunks/c${String(k).padStart(4, '0')}.mp4`; if (fs.existsSync(o + '.ok')) continue;
    try { fs.mkdirSync(`${out}/claims/${k}`); } catch { continue; }   // another worker has it
    const a = S0 + k * CH, b = Math.min(E0, S0 + (k + 1) * CH) - 1;
    for (let t = 0; t < 3; t++) { try {
      await renderMedia({ composition: { ...c0, props }, serveUrl: site, codec: 'h264', crf: 15, x264Preset: 'fast', muted: true, inputProps: props,
        frameRange: [a, b], outputLocation: o, concurrency: tabs, puppeteerInstance: pi, timeoutInMilliseconds: 240000, offthreadVideoCacheSizeInBytes: 600 * 1024 * 1024,
        chromiumOptions: { gl: process.env.GL || 'swangle' } });
      fs.writeFileSync(o + '.ok', String(b - a + 1)); fs.appendFileSync(out + '/done.log', `${Date.now()} ${b - a + 1}\n`); break;
    } catch (e) { console.error(`chunk ${k} try ${t}:`, String(e).slice(0, 300)); if (t === 2) { fs.rmSync(`${out}/claims/${k}`, { recursive: true, force: true }); } } }
  }
  await pi.close({ silent: true }); process.exit(0);
}

// ---- master
const cores = os.cpus().length, ramG = os.totalmem() / 2 ** 30;
const tabsTotal = Math.max(2, Math.min(Math.floor(cores * 0.85), Math.floor(ramG / 0.7)));
const W = +(wS || Math.max(1, Math.round(tabsTotal / 10))), T = +(tS || Math.max(1, Math.floor(tabsTotal / W)));
console.log(`cores ${cores} ram ${ramG.toFixed(0)}G -> ${W} workers x ${T} tabs, chunks of ${CH}`);
const { getCompositions, openBrowser } = req('@remotion/renderer');
const pi = await openBrowser('chrome', {}); const N = (await getCompositions(site, { puppeteerInstance: pi, inputProps: props })).find((x) => x.id === comp).durationInFrames; await pi.close({ silent: true });
const S0 = +(process.env.START || 0), E0 = Math.min(N, +(process.env.END || N)), NN = E0 - S0, K = Math.ceil(NN / CH), t0 = Date.now(); console.log(`${comp}: frames ${S0}-${E0 - 1} (${NN}), ${K} chunks`);
const kids = []; for (let i = 0; i < W; i++) { const ch = spawn(process.execPath, [process.argv[1], '--worker', site, comp, out, propsJson || '{}', String(CH), String(W), String(T)], { stdio: ['ignore', 'inherit', 'inherit'] }); kids.push(new Promise((r) => ch.on('exit', r))); }
const tick = setInterval(() => { const d = fs.existsSync(out + '/done.log') ? fs.readFileSync(out + '/done.log', 'utf8').trim().split('\n').reduce((s, l) => s + (+l.split(' ')[1] || 0), 0) : 0; const m = (Date.now() - t0) / 60000;
  const st = { comp, frames: NN, done: d, min: +m.toFixed(1), fpm: Math.round(d / Math.max(m, 0.01)), eta_min: d ? +(((NN - d) / (d / m))).toFixed(1) : null, workers: W, tabs: T };
  fs.writeFileSync(out + '/status.json', JSON.stringify(st)); console.log(JSON.stringify(st)); }, 30000);
await Promise.all(kids); clearInterval(tick);
// any chunk a dead worker left behind: render it again with one worker
const miss = []; for (let k = 0; k < K; k++) if (!fs.existsSync(`${out}/chunks/c${String(k).padStart(4, '0')}.mp4.ok`)) miss.push(k);
if (miss.length) { console.log('retry chunks', miss.join(',')); for (const k of miss) fs.rmSync(`${out}/claims/${k}`, { recursive: true, force: true });
  await new Promise((r) => spawn(process.execPath, [process.argv[1], '--worker', site, comp, out, propsJson || '{}', String(CH), '1', String(Math.max(T, 8))], { stdio: 'inherit' }).on('exit', r)); }
const list = []; let total = 0; for (let k = 0; k < K; k++) { const f = `${out}/chunks/c${String(k).padStart(4, '0')}.mp4`; if (!fs.existsSync(f + '.ok')) { console.log('MISSING chunk', k); process.exit(2); } total += +fs.readFileSync(f + '.ok', 'utf8'); list.push(`file '${path.resolve(f)}'`); }
fs.writeFileSync(out + '/chunks.txt', list.join('\n') + '\n');
execFileSync('ffmpeg', ['-v', 'error', '-y', '-f', 'concat', '-safe', '0', '-i', out + '/chunks.txt', '-c', 'copy', '-movflags', '+faststart', out + '/video.mp4'], { stdio: 'inherit' });
console.log(`RENDER_OK ${total}/${NN} frames in ${((Date.now() - t0) / 60000).toFixed(1)} min`); process.exit(total === NN ? 0 : 3);
