import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_screen.dart';
import 'home_screen.dart';
import 'group_screen.dart';
import 'landing_screen.dart';
import 'surahs_screen.dart';

/// الشريط السفلي. الترتيب في الكود: الرئيسية، المجموعة، السور، حسابي.
/// في الواجهة العربية (من اليمين لليسار) يظهر من اليسار: حسابي، السور، المجموعة، الرئيسية.
class HomeShell extends StatefulWidget {
  final SharedPreferences prefs;
  final String? initialCode;
  const HomeShell({super.key, required this.prefs, this.initialCode});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int tab = 0; // يفتح على الرئيسية
  int homeTick = 0;
  String? code;

  @override
  void initState() {
    super.initState();
    code = widget.initialCode;
  }

  void _open(String c) {
    widget.prefs.setString('last', c);
    setState(() {
      code = c;
      tab = 1;
    });
  }

  void _leave() {
    widget.prefs.remove('last');
    setState(() => code = null);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: tab,
        children: [
          HomeScreen(
            key: ValueKey('home$homeTick'),
            prefs: widget.prefs,
            onGoAccount: () => setState(() => tab = 3),
          ),
          code == null
              ? LandingScreen(prefs: widget.prefs, onOpen: _open)
              : GroupScreen(key: ValueKey(code), code: code!, prefs: widget.prefs, onLeave: _leave),
          SurahsScreen(prefs: widget.prefs),
          AccountScreen(prefs: widget.prefs),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() {
          if (i == 0) homeTick++;
          tab = i;
        }),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'الرئيسية',
          ),
          NavigationDestination(
            icon: Icon(Icons.groups_outlined),
            selectedIcon: Icon(Icons.groups),
            label: 'المجموعة',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'سور القرآن',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'حسابي',
          ),
        ],
      ),
    );
  }
}
