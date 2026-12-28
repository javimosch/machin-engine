// run.mjs: the phone check, on this machine. Checks the arguments, queues behind other runs, sends the build to the machine
// that measures (or measures here) and judges the figures. Behind 'eng phone'. See docs/PHONE-CHECK.md.
import fs from 'fs'; import os from 'os'; import path from 'path';
import { spawnSync } from 'child_process'; import { fileURLToPath, pathToFileURL } from 'url';

const VERSION = '0.1.0', me = fileURLToPath(import.meta.url), here = path.dirname(me);
const USAGE = 'eng phone BUILD --places FILE [--config FILE] [--limit MS --factor N] [--judge card|queued] [--only a,b] [--wait S] [--allow-software] [--moved PCT]';
function fail(code, type, message, hint = USAGE) { console.log(JSON.stringify({ ok: false, error: { code, type, message, recoverable: code == 95, suggestions: [hint] } })); process.exit(code); }

const argv = process.argv.slice(2), o = { judge: 'card', wait: '3600', moved: '15' }, pos = [];
const WITH = ['--places', '--config', '--limit', '--factor', '--judge', '--only', '--wait', '--moved'];
for (let i = 0; i < argv.length; i++) {
  const t = argv[i];
  if (WITH.includes(t)) { if (i + 1 >= argv.length) fail(82, 'missing_argument', 'missing value for ' + t); o[t.slice(2)] = argv[++i]; }
  else if (t == '--allow-software') o.software = true;
  else if (['--json', '--yes', '-y', '--no-interactive'].includes(t)) continue;
  else if (t.startsWith('-')) fail(80, 'invalid_argument', 'unknown argument: ' + t);
  else pos.push(t);
}
if (pos.length < 1) fail(82, 'missing_argument', 'missing BUILD (a zip or a folder)');
if (pos.length > 1) fail(80, 'invalid_argument', 'unknown argument: ' + pos[1]);
if (!o.places) fail(82, 'missing_argument', 'missing --places FILE', 'tools/phone/example/places.mjs shows one');
const num = (name, v) => { const n = Number(v); if (!(n > 0 && isFinite(n))) fail(85, 'invalid_value', `${name} wants a number above 0, got: ${v}`); return n; };
if (!['card', 'queued'].includes(o.judge)) fail(85, 'invalid_value', '--judge is card or queued, got: ' + o.judge);
const wait = num('--wait', o.wait), moved = num('--moved', o.moved);
const build = path.resolve(pos[0]);
if (!fs.existsSync(build)) fail(92, 'not_found', 'no such build: ' + pos[0]);
if (!fs.existsSync(o.places)) fail(92, 'not_found', 'no places file: ' + o.places);

const cfgFile = o.config ?? process.env.ENG_PHONE_CONFIG;
let C = {};
if (cfgFile) {
  if (!fs.existsSync(cfgFile)) fail(92, 'not_found', 'no config file: ' + cfgFile);
  try { C = JSON.parse(fs.readFileSync(cfgFile, 'utf8')); } catch (e) { fail(85, 'bad_config', cfgFile + ': ' + e.message); }
}
const KEYS = ['host', 'dir', 'shell', 'node', 'browser', 'take', 'release', 'lock', 'factor', 'yard_ref'];
for (const k of Object.keys(C)) if (!KEYS.includes(k)) fail(85, 'bad_config', 'unknown config key: ' + k, 'keys: ' + KEYS.join(', '));
if (C.host && (!C.dir || !['windows', 'posix'].includes(C.shell))) fail(85, 'bad_config', 'a config with host also needs dir and shell (windows or posix)');
// no factor is claimed to be true: without one there is no phone figure and nothing to judge
const factor = o.factor ?? C.factor, factorN = factor == null ? null : num('--factor', factor);
const limit = o.limit == null ? null : num('--limit', o.limit);
if (limit != null && factorN == null) fail(82, 'missing_argument', '--limit needs --factor (or "factor" in the config): how much slower the phone is than the measuring card');

let P;
try { P = (await import(pathToFileURL(path.resolve(o.places)))).default; } catch (e) { fail(85, 'bad_places', o.places + ': ' + e.message.split('\n')[0]); }
for (const k of ['inject', 'ready', 'places']) if (!P?.[k]) fail(85, 'bad_places', o.places + ' has no ' + k);
let places = P.places();
if (o.only) places = places.filter((p) => o.only.split(',').includes(p.name));
if (!places.length) fail(85, 'bad_places', 'no such place');

// runs queue up: one at a time behind one lock, each in a folder of its own
if (!process.env.ENG_PHONE_LOCKED) {
  const lock = C.lock ?? path.join(os.homedir(), '.cache', 'eng', 'phone.lock');
  fs.mkdirSync(path.dirname(lock), { recursive: true });
  const r = spawnSync('flock', ['-w', String(wait), '-E', '95', lock, process.execPath, me, ...argv], { stdio: 'inherit', env: { ...process.env, ENG_PHONE_LOCKED: '1' } });
  if (r.error) fail(105, 'no_flock', 'flock is needed to queue runs: ' + r.error.message);
  if (r.status == 95) fail(95, 'busy', 'another run held the lock for ' + wait + ' s');
  process.exit(r.status ?? 105);
}

const run = `phone-${process.pid}-${Date.now()}`, tmp = fs.mkdtempSync(path.join(os.tmpdir(), run + '-'));
const cleanups = [() => fs.rmSync(tmp, { recursive: true, force: true })];
const clean = () => { while (cleanups.length) { try { cleanups.pop()(); } catch {} } };
process.on('exit', clean);
for (const s of ['SIGINT', 'SIGTERM', 'SIGHUP']) process.on(s, () => process.exit(105));
const sh = (cmd, opts = {}) => spawnSync('sh', ['-c', cmd], { encoding: 'utf8', maxBuffer: 1 << 26, ...opts });
const q = (s) => "'" + String(s).replaceAll("'", "'\\''") + "'";

const site = path.join(tmp, 'site');
if (fs.statSync(build).isDirectory()) fs.cpSync(build, site, { recursive: true });
else if (spawnSync('python3', ['-I', '-m', 'zipfile', '-e', build, site]).status != 0) fail(85, 'bad_build', 'not a zip that can be opened: ' + pos[0]);
const all = fs.readdirSync(site, { recursive: true }).map(String).sort((a, b) => a.split(path.sep).length - b.split(path.sep).length);
const index = all.find((f) => path.basename(f) == 'index.html');
if (!index) fail(85, 'bad_build', 'no index.html in the build');
fs.copyFileSync(path.join(here, 'measure.mjs'), path.join(tmp, 'measure.mjs'));
fs.writeFileSync(path.join(tmp, 'job.json'), JSON.stringify({ root: path.dirname(index), module: P.module ?? 'app.js', inject: P.inject, ready: P.ready, floor: P.floor, query: P.query ?? '', device: P.device ?? [844, 390, 3], places, software: !!o.software, browser: C.browser ?? '', timeout: 540 }));

if (C.take) { if (sh(C.take, { stdio: 'ignore' }).status != 0) fail(95, 'busy', 'the take command of the config did not succeed'); }
if (C.release) cleanups.push(() => sh(C.release, { stdio: 'ignore' }));

let out = '';
const node = C.node ?? 'node';
if (!C.host) out = spawnSync(process.execPath, ['measure.mjs'], { cwd: tmp, encoding: 'utf8', timeout: 600000, maxBuffer: 1 << 26 }).stdout ?? '';
else {
  const ssh = (cmd) => spawnSync('ssh', [C.host, cmd], { encoding: 'utf8', input: '', timeout: 620000, maxBuffer: 1 << 26 });
  const win = C.shell == 'windows', dir = C.dir + (win ? '\\' : '/') + run;
  if (ssh(win ? `mkdir "${dir}"` : `mkdir -p ${q(dir)}`).status != 0) fail(105, 'unreachable', 'cannot make the run folder on the measuring machine');
  cleanups.push(() => ssh(win ? `schtasks /end /tn ${run} >nul 2>&1 & schtasks /delete /tn ${run} /f >nul 2>&1 & rmdir /s /q "${dir}"` : `rm -rf ${q(dir)}`));
  const send = sh(`tar -C ${q(tmp)} -cf - . | ssh ${q(C.host)} ${q(win ? `tar -xf - -C "${dir}"` : `tar -xf - -C ${q(dir)}`)}`);
  if (send.status != 0) fail(105, 'unreachable', 'cannot send the build to the measuring machine');
  if (!win) out = ssh(`cd ${q(dir)} && ${q(node)} measure.mjs`).stdout ?? '';
  else {
    // Windows gives the graphics card only to the logged-on desktop: the run goes there as a scheduled task
    fs.writeFileSync(path.join(tmp, 'run.bat'), `@echo off\r\ncd /d "${dir}"\r\n"${node}" measure.mjs > log.txt 2>&1\r\necho done > done.txt\r\n`);
    sh(`tar -C ${q(tmp)} -cf - run.bat | ssh ${q(C.host)} ${q(`tar -xf - -C "${dir}"`)}`);
    if (ssh(`schtasks /create /tn ${run} /tr "\\"${dir}\\run.bat\\"" /sc once /st 23:59 /it /f >nul && schtasks /run /tn ${run} >nul`).status != 0) fail(105, 'unreachable', 'cannot start the task on the measuring machine');
    for (let i = 0; i < 190; i++) { await new Promise((r) => setTimeout(r, 3000)); if (ssh(`if exist "${dir}\\done.txt" echo yes`).stdout?.includes('yes')) break; }
    out = ssh(`type "${dir}\\log.txt"`).stdout ?? '';
  }
}

const line = out.split(/\r?\n/).find((l) => l.startsWith('RESULT '));
if (!line) fail(105, 'no_result', 'the measuring run gave no result' + (out.trim() ? ': ' + out.trim().split('\n').pop().slice(0, 160) : ''));
const R = JSON.parse(line.slice(7));
if (R.error) fail(105, 'not_measured', R.error + (R.page_errors?.length ? ' | page: ' + R.page_errors[0] : ''));
const change = o.software ? 0 : Math.abs(R.yard_after_ms - R.yard_before_ms) / R.yard_before_ms * 100;
// a card that changed speed during the run makes every figure worthless (a software driver is never steady: not judged anyway)
if (change > moved) fail(105, 'yardstick_moved', `the yardstick read ${R.yard_before_ms} ms before and ${R.yard_after_ms} ms after: run it again when the card is free`);
const failed = R.rows.filter((r) => r.failed);
if (failed.length) fail(105, 'not_measured', `${failed.length} place(s) failed, first: ${failed[0].place}: ${failed[0].failed}`);

let used = factorN;
if (o.software) used = null;
if (used != null && C.yard_ref) used *= Math.min(1, num('yard_ref', C.yard_ref) / R.yard_before_ms);
for (const r of R.rows) {
  r.phone_card_ms = used == null ? null : +((r.card_ms != null ? r.card_ms * used + r.code_ms * 2 : Math.max(r.here_ms - R.sync_ms, 0) * used)).toFixed(1);
  r.phone_queued_ms = used == null || r.queued_ms == null ? null : +(Math.max(r.queued_ms, 0) * used + r.code_ms * 2).toFixed(1);
}
const key = o.judge == 'card' ? 'phone_card_ms' : 'phone_queued_ms';
const judged = limit != null && !o.software;
const over = judged ? R.rows.filter((r) => r.mode == 'smallest' && !(r[key] <= limit)).map((r) => r.place) : [];
const res = { ok: !over.length, version: VERSION, chip: R.chip, software: !!o.software, estimate: true, factor: used == null ? null : +used.toFixed(2), judge: o.judge, limit_ms: limit, verdict: !judged ? 'not_judged' : over.length ? 'too_slow' : 'fits', over, yardstick_ms: [R.yard_before_ms, R.yard_after_ms], rows: R.rows, page_errors: R.page_errors };
if (over.length) res.error = { code: 90, type: 'too_slow', message: `over ${limit} ms at the smallest picture (estimate): ${over.join(', ')}`, recoverable: false };
console.log(JSON.stringify(res));
process.exit(over.length ? 90 : 0);
