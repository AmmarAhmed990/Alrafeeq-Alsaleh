import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../account_sync.dart';
import '../appearance.dart';
import '../responsive.dart';
import '../widgets.dart';
import 'account_screen.dart';
import 'group_screen.dart';
import 'home_screen.dart';
import 'landing_screen.dart';
import 'surahs_screen.dart';
import '../i18n.dart';
import '../my_groups.dart';
import '../quiz.dart';

class _Dest {
  final String label;
  final IconData icon, selectedIcon;
  const _Dest(this.label, this.icon, this.selectedIcon);
}

const _dests = [
  _Dest('الرئيسية', Icons.home_outlined, Icons.home),
  _Dest('المجموعة', Icons.groups_outlined, Icons.groups),
  _Dest('أسئلة دينية', Icons.quiz_outlined, Icons.quiz),
  _Dest('سور القرآن', Icons.menu_book_outlined, Icons.menu_book),
  _Dest('حسابي', Icons.person_outline, Icons.person),
];

/// الجوال: شريط سفلي. الشاشات العريضة: شريط علوي ثابت فيه الشعار والروابط.
/// الترتيب: الرئيسية، المجموعة، أسئلة دينية، سور القرآن، حسابي (من اليمين لليسار).
class HomeShell extends StatefulWidget {
  final SharedPreferences prefs;
  final String? initialCode;
  const HomeShell({super.key, required this.prefs, this.initialCode});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int tab = 0;
  int homeTick = 0;
  String? code;
  List<String> groups = [];
  Map<String, String> names = {};

  @override
  void initState() {
    super.initState();
    AccountSync.start(widget.prefs);
    accountTick.addListener(_onAccount);
    code = widget.initialCode;
    groups = savedGroups(widget.prefs);
    if (code != null && !groups.contains(code)) groups.insert(0, code!);
    _refreshGroups();
  }

  /// يجلب مجموعات المستخدم من الخادم وأسماءها.
  Future<void> _refreshGroups() async {
    final l = await discoverGroups(widget.prefs);
    final n = await groupNames(l);
    if (!mounted) return;
    setState(() {
      groups = l;
      names = n;
      if (code == null && l.isNotEmpty) code = widget.prefs.getString('last') ?? l.first;
    });
  }

  void _onAccount() {
    if (!mounted) return;
    setState(() {
      homeTick++;
      code = widget.prefs.getString('last');
      groups = savedGroups(widget.prefs);
    });
    _refreshGroups();
  }

  @override
  void dispose() {
    accountTick.removeListener(_onAccount);
    super.dispose();
  }

  void _open(String c) {
    widget.prefs.setString('last', c);
    if (!groups.contains(c)) groups.add(c);
    saveGroups(widget.prefs, groups);
    setState(() {
      code = c;
      tab = 1;
    });
    _refreshGroups();
  }

  /// يخفي المجموعة الحالية من هذا الجهاز وينتقل لمجموعة أخرى إن وُجدت.
  void _leave() {
    groups.remove(code);
    saveGroups(widget.prefs, groups);
    final next = groups.isNotEmpty ? groups.first : null;
    if (next == null) {
      widget.prefs.remove('last');
    } else {
      widget.prefs.setString('last', next);
    }
    setState(() => code = next);
  }

  void _switchTo(String c) {
    widget.prefs.setString('last', c);
    setState(() => code = c);
  }

  /// إنشاء مجموعة جديدة أو الانضمام لأخرى، مع بقاء المجموعات الحالية.
  void _addGroup() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (ctx) => LandingScreen(
        prefs: widget.prefs,
        pushed: true,
        onOpen: (c) {
          Navigator.of(ctx).pop();
          _open(c);
        },
      ),
    ));
  }

  void _select(int i) => setState(() {
        if (i == 0) homeTick++;
        tab = i;
      });

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final body = IndexedStack(
      index: tab,
      children: [
        HomeScreen(
          key: ValueKey('home$homeTick'),
          prefs: widget.prefs,
          onGoAccount: () => setState(() => tab = 4),
          onGoGroup: () => setState(() => tab = 1),
        ),
        code == null
            ? LandingScreen(prefs: widget.prefs, onOpen: _open)
            : GroupScreen(
                key: ValueKey('$code:${AccountSync.user?.id}'),
                code: code!,
                prefs: widget.prefs,
                onLeave: _leave,
                switcher: GroupSwitcher(
                  codes: groups,
                  names: names,
                  current: code!,
                  onSwitch: _switchTo,
                  onAdd: _addGroup,
                ),
              ),
        QuizScreen(prefs: widget.prefs, tab: true),
        SurahsScreen(prefs: widget.prefs),
        AccountScreen(prefs: widget.prefs),
      ],
    );

    if (wide) {
      return Scaffold(
        body: Column(children: [
          _TopNav(index: tab, onTap: _select),
          Expanded(child: body),
        ]),
      );
    }
    return Scaffold(
      body: body,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: cardColor(context),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 20,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: NavigationBar(
          elevation: 0,
          selectedIndex: tab,
          onDestinationSelected: _select,
          destinations: [
            for (final d in _dests)
              NavigationDestination(
                icon: Icon(d.icon),
                selectedIcon: Icon(d.selectedIcon),
                label: tr(d.label),
              ),
          ],
        ),
      ),
    );
  }
}

class _TopNav extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  const _TopNav({required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(color: cardColor(context), boxShadow: softShadow()),
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: kContentMax),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 32, vertical: 12),
              child: Row(children: [
                Brand(size: 40),
                SizedBox(width: 12),
                Text(tr('الرفيق الصالح'),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).brightness == Brightness.light
                          ? Color(0xFF1B4332)
                          : cs.primary,
                    )),
                Spacer(),
                for (var i = 0; i < _dests.length; i++)
                  Padding(
                    padding: EdgeInsetsDirectional.only(start: 4),
                    child: _NavLink(dest: _dests[i], selected: i == index, onTap: () => onTap(i)),
                  ),
                SizedBox(width: 16),
                LangSwitch(),
                SizedBox(width: 8),
                ThemeSwitch(),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavLink extends StatefulWidget {
  final _Dest dest;
  final bool selected;
  final VoidCallback onTap;
  const _NavLink({required this.dest, required this.selected, required this.onTap});

  @override
  State<_NavLink> createState() => _NavLinkState();
}

class _NavLinkState extends State<_NavLink> {
  bool hover = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sel = widget.selected;
    final bg = sel
        ? cs.primaryContainer
        : hover
            ? cs.primary.withOpacity(0.08)
            : Colors.transparent;
    final fg = sel || hover ? cs.primary : cs.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: sel,
      label: tr(widget.dest.label),
      child: MouseRegion(
        onEnter: (_) => setState(() => hover = true),
        onExit: (_) => setState(() => hover = false),
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: Duration(milliseconds: 160),
            curve: Curves.easeOut,
            height: 44,
            padding: EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(sel ? widget.dest.selectedIcon : widget.dest.icon, size: 20, color: fg),
              SizedBox(width: 8),
              AnimatedDefaultTextStyle(
                duration: Duration(milliseconds: 160),
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 15,
                  fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                  color: fg,
                ),
                child: Text(tr(widget.dest.label)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
