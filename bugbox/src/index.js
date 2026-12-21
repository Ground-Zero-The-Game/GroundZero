// bugbox Worker. Game: POST a zip (body) + X-GZ-* headers -> private R2 (zips/<id>.zip + manifests/<id>.json). Nothing goes to GitHub.
// Triage (Authorization: Bearer TRIAGE_KEY):
//   GET  /reports                -> manifests not yet triaged (oldest first, max 20)
//   GET  /reports/<id>/zip       -> the zip
//   POST /reports/<id>/triaged   -> body {"owner":"weapons","issue":"..."} marks it done
import { readZipFile } from './zip.js';
const dec = (v, n) => { try { return decodeURIComponent(v || '').slice(0, n); } catch { return ''; } };
const json = (o, status = 200) => new Response(JSON.stringify(o), { status, headers: { 'Content-Type': 'application/json' } });
const authed = (req, env) => !!env.TRIAGE_KEY && req.headers.get('Authorization') === 'Bearer ' + env.TRIAGE_KEY;

export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    const m = url.pathname.match(/^\/reports(?:\/([\w-]+)\/(zip|triaged))?$/);
    if (m) {
      if (!authed(req, env)) return new Response('forbidden', { status: 403 });
      if (!m[1] && req.method === 'GET') {
        const list = await env.BUGS.list({ prefix: 'manifests/', limit: 200 });
        const out = [];
        for (const o of list.objects) {
          const mf = await (await env.BUGS.get(o.key)).json();
          if (!mf.triaged) out.push(mf);
          if (out.length >= 20) break;
        }
        return json(out);
      }
      if (m[2] === 'zip' && req.method === 'GET') {
        const o = await env.BUGS.get(`zips/${m[1]}.zip`);
        return o ? new Response(o.body, { headers: { 'Content-Type': 'application/zip' } }) : new Response('none', { status: 404 });
      }
      if (m[2] === 'triaged' && req.method === 'POST') {
        const o = await env.BUGS.get(`manifests/${m[1]}.json`);
        if (!o) return new Response('none', { status: 404 });
        const mf = await o.json(); let b = {}; try { b = await req.json(); } catch {}
        mf.triaged = true; mf.owner = String(b.owner || '').slice(0, 40); mf.triaged_at = new Date().toISOString();
        await env.BUGS.put(`manifests/${m[1]}.json`, JSON.stringify(mf));
        return json({ ok: true });
      }
      return new Response('method', { status: 405 });
    }

    if (req.method === 'GET') return new Response('bugbox ok');
    if (req.method !== 'POST') return new Response('method', { status: 405 });
    if (req.headers.get('X-GZ-Client') !== 'gz-bugbox-1') return new Response('forbidden', { status: 403 });
    if (env.LIMITER) {
      const ip = req.headers.get('CF-Connecting-IP') || 'x';
      if (!(await env.LIMITER.limit({ key: ip })).success) return new Response('slow down', { status: 429 });
    }
    const max = parseInt(env.MAX_BYTES || '8000000', 10);
    if (parseInt(req.headers.get('Content-Length') || '0', 10) > max) return new Response('too big', { status: 413 });
    const buf = await req.arrayBuffer();
    if (buf.byteLength < 100 || buf.byteLength > max) return new Response('bad size', { status: 413 });
    const head = new Uint8Array(buf, 0, 2);
    if (head[0] !== 0x50 || head[1] !== 0x4b) return new Response('not a zip', { status: 400 }); // "PK"

    const id = new Date().toISOString().replace(/[:.]/g, '-') + '_' + crypto.randomUUID().slice(0, 6);
    const manifest = { id, ts: new Date().toISOString(), size: buf.byteLength, triaged: false,
      build: dec(req.headers.get('X-GZ-Build'), 80) || '?', note: dec(req.headers.get('X-GZ-Note'), 600), state: dec(req.headers.get('X-GZ-State'), 1500) };
    await env.BUGS.put(`zips/${id}.zip`, buf);
    // Claude cannot listen to wav files: turn the voice into text with Workers AI Whisper. A failure never loses the report.
    manifest.transcript = '';
    try {
      const wav = env.AI ? await readZipFile(buf, 'voice.wav') : null;
      if (wav && wav.length > 1000) {
        const r = await env.AI.run('@cf/openai/whisper', { audio: [...wav] });
        manifest.transcript = String(r.text || '').slice(0, 4000);
        await env.BUGS.put(`transcripts/${id}.txt`, manifest.transcript);
      }
    } catch (e) { manifest.transcript_error = String(e).slice(0, 200); }
    await env.BUGS.put(`manifests/${id}.json`, JSON.stringify(manifest));
    return json({ ok: true, id });
  }
};
