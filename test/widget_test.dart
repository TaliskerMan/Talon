import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:talon/app.dart';
import 'package:talon/ui/board/board_screen.dart';

void main() {
  testWidgets('app boots, precaches assets, and shows a dealt board', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const ProviderScope(child: TalonApp()));
    // Image decoding runs real async work that a testWidgets FakeAsync zone
    // can't advance, so give it a real event loop turn via runAsync. Not
    // pumpAndSettle for the rest: GameController runs a periodic 1s timer
    // for the in-game clock, which would never let it quiesce.
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();

    expect(find.text('Talon'), findsOneWidget);
    expect(find.byType(BoardScreen), findsOneWidget);
    // 7 tableau piles + a stock pile + waste all render at least one Image.
    expect(find.byType(Image), findsWidgets);

    // Verify zoom controls in AppBar
    expect(find.byIcon(Icons.zoom_out), findsOneWidget);
    expect(find.byIcon(Icons.zoom_in), findsOneWidget);
    expect(find.byIcon(Icons.aspect_ratio), findsOneWidget);

    // Tap zoom out icon
    await tester.tap(find.byIcon(Icons.zoom_out));
    await tester.pump();

    // Open card size menu
    await tester.tap(find.byIcon(Icons.aspect_ratio));
    await tester.pumpAndSettle();
    expect(find.text('25% (Tiny - Laptop)'), findsOneWidget);

    // Select 25% scale
    await tester.tap(find.text('25% (Tiny - Laptop)'));
    await tester.pumpAndSettle();
  });
}
