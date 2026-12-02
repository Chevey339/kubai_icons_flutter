import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kubai_icons_flutter/kubai_catalog.dart';
import 'package:kubai_icons_flutter/kubai_icons_flutter.dart';

void main() => runApp(const GalleryApp());

const _ink = Color(0xff202930),
    _muted = Color(0xff586773),
    _border = Color(0xffdce2e5);
const _paper = Color(0xfff7f8f8);
const _accents = [
  Color(0xff4383e7),
  Color(0xff48836e),
  Color(0xffa571cf),
  Color(0xffd67d44),
  Color(0xff364758),
];
const _favorites = [
  'folder',
  'mail',
  'bell',
  'calendar',
  'bookmark',
  'headphones',
  'cloud',
  'camera',
  'heart',
  'lock',
  'book',
  'rocket',
  'settings',
  'coffee',
  'compass',
  'download',
  'hourglass',
  'scissors',
  'umbrella',
  'map',
  'wifi',
  'gift',
  'flag',
  'battery',
];
const _names = {
  KubaiStyle.layered: '分层',
  KubaiStyle.duotone: '双色',
  KubaiStyle.line: '线性',
};
const _types = {
  KubaiStyle.layered: 'KubaiIcons',
  KubaiStyle.duotone: 'KubaiDuotoneIcons',
  KubaiStyle.line: 'KubaiLineIcons',
};

class GalleryApp extends StatelessWidget {
  const GalleryApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Kubai Icons',
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: _paper,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _accents[0],
        surface: Colors.white,
      ),
      visualDensity: VisualDensity.standard,
    ),
    home: const _Gallery(),
  );
}

class _Gallery extends StatefulWidget {
  const _Gallery();
  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  var _style = KubaiStyle.layered;
  var _selected = KubaiIcons.folder;
  var _accent = _accents.first;
  var _animated = true, _active = false;
  var _query = '';
  var _playId = 0;
  late List<KubaiIconData> _visible;
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    _filter();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _play();
    });
  }

  void _filter() {
    final collection = kubaiCatalog[_style]!;
    if (_query.isEmpty) {
      final first = {
        for (final i in collection)
          if (_favorites.contains(i.name)) i.name: i,
      };
      _visible = [
        for (final name in _favorites)
          if (first[name] != null) first[name]!,
        ...collection.where((e) => !first.containsKey(e.name)),
      ];
    } else {
      _visible = collection
          .where(
            (i) => i.name.contains(
              _query.trim().toLowerCase().replaceAll(' ', '-'),
            ),
          )
          .toList();
    }
  }

  void _resetScroll() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _play() {
    _timer?.cancel();
    if (!_animated) return;
    setState(() {
      _playId++;
      _active = false;
    });
    final id = _playId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_animated || _playId != id) return;
      setState(() => _active = true);
      _timer = Timer(Duration(milliseconds: _selected.enterMs + 220), () {
        if (mounted) setState(() => _active = false);
      });
    });
  }

  void _choose(KubaiIconData icon) {
    setState(() => _selected = icon);
    _play();
  }

  void _switch(KubaiStyle style) {
    if (_style == style) return;
    setState(() {
      _style = style;
      _filter();
      final list = kubaiCatalog[style]!;
      _selected = list.firstWhere(
        (i) => i.name == _selected.name,
        orElse: () => _visible.isEmpty ? list.first : _visible.first,
      );
    });
    _resetScroll();
    _play();
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 820;
          final header = Row(
            children: [
              const Text(
                'Kubai Icons',
                style: TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 28,
                  letterSpacing: -1.2,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Flutter',
                style: TextStyle(fontSize: 16, color: _muted),
              ),
              const Spacer(),
              if (wide)
                const Text(
                  'Kubai 0.20.1',
                  style: TextStyle(fontSize: 13, color: _muted),
                ),
            ],
          );
          final library = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final style in KubaiStyle.values)
                    ChoiceChip(
                      label: Text(_names[style]!),
                      selected: _style == style,
                      showCheckmark: false,
                      onSelected: (_) => _switch(style),
                      backgroundColor: Colors.white,
                      selectedColor: _ink,
                      side: BorderSide(color: _style == style ? _ink : _border),
                      labelStyle: TextStyle(
                        color: _style == style ? Colors.white : _ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _search,
                onChanged: (q) {
                  setState(() {
                    _query = q;
                    _filter();
                  });
                  _resetScroll();
                },
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: Colors.white,
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  hintText: '搜索图标名称，如 folder',
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: '清空',
                          onPressed: () {
                            _search.clear();
                            setState(() {
                              _query = '';
                              _filter();
                            });
                            _resetScroll();
                          },
                          icon: const Icon(Icons.close, size: 17),
                        ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: _border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: _border),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '${_visible.length} 个图标',
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _visible.isEmpty
                    ? const Center(
                        child: Text('没有匹配的图标', style: TextStyle(color: _muted)),
                      )
                    : Scrollbar(
                        controller: _scroll,
                        child: GridView.builder(
                          controller: _scroll,
                          gridDelegate:
                              const SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: 136,
                                mainAxisExtent: 90,
                                crossAxisSpacing: 7,
                                mainAxisSpacing: 7,
                              ),
                          itemCount: _visible.length,
                          itemBuilder: (context, i) {
                            final icon = _visible[i];
                            return _Cell(
                              key: ValueKey(icon),
                              icon: icon,
                              color: _accent,
                              selected: icon == _selected,
                              animated: _animated,
                              onTap: () => _choose(icon),
                            );
                          },
                        ),
                      ),
              ),
            ],
          );
          Widget inspector(bool compact) {
            final code = 'KubaiIcon(${_types[_style]}.${_selected.identifier})';
            final preview = GestureDetector(
              onTap: _animated ? _play : null,
              child: MouseRegion(
                cursor: _animated
                    ? SystemMouseCursors.click
                    : MouseCursor.defer,
                child: Container(
                  height: compact ? 84 : 185,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Color.lerp(Colors.white, _accent, .085),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: KubaiIcon(
                    _selected,
                    key: ValueKey((_selected, _playId)),
                    color: _accent,
                    size: compact ? 58 : 108,
                    active: _animated ? _active : null,
                  ),
                ),
              ),
            );
            final controls = Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  selected: {_animated},
                  segments: const [
                    ButtonSegment(value: false, label: Text('静态')),
                    ButtonSegment(value: true, label: Text('动效')),
                  ],
                  onSelectionChanged: (v) {
                    _timer?.cancel();
                    setState(() {
                      _animated = v.first;
                      _active = false;
                    });
                    if (_animated) _play();
                  },
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                if (_animated)
                  IconButton(
                    tooltip: '播放动效',
                    onPressed: _play,
                    icon: const Icon(Icons.replay_rounded),
                  ),
              ],
            );
            final colors = Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final c in _accents)
                  Semantics(
                    label: '颜色 ${c.toARGB32().toRadixString(16)}',
                    selected: c == _accent,
                    button: true,
                    child: InkWell(
                      onTap: () => setState(() => _accent = c),
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        width: 29,
                        height: 29,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: c == _accent ? _ink : Colors.transparent,
                          ),
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: c,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
            return DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _border),
              ),
              child: Padding(
                padding: EdgeInsets.all(compact ? 12 : 18),
                child: compact
                    ? Row(
                        children: [
                          SizedBox(width: 82, child: preview),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _selected.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                controls,
                                colors,
                              ],
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          preview,
                          const SizedBox(height: 18),
                          Text(
                            _selected.name,
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 23,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -.6,
                            ),
                          ),
                          const SizedBox(height: 12),
                          controls,
                          const SizedBox(height: 18),
                          colors,
                          const SizedBox(height: 18),
                          const Divider(height: 1, color: _border),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: SelectableText(
                                  code,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 12,
                                    color: _muted,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: '复制 Dart 用法',
                                onPressed: () => Clipboard.setData(
                                  ClipboardData(text: code),
                                ),
                                icon: const Icon(Icons.copy_outlined, size: 16),
                              ),
                            ],
                          ),
                        ],
                      ),
              ),
            );
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              wide ? 28 : 14,
              wide ? 22 : 10,
              wide ? 28 : 14,
              12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                SizedBox(height: wide ? 20 : 8),
                if (wide)
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: library),
                        const SizedBox(width: 20),
                        SizedBox(
                          width: 294,
                          child: SingleChildScrollView(child: inspector(false)),
                        ),
                      ],
                    ),
                  )
                else ...[
                  inspector(true),
                  const SizedBox(height: 10),
                  Expanded(child: library),
                ],
              ],
            ),
          );
        },
      ),
    ),
  );
}

class _Cell extends StatefulWidget {
  const _Cell({
    super.key,
    required this.icon,
    required this.color,
    required this.selected,
    required this.animated,
    required this.onTap,
  });
  final KubaiIconData icon;
  final Color color;
  final bool selected, animated;
  final VoidCallback onTap;
  @override
  State<_Cell> createState() => _CellState();
}

class _CellState extends State<_Cell> {
  var _hover = false;
  @override
  Widget build(BuildContext context) => Semantics(
    selected: widget.selected,
    button: true,
    label: widget.icon.name,
    child: Material(
      color: widget.selected
          ? Color.lerp(Colors.white, widget.color, .07)
          : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: widget.selected ? widget.color : _border),
      ),
      child: InkWell(
        onTap: widget.onTap,
        onHover: (h) => setState(() => _hover = h),
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              KubaiIcon(
                widget.icon,
                color: widget.color,
                size: 33,
                active: widget.animated ? _hover : null,
              ),
              const SizedBox(height: 6),
              Text(
                widget.icon.name,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: widget.selected ? _ink : _muted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
