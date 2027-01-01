// one copy of the planet's renderer (planet.wasm.gz). The page starts as many as the machine has cores to spare, each in a worker; without workers
// it runs one itself. Copy number `me` of `of` keeps, makes and draws its share of the bricks, and lights its rows of the picture (web.src).
function Hand(post) {
  let x, mem, me = 0, of = 1, W = 0, H = 0, ports = []; const B = BigInt, come = new Map(), wait = new Map(), u8 = (p, n) => new Uint8Array(mem.buffer, p, n), room = (k) => Number(x.web_room(B(k))), view = () => new DataView(mem.buffer);
  const sys = { proc_exit: (c) => { throw new Error('the program stopped: ' + c); }, environ_sizes_get: (n, b) => { view().setUint32(n, 0, true); view().setUint32(b, 0, true); return 0; }, fd_fdstat_get: () => 8, fd_prestat_get: () => 8,
    clock_time_get: (id, fine, o) => { view().setBigUint64(o, B(Math.round((id ? performance.now() : Date.now()) * 1000)) * 1000n, true); return 0; }, random_get: (p, n) => { crypto.getRandomValues(u8(p, n)); return 0; },
    fd_write: (fd, v, n, done) => { let k = 0, s = ''; const d = view(); for (let i = 0; i < n; i++) { const a = d.getUint32(v + 8 * i, true), l = d.getUint32(v + 8 * i + 4, true); s += new TextDecoder().decode(u8(a, l)); k += l; } d.setUint32(done, k, true); if (s.trim()) console.log(s.trimEnd()); return 0; } };
  // what another copy made for picture n, now or when it comes
  const key = (n, who) => n + ':' + who, got = ({ data: d }) => { const k = key(d.n, d.me), w = wait.get(k); if (w) { wait.delete(k); w(d.px); } else come.set(k, d.px); };
  const from = (n, who) => { const k = key(n, who), b = come.get(k); if (b) { come.delete(k); return b; } return new Promise((r) => wait.set(k, r)); };
  const open = async (m) => { ({ me, of, w: W, h: H } = m); ports = m.ports ?? []; for (const p of ports) if (p) p.onmessage = got; const im = {}; for (const i of WebAssembly.Module.imports(m.mod)) (im[i.module] ??= {})[i.name] = sys[i.name] ?? (() => 0);
    x = (await WebAssembly.instantiate(m.mod, im)).exports; mem = x.memory; x._initialize?.(); if (m.bricks) x.web_open(B(me), B(of), B(m.bricks), B(W), B(H)); post({ ready: me }); };
  const draw = async (m) => { const t0 = performance.now(), cuts = m.cuts, y0 = cuts[me], y1 = cuts[me + 1]; u8(room(0), 2048).set(new TextEncoder().encode(m.line + '\0')); x.web_step(B(m.ms)); const t1 = performance.now(), n = Number(x.web_plan(B(W), B(H), B(m.budget))), t2 = performance.now();
    for (let i = 0; i < n; i++) x.web_make(B(i)); const t3 = performance.now(); x.web_draw(B(W), B(H)); const t4 = performance.now(); let wait = 0;
    // every copy gets its rows from the others, and one row more on each side (a gap is closed from its neighbours)
    if (of > 1) { const lo = (i) => Math.max(0, cuts[i] - 1), hi = (i) => Math.min(H, cuts[i + 1] + 1), size = (i) => (hi(i) - lo(i)) * W * 56, give = (i) => { x.web_give(B(W), B(lo(i)), B(hi(i))); return mem.buffer.slice(room(1), room(1) + size(i)); }; let mine;
      for (let i = 0; i < of; i++) { const b = give(i); if (i == me) mine = b; else ports[i].postMessage({ n: m.n, me, px: b }, [b]); }
      for (let i = 0; i < of; i++) { const w = performance.now(), b = i ? await from(m.n, i <= me ? i - 1 : i) : mine; wait += performance.now() - w; u8(room(1), b.byteLength).set(new Uint8Array(b)); x.web_take(B(W), B(lo(me)), B(hi(me)), i ? 0n : 1n); } }
    const t5 = performance.now(); x.web_light(B(W), B(H), B(y0), B(y1)); const t6 = performance.now(), p = room(2), px = mem.buffer.slice(p + y0 * W * 4, p + y1 * W * 4), l = me ? 0 : Number(x.web_info()), c = [0, 1, 2, 3].map((k) => Number(x.web_count(B(k))));
    post({ n: m.n, me, y0, y1, px, info: me ? '' : new TextDecoder().decode(u8(room(0) + 2048, l)), at: me ? null : [0, 1, 2, 3, 4, 5].map((k) => Number(x.web_at(B(k)))), bricks: c[0], missing: c[1], new: c[2], made: c[3], bytes: mem.buffer.byteLength, t: { step: t1 - t0, plan: t2 - t1, make: t3 - t2, draw: t4 - t3, swap: t5 - t4 - wait, wait, light: t6 - t5 } }, [px]); };
  // the page asks for calls and tables (making a world): put the tables in, call, take tables out
  const TAB = 131070, tab = (k, a, n, b) => { const o = b ?? new Uint8Array(n * 8); for (let i = 0; i < n; i += TAB) { const c = Math.min(TAB, n - i), p = Number(x.web_tab(B(k), 0n, 0n, 0n)); if (b) u8(p, c * 8).set(o.subarray(i * 8, (i + c) * 8)); x.web_tab(B(k), B(a + i), B(c), b ? 0n : 1n); if (!b) o.set(u8(p, c * 8), i * 8); } return o; };
  const job = async (m) => { for (const [k, a, b] of m.put ?? []) tab(k, a, b.length / 8, b); let r = null; for (const [f, ...a] of m.call ?? []) r = x[f](...a.map(B)); const out = m.back ? m.put : (m.get ?? []).map(([k, a, n]) => [k, a, tab(k, a, n)]); post({ job: me, r: typeof r == 'bigint' ? Number(r) : 0, out, bytes: mem.buffer.byteLength }, out.map((o) => o[2].buffer)); };
  const hand = (m) => (m.job ? job(m) : m.mod ? open(m) : draw(m)).catch((e) => post({ error: String(e?.stack ?? e) }));
  hand.it = () => ({ x, mem }); return hand;
}
if (typeof document == 'undefined') { const h = Hand((d, t) => postMessage(d, t ?? [])); onmessage = (e) => h(e.data); }
