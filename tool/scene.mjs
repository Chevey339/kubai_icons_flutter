import svgpath from 'svgpath';
import parseTransform from 'svgpath/lib/transform_parse.js';

const geometry = new Set(
  'x y x1 y1 x2 y2 cx cy r rx ry width height opacity fill-opacity stroke-opacity stroke-width stroke-dashoffset pathLength font-size font-weight offset'.split(
    ' ',
  ),
);
const omit = new Set(
  'class xmlns overflow aria-hidden role viewBox font-family maskUnits clipPathUnits'.split(
    ' ',
  ),
);
const round = (n) => Math.round(n * 10000) / 10000;
const identity = [1, 0, 0, 1, 0, 0];

function pathValue(value, animated) {
  const path = svgpath(value).abs().unshort();
  // Precompute fixed curves. In a moving path, retain arcs so changing radii
  // cannot change how many cubic segments two adjacent keyframes contain.
  if (!animated) path.unarc();
  if (path.err) throw Error(path.err);
  let ops = '';
  const numbers = [];
  path.iterate((seg, _, prevX, prevY) => {
    let [op, ...args] = seg;
    if (op === 'H') {
      op = 'L';
      args.push(prevY);
    }
    if (op === 'V') {
      op = 'L';
      args.unshift(prevX);
    }
    op = op.toUpperCase();
    if (!'MLCQZA'.includes(op)) throw Error('Unsupported path command ' + op);
    ops += op;
    numbers.push(...args.map(round));
  });
  return [ops, ...numbers];
}

function valueOf(key, value, animated = false) {
  if (key === 'transform')
    return value ? parseTransform(value).toArray().map(round) : identity;
  if (value == null || value === '') return null;
  if (key === 'd') return pathValue(value, animated);
  if (key === 'stroke-dasharray')
    return value === 'none'
      ? null
      : value
          .trim()
          .split(/[\s,]+/)
          .map(Number);
  if (geometry.has(key))
    return round(parseFloat(value) / (value.endsWith('%') ? 100 : 1));
  return value.replaceAll(/kl-clip-[a-z0-9]+/g, 'kl-clip');
}

function declarations(element) {
  const output = {};
  for (const { name, value } of element.attributes) {
    if (name === 'style' || name.startsWith('data-') || omit.has(name))
      continue;
    output[name] = value;
  }
  for (const decl of (element.getAttribute('style') || '').split(';')) {
    const k = decl.indexOf(':');
    if (k < 0) continue;
    const name = decl.slice(0, k).trim();
    if (['fill', 'stroke', 'stop-color', 'flood-color'].includes(name))
      output[name] = decl.slice(k + 1).trim();
  }
  return output;
}

function near(a, b, c, t, tolerance) {
  if (typeof a === 'number' && typeof b === 'number' && typeof c === 'number') {
    return Math.abs(b - (a + (c - a) * t)) / tolerance;
  }
  if (
    Array.isArray(a) &&
    Array.isArray(b) &&
    Array.isArray(c) &&
    a.length === b.length &&
    a.length === c.length
  ) {
    let worst = 0;
    for (let i = 0; i < a.length; i++)
      worst = Math.max(worst, near(a[i], b[i], c[i], t, tolerance));
    return worst;
  }
  return a === b && a === c ? 0 : Infinity;
}

// Keep the source sample wherever linear interpolation would move a point too far.
function compressKeys(values, tolerance) {
  if (values.every((v) => v === values[0])) return null;
  const keep = new Set([0, values.length - 1]);
  function split(left, right) {
    let worst = 1,
      at = -1;
    for (let i = left + 1; i < right; i++) {
      const error = near(
        values[left],
        values[i],
        values[right],
        (i - left) / (right - left),
        tolerance,
      );
      if (error > worst) {
        at = i;
        worst = error;
      }
    }
    if (at >= 0) {
      keep.add(at);
      split(left, at);
      split(at, right);
    }
  }
  split(0, values.length - 1);
  return [...keep]
    .sort((a, b) => a - b)
    .map((i) => [Math.round((i * 10000) / (values.length - 1)), values[i]]);
}

export function makeScene(root) {
  const nodes = [],
    slots = new Map(),
    dirty = new Set();
  function visit(element) {
    const index = nodes.length,
      tag = element.localName;
    const attrs = {};
    const node = [tag, attrs, []];
    nodes.push(node);
    if (tag === 'filter') {
      attrs.id = element.getAttribute('id');
      const flood = element.querySelector('feFlood');
      if (flood) {
        attrs.color = declarations(flood)['flood-color'];
        attrs.opacity = Number(flood.getAttribute('flood-opacity'));
      }
      return index;
    }
    for (const [key, value] of Object.entries(declarations(element)))
      attrs[key] = valueOf(key, value);
    if (tag === 'text') node.push(element.textContent);
    for (const child of element.children) node[2].push(visit(child));
    const track = (key) => {
      if (omit.has(key) || key === 'style' || key.startsWith('data-')) return;
      const id = index + ':' + key;
      if (!slots.has(id)) {
        const initial = element.getAttribute(key);
        if (key === 'd' && initial) attrs.d = pathValue(initial, true);
        slots.set(id, { index, key, element, initial, cache: new Map() });
      }
      dirty.add(id);
    };
    const set = element.setAttribute.bind(element),
      remove = element.removeAttribute.bind(element);
    element.setAttribute = (k, v) => {
      if (element.getAttribute(k) !== String(v)) {
        track(k);
        set(k, v);
      }
    };
    element.removeAttribute = (k) => {
      if (element.hasAttribute(k)) {
        track(k);
        remove(k);
      }
    };
    return index;
  }
  visit(root);
  // Each run starts in the pose left by the previous track.
  function record(duration, advance, samplesPerSecond = 60) {
    const steps = Math.max(2, Math.ceil((duration * samplesPerSecond) / 1000));
    const changes = new Map();
    for (let i = 0; i <= steps; i++) {
      advance(i / steps);
      for (const id of dirty) {
        const slot = slots.get(id),
          raw = slot.element.getAttribute(slot.key);
        if (!changes.has(id)) changes.set(id, []);
        changes.get(id).push([i, raw]);
      }
      dirty.clear();
    }
    const tracks = [];
    for (const [id, slot] of slots) {
      const edits = changes.get(id) || [];
      const values = [];
      let raw = slot.initial,
        pos = 0;
      const convert = (s) => {
        if (!slot.cache.has(s)) slot.cache.set(s, valueOf(slot.key, s, true));
        return slot.cache.get(s);
      };
      for (let i = 0; i <= steps; i++) {
        while (pos < edits.length && edits[pos][0] === i) raw = edits[pos++][1];
        values.push(convert(raw));
      }
      let keys = compressKeys(
        values,
        slot.key === 'transform'
          ? 0.0008
          : slot.key === 'opacity'
            ? 0.002
            : 0.012,
      );
      const baseline = nodes[slot.index][1][slot.key] ?? null;
      if (!keys && JSON.stringify(values[0]) !== JSON.stringify(baseline))
        keys = [[0, values[0]]];
      if (keys) tracks.push([slot.index, slot.key, keys]);
      slot.initial = raw;
    }
    return tracks;
  }
  return { nodes, record };
}
