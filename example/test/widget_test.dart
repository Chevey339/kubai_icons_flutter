import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kubai_gallery/main.dart';
import 'package:kubai_icons_flutter/kubai_icons_flutter.dart';

void main() {
  testWidgets('search and switch among the three icon styles', (tester) async {
    await tester.pumpWidget(const GalleryApp());
    expect(find.text('Kubai Icons'), findsOneWidget);
    await tester.tap(find.text('双色'));
    await tester.pump();
    await tester.enterText(find.byType(EditableText), 'folder');
    await tester.pumpAndSettle();
    expect(find.text('folder'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'gallery tiles use the icon hover trigger independently of selection',
    (tester) async {
      await tester.pumpWidget(const GalleryApp());
      await tester.enterText(find.byType(EditableText), 'bookmark');
      await tester.pumpAndSettle();
      final tile = find.byWidgetPredicate(
        (w) => w is KubaiIcon && w.icon == KubaiIcons.bookmark,
      );
      expect(tester.widget<KubaiIcon>(tile).interactive, isTrue);
      expect(tester.widget<KubaiIcon>(tile).active, isNull);
      await tester.tap(find.text('静态'));
      await tester.pumpAndSettle();
      expect(tester.widget<KubaiIcon>(tile).interactive, isFalse);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
