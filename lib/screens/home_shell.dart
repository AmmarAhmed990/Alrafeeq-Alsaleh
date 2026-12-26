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
import 'wird_screen.dart';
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
  _Dest('الورد', Icons.auto_stories_outlined, Icons.auto_stories),
  _Dest('أسئلة دينية', Icons.quiz_outlined, Icons.quiz),
  _Dest('سور القرآن', Icons.menu_book_outlined, Icons.menu_book),
  _Dest('حسابي', Icons.person_outline, Icons.person),
];

/// الجوال: شريط سفلي. الشاشات العريضة: شريط علوي ثابت فيه الشعار والروابط.
/// الترتيب: الرئيسية، الورد، أسئلة دينية، سور القرآن، حسابي (من اليمين لليسار).
class HomeShell extends StatefulWidget {
  final SharedPreferences prefs;
  final String? initialCode;
  final VoidCallback? onInviteOpened;
  const HomeShell({super.key, required this.prefs, this.initialCode, this.onInviteOpened});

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
    // رابط دعوة: افتح تبويب الورد ثم المجموعة مباشرة
    final invite = widget.initialCode;
    if (invite != null) {
      tab = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.onInviteOpened?.call();
        _push(invite);
      });
    }
  }

  /// يجلب مجموعات المستخدم من الخادم وأسماءها.
  Future<void> _refreshGroups() async {
    final l = await discoverGroups(widget.prefs);
    final n = await groupNames(l);
    if (!mounted) return;
    setState(() {
      groups = l;
      names = n;
      if (code != null && !l.contains(code)) code = null; // غادرها أو حُذفت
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

  /// بعد إنشاء مجموعة أو الانضمام: تُحفظ في القائمة وتُفتح.
  void _open(String c) {
    if (!groups.contains(c)) groups.add(c);
    saveGroups(widget.prefs, groups);
    setState(() => tab = 1);
    _push(c);
    _refreshGroups();
  }

  /// يفتح صفحة المجموعة فوق تبويب الورد.
  Future<void> _push(String c) async {
    widget.prefs.setString('last', c);
    setState(() => code = c);
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (ctx) => GroupScreen(
        key: ValueKey('$c:${AccountSync.user?.id}'),
        code: c,
        prefs: widget.prefs,
        onLeave: () {
          Navigator.of(ctx).pop();
          _leave(c);
        },
      ),
    ));
    if (mounted) setState(() => homeTick++); // تحديث بطاقات الورد والرئيسية
    _refreshGroups();
  }

  /// يخفي المجموعة من هذا الجهاز (بعد المغادرة أو الحذف).
  void _leave(String c) {
    groups.remove(c);
    saveGroups(widget.prefs, groups);
    widget.prefs.remove('$groupCachePrefix$c');
    final next = groups.isNotEmpty ? groups.first : null;
    if (next == null) {
      widget.prefs.remove('last');
    } else {
      widget.prefs.setString('last', next);
    }
    setState(() => code = next);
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
        if (i <= 1) homeTick++; // يحدّث الرئيسية والورد عند فتحهما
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
          onGoAccount: () => setState(() => tab = 1), // «حدد وردك» صار في تبويب الورد
          onGoGroup: () {
            setState(() => tab = 1);
            if (code != null) _push(code!);
          },
        ),
        WirdScreen(
          key: ValueKey('wird$homeTick'),
          prefs: widget.prefs,
          groups: groups,
          names: names,
          onOpenGroup: _push,
          onAddGroup: _addGroup,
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
          border: Border(top: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.08))),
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
      decoration: BoxDecoration(
        color: cardColor(context),
        border: Border(bottom: BorderSide(color: cs.onSurface.withOpacity(0.08))),
      ),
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
                      fontWeight: FontWeight.w500,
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
                  fontWeight: sel ? FontWeight.w500 : FontWeight.w400,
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
