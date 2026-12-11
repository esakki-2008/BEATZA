import 'package:flutter/material.dart';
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

  testWidgets('MyMusic DNA saves taste preferences on device', (tester) async {
    await tester.pumpWidget(const BeatzaApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('MyMusic DNA'));
    await tester.pumpAndSettle();
    expect(find.text('MYMUSIC DNA'), findsOneWidget);
    final languageChip = find.widgetWithText(FilterChip, 'Hindi');
    await tester.ensureVisible(languageChip);
    await tester.pumpAndSettle();
    await tester.tap(languageChip);
    final genreChip = find.widgetWithText(FilterChip, 'Kuthu');
    await tester.ensureVisible(genreChip);
    await tester.pumpAndSettle();
    await tester.tap(genreChip);
    final moodChip = find.widgetWithText(FilterChip, 'Travel');
    await tester.ensureVisible(moodChip);
    await tester.pumpAndSettle();
    await tester.tap(moodChip);
    await tester.scrollUntilVisible(find.text('Favourite singers'), 350, scrollable: find.byType(Scrollable).last);
    final singerField = find.byWidgetPredicate((widget) => widget is TextField && widget.decoration?.hintText == 'Add a singer name');
    await tester.enterText(singerField, 'A. R. Rahman');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('A. R. Rahman'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Save my music DNA'), 350, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Save my music DNA'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('beatza.dna.languages'), contains('Hindi'));
    expect(prefs.getStringList('beatza.dna.genres'), contains('Kuthu'));
    expect(prefs.getStringList('beatza.dna.moods'), contains('Travel'));
    expect(prefs.getStringList('beatza.dna.singers'), contains('A. R. Rahman'));
  });

}
