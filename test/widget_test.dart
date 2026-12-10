import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weekly_budget/app_state.dart';
import 'package:weekly_budget/main.dart';

void main() {
  testWidgets('first launch shows the welcome screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState();
    await state.load();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(value: state, child: const BudgetApp()),
    );
    await tester.pump();
    expect(find.text("Let's get started"), findsOneWidget);
  });
}
