import 'dart:convert';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';

import 'icon_data.dart';

typedef Fields = Map<String, dynamic>;
typedef Frame = Map<int, Fields>;

dynamic _unpack(String data) => jsonDecode(
  utf8.decode(const ZLibDecoder().decodeBytes(base64Decode(data))),
);

final class VectorNode {
  VectorNode(List<dynamic> row)
    : tag = row[0] as String,
      attrs = row[1] as Fields,
      children = (row[2] as List).cast<int>(),
      text = row.length > 3 ? row[3] as String : '';
  final String tag;
  final Fields attrs;
  final List<int> children;
  final String text;
}

// Kubai outlines often use an opaque white rectangle with one black hole.
// Keeping the two source nodes lets the painter erase the current animated
// silhouette directly. Other masks use the full luminance compositor.
typedef Cutout = ({int background, int hole, ui.Rect bounds});

Cutout? _simpleCutout(VectorNode mask, List<VectorNode> nodes) {
  if (mask.children.length != 2 ||
      !mask.attrs.keys.every(
        const {'id', 'x', 'y', 'width', 'height'}.contains,
      )) {
    return null;
  }
  final background = nodes[mask.children.first];
  final hole = nodes[mask.children.last];
  final a = background.attrs;
  if (background.tag != 'rect' ||
      a['fill'] != '#fff' ||
      !a.keys.every(const {'x', 'y', 'width', 'height', 'fill'}.contains) ||
      hole.attrs['fill'] != '#000' ||
      !const {'path', 'circle'}.contains(hole.tag) ||
      !hole.attrs.keys.every(
        const {'d', 'cx', 'cy', 'r', 'fill', 'fill-rule'}.contains,
      )) {
    return null;
  }
  final rect = ui.Rect.fromLTWH(
    (a['x'] as num?)?.toDouble() ?? 0,
    (a['y'] as num?)?.toDouble() ?? 0,
    (a['width'] as num?)?.toDouble() ?? 0,
    (a['height'] as num?)?.toDouble() ?? 0,
  );
  return (
    background: mask.children.first,
    hole: mask.children.last,
    bounds: rect,
  );
}

final class IconScene {
  IconScene(KubaiIconData icon)
    : nodes = (_unpack(icon.encodedScene) as List)
          .map((row) => VectorNode(row as List))
          .toList(growable: false) {
    for (var i = 0; i < nodes.length; i++) {
      final id = nodes[i].attrs['id'];
      if (id is String) ids[id] = i;
      final node = nodes[i];
      if (node.tag == 'mask') {
        final cutout = _simpleCutout(node, nodes);
        if (cutout != null) cutouts[i] = cutout;
      }
    }
  }
  final List<VectorNode> nodes;
  final ids = <String, int>{};
  final cutouts = <int, Cutout>{};
  final paths = Expando<ui.Path>();
  final contours = Expando<List<ui.PathMetric>>();
}

class _AttributeTrack {
  _AttributeTrack(List row)
    : index = row[0] as int,
      attribute = row[1] as String,
      keys = row[2] as List;
  final int index;
  final String attribute;
  final List keys;

  dynamic sample(double time) {
    var low = 0, high = keys.length - 1;
    if (time <= 0 || high == 0) return keys.first[1];
    if (time >= 10000) return keys.last[1];
    while (high - low > 1) {
      final mid = (low + high) ~/ 2;
      if ((keys[mid][0] as int) <= time) {
        low = mid;
      } else {
        high = mid;
      }
    }
    final a = keys[low], b = keys[high];
    return _mix(a[1], b[1], (time - a[0]) / (b[0] - a[0]));
  }
}

dynamic _mix(dynamic a, dynamic b, double t) {
  if (t <= 0 || identical(a, b)) return a;
  if (t >= 1) return b;
  if (a is num && b is num) return a + (b - a) * t;
  if (a is List &&
      b is List &&
      a.length == b.length &&
      (a.isEmpty || a.first is! String || a.first == b.first)) {
    return List<dynamic>.generate(
      a.length,
      (i) => a[i] is num && b[i] is num ? a[i] + (b[i] - a[i]) * t : a[i],
      growable: false,
    );
  }
  return t < .5 ? a : b;
}

/// Continues a toggle from the displayed geometry when hover and selection
/// change on different animation tracks before the previous track settles.
final class PoseTransition {
  PoseTransition(IconScene scene, this.from, this.to) {
    for (final index in {...from.keys, ...to.keys}) {
      final initial = from[index] ?? const <String, dynamic>{};
      final finalFields = to[index] ?? const <String, dynamic>{};
      final base = scene.nodes[index].attrs;
      for (final key in {...initial.keys, ...finalFields.keys}) {
        dynamic resolved(Fields fields) {
          final value = fields.containsKey(key) ? fields[key] : base[key];
          return value ??
              switch (key) {
                'transform' => const [1, 0, 0, 1, 0, 0],
                'opacity' => 1.0,
                _ => null,
              };
        }

        _fields.add((index, key, resolved(initial), resolved(finalFields)));
      }
    }
  }
  final Frame from, to;
  final _fields = <(int, String, dynamic, dynamic)>[];

  Frame sample(double t) {
    if (t <= 0) return from;
    if (t >= 1) return to;
    final result = <int, Fields>{};
    for (final (index, key, start, end) in _fields) {
      (result[index] ??= {})[key] = _mix(start, end, t);
    }
    return result;
  }
}

final class IconMotion {
  IconMotion(KubaiIconData icon) {
    final map = _unpack(icon.encodedMotion) as Fields;
    for (final e in map.entries) {
      tracks[e.key] = (e.value as List)
          .map((r) => _AttributeTrack(r as List))
          .toList(growable: false);
    }
  }
  final tracks = <String, List<_AttributeTrack>>{};
  Frame pose(String track, double position) {
    final result = <int, Fields>{};
    for (final slot in tracks[track] ?? const <_AttributeTrack>[]) {
      (result[slot.index] ??= {})[slot.attribute] = slot.sample(
        position * 10000,
      );
    }
    return result;
  }
}

final _scenes = <KubaiIconData, IconScene>{};
final _motions = <KubaiIconData, IconMotion>{};
T _load<T>(
  Map<KubaiIconData, T> cache,
  KubaiIconData icon,
  T Function(KubaiIconData) create,
) {
  final value = cache.remove(icon) ?? create(icon);
  cache[icon] = value;
  if (cache.length > 128) cache.remove(cache.keys.first);
  return value;
}

IconScene sceneFor(KubaiIconData icon) => _load(_scenes, icon, IconScene.new);
IconMotion motionFor(KubaiIconData icon) =>
    _load(_motions, icon, IconMotion.new);
