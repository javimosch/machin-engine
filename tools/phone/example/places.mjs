// A places file: how the check drives one page. `inject` is appended to the served copy of the page's module (`module`, app.js),
// so it can reach private names; the build itself is not changed. `draw` draws exactly one picture, without time moving on.
export default {
  inject: "window.__phone = { draw: () => picture(), gl: () => gl, floor: (v) => { scale = v; } };",
  ready: "!!(window.__phone && window.demo)",
  floor: 0.5,          // the lowest scale the page itself would go down to
  // query: '?q=0',    // added to the address for the 'smallest' half, when the page has a low quality setting
  places: () => [{ name: 'calm', go: 'demo.go(32, 0)' }, { name: 'busy', go: 'demo.go(256, 3)' }],
};
