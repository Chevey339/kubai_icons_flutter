/// The three drawing styles distributed by Kubai Icons.
enum KubaiStyle { layered, duotone, line }

/// A single tree-shakable icon. Data is decoded only when it is first drawn.
final class KubaiIconData {
  /// Describes one generated icon and its compressed vector data.
  const KubaiIconData(
    this.name,
    this.identifier,
    this.style,
    this.enterMs,
    this.exitMs,
    this.loops,
    this.toggles,
    this.encodedScene,
    this.encodedMotion,
  );

  /// The original kebab-case icon name.
  final String name;

  /// The name of the corresponding Dart constant.
  final String identifier;

  /// The drawing style used by this icon.
  final KubaiStyle style;

  /// The duration of the forward motion in milliseconds.
  final int enterMs;

  /// The duration of the return motion in milliseconds, or zero for line icons.
  final int exitMs;

  /// Whether the upstream line motion repeats while active.
  final bool loops;

  /// Whether tapping the icon switches between on and off states.
  final bool toggles;

  /// Compressed vector scene used by the Flutter renderer.
  final String encodedScene;

  /// Compressed motion tracks used when the icon is animated.
  final String encodedMotion;
}
