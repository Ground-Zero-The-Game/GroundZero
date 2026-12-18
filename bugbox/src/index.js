// bugbox Worker: POST a zip (body) + X-GZ-* headers -> commit to `bugreports` branch -> open a `bug` issue.
const GH = 'https://api.github.com';

function b64(buf) {
  const u = new Uint8Array(buf); let s = '';
  for (let i = 0; i < u.length; i += 0x8000) s += String.fromCharCode.apply(null, u.subarray(i, i + 0x8000));
  return btoa(s);
}
const dec = (v, n) => { try { return decodeURIComponent(v || '').slice(0, n); } catch { return ''; } };

async function gh(env, method, path, body) {
  const r = await fetch(GH + path, {
    method, headers: { Authorization: 'Bearer ' + env.GITHUB_TOKEN, Accept: 'application/vnd.github+json',
      'User-Agent': 'gz-bugbox', 'X-GitHub-Api-Version': '2022-11-28', 'Content-Type': 'application/json' },
    body: body ? JSON.stringify(body) : undefined });
  const t = await r.text(); let j = null; try { j = JSON.parse(t); } catch {}
  return { ok: r.ok, status: r.status, json: j };
}

async function ensureBranch(env) {
  const ref = await gh(env, 'GET', `/repos/${env.REPO}/git/ref/heads/${env.BRANCH}`);
  if (ref.ok) return true;
  const repo = await gh(env, 'GET', `/repos/${env.REPO}`);
  if (!repo.ok) return false;
  const base = await gh(env, 'GET', `/repos/${env.REPO}/git/ref/heads/${repo.json.default_branch}`);
  if (!base.ok) return false;
  const mk = await gh(env, 'POST', `/repos/${env.REPO}/git/refs`, { ref: 'refs/heads/' + env.BRANCH, sha: base.json.object.sha });
  return mk.ok;
}

export default {
  async fetch(req, env) {
    if (req.method === 'GET') return new Response('bugbox ok');
    if (req.method !== 'POST') return new Response('method', { status: 405 });
    if (req.headers.get('X-GZ-Client') !== 'gz-bugbox-1') return new Response('forbidden', { status: 403 });
    if (!env.GITHUB_TOKEN) return new Response('not configured', { status: 503 });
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
    const build = dec(req.headers.get('X-GZ-Build'), 80) || '?';
    const note = dec(req.headers.get('X-GZ-Note'), 600);
    const state = dec(req.headers.get('X-GZ-State'), 1500);

    if (!(await ensureBranch(env))) return new Response('branch error', { status: 502 });
    const path = `reports/${id}.zip`;
    const put = await gh(env, 'PUT', `/repos/${env.REPO}/contents/${path}`,
      { message: 'bug report ' + id, content: b64(buf), branch: env.BRANCH });
    if (!put.ok) return new Response('store error ' + put.status, { status: 502 });

    const link = `https://github.com/${env.REPO}/blob/${env.BRANCH}/${path}`;
    const title = 'Bug report: ' + (note.split('\n')[0].slice(0, 70) || '(voice only, no note)');
    const body = `**Build:** \`${build}\`\n**Report id:** \`${id}\`\n**Zip:** ${link} (frames, state.json, note.txt, voice.wav; on branch \`${env.BRANCH}\`)\n\n` +
      '**Note**\n```\n' + (note || '(none)').replace(/`/g, "'") + '\n```\n\n**State summary**\n```json\n' + state.replace(/`/g, "'") + '\n```\n\n_Sent by the in-game reporter (F8)._';
    const iss = await gh(env, 'POST', `/repos/${env.REPO}/issues`, { title, body, labels: ['bug'] });
    if (!iss.ok) return new Response('issue error ' + iss.status, { status: 502 });
    return new Response(JSON.stringify({ ok: true, issue: iss.json.number }), { headers: { 'Content-Type': 'application/json' } });
  }
};
