import 'package:flutter_test/flutter_test.dart';
import 'package:beatza/main.dart';

void main() {
  testWidgets('BEATZA home screen renders its brand and tagline', (tester) async {
    await tester.pumpWidget(const BeatzaApp());

    expect(find.text('BEATZA'), findsOneWidget);
    expect(find.text('FEEL EVERY BEAT.'), findsOneWidget);
    expect(find.text('Feel the rhythm.'), findsOneWidget);
  });

  testWidgets('bottom navigation opens Search and Library', (tester) async {
    await tester.pumpWidget(const BeatzaApp());

    await tester.tap(find.text('Search').last);
    await tester.pumpAndSettle();
    expect(find.text('Browse languages'), findsOneWidget);

    await tester.tap(find.text('Library').last);
    await tester.pumpAndSettle();
    expect(find.text('Your Library'), findsOneWidget);
    expect(find.text('Downloads'), findsOneWidget);
  });
}
