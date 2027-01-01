// one of the card page's workers: hand.js, and bricks packed for the card, and the plan of a picture
importScripts('hand.js');
{ const h = Hand((d, t) => postMessage(d, t ?? [])), B = BigInt, room = (k) => Number(h.it().x.web_groom(B(k)));
  onmessage = ({ data: m }) => { try {
    if (m.brick) { const { x, mem } = h.it(), t = performance.now(), n = Number(x.web_brick(...m.brick.map(B))), p = room(0), b = mem.buffer.slice(p, p + 64 + n * 16); postMessage({ made: m.brick, world: m.world, b, ms: performance.now() - t, bytes: mem.buffer.byteLength }, [b]); }
    // got: bricks that have come since the last plan; their places go back with the plan
    else if (m.plan) { const { x, mem } = h.it(), t = performance.now(), slots = m.got.map((g) => Number(x.web_got(...g.map(B)))); new Uint8Array(mem.buffer, Number(x.web_room(0n)), 2048).set(new TextEncoder().encode(m.line + '\0')); x.web_step(B(m.ms));
      const runs = Number(x.web_runs(B(m.plan[0]), B(m.plan[1]))), asks = Number(x.web_asks()), cut = (k, n) => mem.buffer.slice(room(k), room(k) + n), l = Number(x.web_info()), p = Number(x.web_room(0n)) + 2048, a = [cut(1, runs * 16), cut(2, asks * 16), cut(3, 512), cut(4, 16 * 9 * 16)];
      postMessage({ slots, runs: a[0], asks: a[1], cam: a[2], back: a[3], info: new TextDecoder().decode(new Uint8Array(mem.buffer, p, l)), at: [0, 1, 2, 3, 4, 5].map((k) => Number(x.web_at(B(k)))), bricks: Number(x.web_count(0n)), ms: performance.now() - t, bytes: mem.buffer.byteLength }, a); }
    else h(m);
  } catch (e) { postMessage({ error: String(e?.stack ?? e) }); } }; }
