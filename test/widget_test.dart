import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_tracker/presentation/screens/task/widgets/task_filter_empty_state.dart';

void main() {
  testWidgets('TaskFilterEmptyState renders reset CTA and triggers callback', (
    WidgetTester tester,
  ) async {
    bool resetCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TaskFilterEmptyState(
            onResetFilters: () {
              resetCalled = true;
            },
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.filter_alt_off_rounded), findsOneWidget);
    expect(find.text('Reset Filters'), findsOneWidget);

    await tester.tap(find.text('Reset Filters'));
    await tester.pump();

    expect(resetCalled, isTrue);
  });
}
