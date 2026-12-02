import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kubai_gallery/main.dart';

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
}
