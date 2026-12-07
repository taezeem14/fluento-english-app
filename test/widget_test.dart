import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('FluentoApp boots and renders the Design System Gallery', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: FluentoApp()));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(DesignSystemGalleryScreen), findsOneWidget);
    expect(find.byType(ChunkyButton), findsWidgets);
  });
}
