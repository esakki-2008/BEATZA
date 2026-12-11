import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:beatza/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('BEATZA home screen renders local music import', (tester) async {
    await tester.pumpWidget(const BeatzaApp());
    await tester.pumpAndSettle();
    expect(find.text('BEATZA'), findsOneWidget);
    expect(find.text('FEEL EVERY BEAT.'), findsOneWidget);
    expect(find.text('Feel the rhythm.'), findsOneWidget);
    expect(find.text('Bring your music'), findsOneWidget);
    expect(find.text('Import'), findsOneWidget);
  });

  testWidgets('bottom navigation opens Search and Library', (tester) async {
    await tester.pumpWidget(const BeatzaApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Search').last);
    await tester.pumpAndSettle();
    expect(find.text('No matching tracks'), findsOneWidget);
    await tester.tap(find.text('Library').last);
    await tester.pumpAndSettle();
    expect(find.text('Your Library'), findsOneWidget);
    expect(find.text('Your library is waiting'), findsOneWidget);
    await tester.tap(find.byTooltip('Storage manager'));
    await tester.pumpAndSettle();
    expect(find.text('STORAGE MANAGER'), findsOneWidget);
    expect(find.text('No music stored in BEATZA.'), findsOneWidget);
  });
}
