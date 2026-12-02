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

final class IconScene {
  IconScene(KubaiIconData icon)
    : nodes = (_unpack(icon.encodedScene) as List)
          .map((row) => VectorNode(row as List))
          .toList(growable: false) {
    for (var i = 0; i < nodes.length; i++) {
      final id = nodes[i].attrs['id'];
      if (id is String) ids[id] = i;
    }
  }
  final List<VectorNode> nodes;
  final ids = <String, int>{};
  final paths = Expando<ui.Path>();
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
