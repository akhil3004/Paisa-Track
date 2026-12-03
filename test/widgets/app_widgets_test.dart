import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisa_track/core/theme/app_theme.dart';
import 'package:paisa_track/core/widgets/amount_display.dart';
import 'package:paisa_track/core/widgets/empty_state.dart';
import 'package:paisa_track/core/widgets/month_selector.dart';
import 'package:paisa_track/shared/models/transaction_type.dart';

Widget _host(Widget child) {
  return MaterialApp(
    theme: AppTheme.dark,
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  testWidgets('AmountDisplay renders Indian rupee formatting and type colour', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AmountDisplay(
              amountPaise: 12345678,
              type: TransactionType.income,
              showSign: true,
            ),
            AmountDisplay(
              amountPaise: 12050,
              type: TransactionType.expense,
              showSign: true,
            ),
          ],
        ),
      ),
    );

    expect(find.text('+₹1,23,456.78'), findsOneWidget);
    expect(find.text('-₹120.50'), findsOneWidget);

    final incomeText = tester.widget<Text>(find.text('+₹1,23,456.78'));
    expect(incomeText.style?.color, const Color(0xFF56D6A0));

    final expenseText = tester.widget<Text>(find.text('-₹120.50'));
    expect(expenseText.style?.color, const Color(0xFFFF818A));
  });

  testWidgets('EmptyState shows message and fires its action', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      _host(
        EmptyState(
          title: 'Nothing here',
          message: 'Add something to begin.',
          actionLabel: 'Retry',
          onAction: () => tapped = true,
        ),
      ),
    );

    expect(find.text('Nothing here'), findsOneWidget);
    expect(find.text('Add something to begin.'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(tapped, isTrue);
  });

  testWidgets('MonthSelector navigates across a year boundary', (tester) async {
    DateTime? selected;
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 360,
          child: MonthSelector(
            month: DateTime(2026, 1, 1),
            onChanged: (month) => selected = month,
          ),
        ),
      ),
    );

    expect(find.text('January 2026'), findsOneWidget);

    await tester.tap(find.byTooltip('Previous month'));
    await tester.pump();
    expect(selected, DateTime(2025, 12, 1));

    await tester.tap(find.byTooltip('Next month'));
    await tester.pump();
    expect(selected, DateTime(2026, 2, 1));
  });
}
