import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { deflateSync } from 'node:zlib';
import { DOMParser } from 'linkedom';
import { makeScene } from './scene.mjs';

const root = fileURLToPath(new URL('../', import.meta.url));
const dist = path.dirname(fileURLToPath(import.meta.resolve('kubai-icons')));
const load = (f) => import(pathToFileURL(path.join(dist, f)).href);
let now = 0,
  nextId = 0;
const queued = new Map();
Object.defineProperty(globalThis, 'performance', {
  value: { now: () => now },
  configurable: true,
});
globalThis.requestAnimationFrame = (cb) => {
  queued.set(++nextId, cb);
  return nextId;
};
globalThis.cancelAnimationFrame = (id) => queued.delete(id);
function tick(t) {
  now = t;
  const work = [...queued.values()];
  queued.clear();
  for (const cb of work) cb(t);
}
const { animate } = await load('runtime.js'),
  { toSvg } = await load('icon.js');
const { attach } = await load('line-motion.js'),
  { duoDuration, DUO_BACK } = await load('duotone.js');
const { DURATION } = await load('motion.js');
const argc = process.argv.slice(2);
const check = argc.length === 1 && argc[0] === '--check';
if (argc.length && !check)
  throw Error('Usage: node tool/generate.mjs [--check]');
function output(file, text) {
  if (!check) {
    fs.writeFileSync(file, text);
    return;
  }
  if (fs.readFileSync(file, 'utf8') !== text)
    throw Error('Generated output has drifted: ' + file);
}
const encode = (v) =>
  deflateSync(Buffer.from(JSON.stringify(v)), { level: 9 }).toString('base64');
const nameOf = (id) => {
  let name = id.replace(/-([a-z0-9])/g, (_, c) => c.toUpperCase());
  if (!/^[a-zA-Z]/.test(name)) name = 'icon' + name;
  if (
    'assert break case catch class const continue default do else enum extends false final finally for if in is new null rethrow return super switch this throw true try var void while with yield await static factory export import operator get set library interface mixin base when Function hashCode runtimeType toString noSuchMethod'
      .split(' ')
      .includes(name)
  )
    name += 'Icon';
  return name;
};
const q = (s) => JSON.stringify(s).replaceAll('$', '\\$');
const banner =
  '// Generated from kubai-icons 0.20.1. See LICENSE and tool/generate.mjs.\n// dart format off\n';
const result = new Map();
for (const [group, klass, style] of [
  ['', 'KubaiIcons', 'layered'],
  ['duotone/', 'KubaiDuotoneIcons', 'duotone'],
  ['line/', 'KubaiLineIcons', 'line'],
]) {
  const meta = JSON.parse(
    fs.readFileSync(path.join(dist, group + 'icons.json')),
  );
  const rows = [],
    names = new Set();
  for (const m of meta) {
    try {
      now = 0;
      queued.clear();
      const { default: ic } = await load(group + 'icons/' + m.name + '.js');
      const svg = new DOMParser().parseFromString(
        toSvg(ic, { id: 'k' }),
        'image/svg+xml',
      ).documentElement;
      let length,
        back,
        loops = false,
        ctrl,
        line;
      if (style === 'line') {
        line = attach(svg, ic.line.fx);
        length = Number.isFinite(line.length) ? line.length : 0;
        back = 0;
        loops = line.loops;
        for (const f of [0, 0.25, 0.5, 0.75, 1]) line.at(f * length);
        line.rest();
      } else {
        ctrl = animate(svg, ic);
        length = style === 'duotone' ? duoDuration(ic) : DURATION;
        back = style === 'duotone' ? DUO_BACK : DURATION;
      }
      const scene = makeScene(svg),
        motions = {};
      if (line) {
        if (length > 0)
          motions.enter = scene.record(length, (f) => line.at(f * length));
        // Fast path deformations need extra samples between display frames.
        // The simplifier only retains keys that change the drawn geometry.
        if (motions.enter?.some(([, attribute]) => attribute === 'd')) {
          line.rest();
          motions.enter = scene.record(length, (f) => line.at(f * length), 180);
        }
        if (!Number.isFinite(length)) throw Error('Invalid duration');
      } else {
        function capture(key, duration, setState, target) {
          function sample(rate) {
            const startTime = now;
            setState(target, false);
            return scene.record(
              duration,
              (f) => tick(startTime + f * duration),
              rate,
            );
          }
          const track = sample(60);
          // When a procedural drawing adds/removes segments there is no
          // continuous path to interpolate across that interval.
          const changesTopology = track.some(
            ([, attr, keys]) =>
              attr === 'd' &&
              keys.some(
                ([, path], i) => i > 0 && path?.[0] !== keys[i - 1][1]?.[0],
              ),
          );
          if (changesTopology) {
            setState(!target, true);
            motions[key] = sample(180);
          } else {
            motions[key] = track;
          }
        }
        const hover = (value, instant) => ctrl.hover(value, instant);
        capture('enter', length, hover, true);
        capture('exit', back, hover, false);
        if (ic.tap) {
          const select = (value, instant) =>
            ctrl.state({ active: value }, instant);
          capture('on', length, select, true);
          capture('selectedEnter', length, hover, true);
          capture('selectedExit', back, hover, false);
          capture('off', back, select, false);
          hover(true, true);
          capture('hoverOn', length, select, true);
          capture('hoverOff', back, select, false);
        }
        ctrl.destroy();
      }
      const ident = nameOf(m.name);
      if (names.has(ident)) throw Error('Dart identifier collision: ' + ident);
      names.add(ident);
      rows.push({
        m,
        ident,
        expression:
          'KubaiIconData(' +
          [
            q(m.name),
            q(ident),
            'KubaiStyle.' + style,
            Math.ceil(length),
            Math.ceil(back),
            String(Boolean(loops)),
            String(Boolean(ic.tap)),
            q(encode(scene.nodes)),
            q(encode(motions)),
          ].join(', ') +
          ')',
      });
      if (rows.length % 500 === 0) console.log(style, rows.length);
    } catch (error) {
      throw Error(style + '/' + m.name, { cause: error });
    }
  }
  result.set(style, { rows, klass });
}
const dir = path.join(root, 'lib/src/generated');
fs.mkdirSync(dir, { recursive: true });
for (const [style, { rows, klass }] of result) {
  output(
    path.join(dir, style + '.dart'),
    banner +
      "import '../icon_data.dart';\n\n/// Named " +
      style +
      ' icons from the upstream catalog.\nabstract final class ' +
      klass +
      ' {\n' +
      rows
        .map(
          (r) =>
            '  /// The `' +
            r.m.name +
            '` icon in the ' +
            r.m.category +
            ' category.\n' +
            '  static const ' +
            r.ident +
            ' = ' +
            r.expression +
            ';\n',
        )
        .join('') +
      '}\n',
  );
  console.log(style, rows.length, 'icons');
}
let catalog =
  banner +
  "import 'kubai_icons_flutter.dart';\n\n/// All icons, for searchable galleries and icon pickers.\nconst kubaiCatalog = <KubaiStyle, List<KubaiIconData>>{\n";
for (const [style, { rows, klass }] of result) {
  catalog +=
    '  KubaiStyle.' +
    style +
    ': [\n' +
    rows.map((r) => '    ' + klass + '.' + r.ident + ',\n').join('') +
    '  ],\n';
}
output(path.join(root, 'lib/kubai_catalog.dart'), catalog + '};\n');
