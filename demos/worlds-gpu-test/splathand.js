// one of the card page's workers: hand.js, and bricks packed for the card, and the plan of a picture, and answers about the ground
importScripts('hand.js');
{ // news for the program before anything else: a game's eye, its places without plants, its time of day
  const tell = ({ x, mem }, m) => { const put = (a) => new Float64Array(mem.buffer, room(5), a.length).set(a); if (m.clear) { put(m.clear); x.web_clear(B(m.clear.length / 4)); } if (m.plan) { if (m.eye) put(m.eye); x.web_camera(m.eye ? 1n : 0n); } if (m.hour) { put(m.hour); m.hour = Number(x.web_hour()) / 1e6; } if (m.call) { const [f, ...a] = m.call, r = x[f] ? x[f](...a.map((v) => B(Math.round(v)))) : undefined; m.call = { there: !!x[f], r: typeof r == 'bigint' ? Number(r) : 0 }; } if (m.find) { put(m.find.slice(1)); x.web_find(B(m.find[0])); m.find = new Float64Array(mem.buffer, room(5), 5).slice(); } };
  // and its changes to the land
  const reshape = ({ x, mem }, a) => { new Float64Array(mem.buffer, room(5), a.length).set(a); x.web_shape(B(a.length)); if (planner) x.web_planner(B(planner)); }; let planner = 0;
  const HEAD = 832, h = Hand((d, t) => postMessage(d, t ?? [])), B = BigInt, room = (k) => Number(h.it().x.web_groom(B(k)));
  onmessage = ({ data: m }) => { try {
    if (m.brick) { const { x, mem } = h.it(), t = performance.now(); x.web_sun(B(m.sun)); const n = Number(x.web_brick(...m.brick.map(B))), p = room(0), b = mem.buffer.slice(p, p + HEAD + n * 16); postMessage({ made: m.brick, sun: m.sun, world: m.world, b, ms: performance.now() - t, bytes: mem.buffer.byteLength }, [b]); }
    // got: bricks that have come since the last plan; their places go back with the plan
    else if (m.plan) { tell(h.it(), m); const { x, mem } = h.it(), t = performance.now(), slots = m.got.map((g) => Number(x.web_got(...g.map(B)))); new Uint8Array(mem.buffer, Number(x.web_room(0n)), 2048).set(new TextEncoder().encode(m.line + '\0')); x.web_step(B(m.ms));
      const runs = Number(x.web_runs(...m.plan.map(B))), asks = Number(x.web_asks()), cut = (k, n) => mem.buffer.slice(room(k), room(k) + n), l = Number(x.web_info()), p = Number(x.web_room(0n)) + 2048, a = [cut(1, runs * 16), cut(2, asks * 16), cut(3, 512), cut(4, 16 * 9 * 16)];
      postMessage({ slots, sun: Number(x.web_sun_now()), runs: a[0], asks: a[1], cam: a[2], back: a[3], info: new TextDecoder().decode(new Uint8Array(mem.buffer, p, l)), at: [0, 1, 2, 3, 4, 5].map((k) => Number(x.web_at(B(k)))), bricks: Number(x.web_count(0n)), ms: performance.now() - t, bytes: mem.buffer.byteLength }, a); }
    else if (m.shape) { planner = m.keep; reshape(h.it(), m.shape); postMessage({ job: 0 }); }
    // ground: directions, 3 numbers each; solids: one direction and how far around it
    else if (m.land) { tell(h.it(), m); const { x, mem } = h.it(), t = performance.now(), p = room(5), n = m.ground.length / 3, out = new Float64Array(n * 2); for (let i = 0; i < n; i += 8192) { const c = Math.min(8192, n - i); new Float64Array(mem.buffer, p, c * 3).set(m.ground.subarray(i * 3, (i + c) * 3)); x.web_ground(B(c)); out.set(new Float64Array(mem.buffer, p, c * 2), i * 2); }
      let s = new Float64Array(0); if (m.solids) { new Float64Array(mem.buffer, p, 3).set(m.solids); s = new Float64Array(mem.buffer, p, Number(x.web_solids(B(Math.ceil(m.reach)))) * 5).slice(); } postMessage({ land: m.land, hour: m.hour, find: m.find, call: m.call, ground: out, solids: s, ms: performance.now() - t }); }
    else h(m);
  } catch (e) { postMessage({ error: String(e?.stack ?? e) }); } }; }
