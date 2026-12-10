import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_state.dart';
import 'screens/bills_screen.dart';
import 'screens/debts_screen.dart';
import 'screens/home_screen.dart';
import 'screens/quick_add_screen.dart';
import 'screens/savings_screen.dart';
import 'screens/setup_screen.dart';
import 'screens/year_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState();
  await state.load();
  runApp(ChangeNotifierProvider.value(value: state, child: const BudgetApp()));
}

class BudgetApp extends StatelessWidget {
  const BudgetApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sunny Days Budget',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: Selector<AppState, bool>(
        selector: (_, s) => s.isSetUp,
        builder: (_, isSetUp, __) => isSetUp ? const HomeShell() : const SetupScreen(),
      ),
    );
  }
}

/// Home and Bills tabs with the chunky bottom bar and the big + button.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  void _openQuickAdd() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QuickAddScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _tab,
          children: [
            HomeScreen(onShowBills: () => setState(() => _tab = 1), onShowSavings: () => setState(() => _tab = 2)),
            const BillsScreen(),
            const SavingsScreen(),
            const DebtsScreen(),
            const YearScreen(),
          ],
        ),
      ),
      bottomNavigationBar: _BottomBar(
        tab: _tab,
        onTab: (i) => setState(() => _tab = i),
        onAdd: _openQuickAdd,
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.tab, required this.onTab, required this.onAdd});
  final int tab;
  final ValueChanged<int> onTab;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.ink, width: borderWidth)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Row(
            children: [
              Expanded(child: _NavItem(icon: Icons.home_rounded, label: 'Home', selected: tab == 0, onTap: () => onTab(0))),
              Expanded(child: _NavItem(icon: Icons.receipt_long_rounded, label: 'Bills', selected: tab == 1, onTap: () => onTab(1))),
              Semantics(
                button: true,
                label: 'Add spending',
                child: GestureDetector(
                  onTap: onAdd,
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: AppColors.pink,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.ink, width: borderWidth),
                      boxShadow: const [BoxShadow(color: AppColors.ink, offset: Offset(3, 3))],
                    ),
                    child: const Icon(Icons.add_rounded, size: 34, color: AppColors.ink),
                  ),
                ),
              ),
              Expanded(child: _NavItem(icon: Icons.local_florist_rounded, label: 'Save', selected: tab == 2, onTap: () => onTab(2))),
              Expanded(child: _NavItem(icon: Icons.trending_down_rounded, label: 'Debts', selected: tab == 3, onTap: () => onTab(3))),
              Expanded(child: _NavItem(icon: Icons.bar_chart_rounded, label: 'Year', selected: tab == 4, onTap: () => onTab(4))),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, required this.selected, required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colour = selected ? AppColors.purple : AppColors.quiet;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: colour, size: 26),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontFamily: 'Nunito', fontSize: 12, fontWeight: selected ? FontWeight.w800 : FontWeight.w700, color: colour)),
          ],
        ),
      ),
    );
  }
}
