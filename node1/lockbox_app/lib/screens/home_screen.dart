import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';
import '../theme.dart';
import '../ui_helpers.dart';
import 'login_screen.dart';
import 'booking_create_screen.dart';
import 'bookings_screen.dart';
import 'access_log_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentTab = 0;
  final List<Widget> _tabs = [
    const _HomeTab(),
    const BookingsScreen(),
    AccessLogScreen(),
  ];

  final DateTime _startupTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    _watchFailedAttempts();
  }

  void _watchFailedAttempts() {
    FirebaseDatabase.instance.ref("accesslog").onChildAdded.listen((event) {
      final data = event.snapshot.value;
      if (data is Map) {
        final success = data["success"] == 1 || data["success"] == true;
        if (!success && mounted) {
          // Ignore historical entries that existed before app started
          final ts = data["timestamp"]?.toString() ?? "";
          final entryTime = DateTime.tryParse(ts);
          if (entryTime != null && entryTime.isBefore(_startupTime)) return;
          final method = data["method"]?.toString() ?? "Unknown";
          _showFailedAlert(method);
        }
      }
    });
  }

  void _showFailedAlert(String method) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      backgroundColor: AppColors.error,
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      duration: const Duration(seconds: 5),
      content: Row(children: [
        const Icon(Icons.warning_rounded, color: Colors.white, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text("Failed access attempt via $method",
          style: const TextStyle(color: Colors.white,
            fontWeight: FontWeight.w600, fontSize: 13))),
        TextButton(
          onPressed: () {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            setState(() => _currentTab = 2);
          },
          child: const Text("View",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
      ]),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(index: _currentTab, children: _tabs),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: const Border(top: BorderSide(color: AppColors.border, width: 0.5)),
          boxShadow: [BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 16, offset: const Offset(0, -4))],
        ),
        child: SafeArea(child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            _NavItem(icon: Icons.home_rounded, label: "Home",
              selected: _currentTab == 0,
              onTap: () => setState(() => _currentTab = 0)),
            _NavItem(icon: Icons.qr_code_rounded, label: "Bookings",
              selected: _currentTab == 1,
              onTap: () => setState(() => _currentTab = 1)),
            _NavItem(icon: Icons.history_rounded, label: "Access Log",
              selected: _currentTab == 2,
              onTap: () => setState(() => _currentTab = 2)),
          ]),
        )),
      ),
      floatingActionButton: _currentTab == 0
        ? FloatingActionButton.extended(
            onPressed: () => Navigator.push(context,
              FadeSlideRoute(page: const BookingCreateScreen())),
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            elevation: 6,
            icon: const Icon(Icons.add_rounded),
            label: const Text("Book a Viewing",
              style: TextStyle(fontWeight: FontWeight.w700)),
          )
        : null,
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _NavItem({required this.icon, required this.label,
    required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Expanded(child: GestureDetector(
    onTap: onTap, behavior: HitTestBehavior.opaque,
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        decoration: BoxDecoration(
          color: selected
            ? AppColors.primary.withValues(alpha: 0.15) : Colors.transparent,
          borderRadius: BorderRadius.circular(20)),
        child: Icon(icon,
          color: selected ? AppColors.accent : AppColors.textSecondary,
          size: 24)),
      const SizedBox(height: 2),
      Text(label, style: TextStyle(
        fontSize: 11, fontWeight: FontWeight.w600,
        color: selected ? AppColors.accent : AppColors.textSecondary)),
    ]),
  ));
}


class _HomeTab extends StatefulWidget {
  const _HomeTab();
  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> with TickerProviderStateMixin {
  Map<String, dynamic>? _nextBooking;
  bool   _loadingNext = true;
  String _userName    = "";
  int    _totalViewed = 0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final nameSnap = await FirebaseDatabase.instance
        .ref("users/${user.uid}/name").get();
    final name = nameSnap.exists
        ? nameSnap.value.toString()
        : (user.email ?? "").split('@')[0];

    final safeKey = sanitizeEmail(user.email ?? '');
    final qrSnap  = await FirebaseDatabase.instance.ref("qrcodes").get();
    Map<String, dynamic>? next;
    int usedCount = 0;

    if (qrSnap.exists && qrSnap.value is Map) {
      (qrSnap.value as Map).forEach((userid, qrEntries) {
        if (userid.toString() != safeKey) return;
        if (qrEntries is Map) {
          qrEntries.forEach((_, qrData) {
            if (qrData is Map) {
              final entry = Map<String, dynamic>.from(qrData);
              final exp  = DateTime.tryParse(entry["exptime"]?.toString() ?? "");
              final used = entry["used"] == true || entry["used"] == 1;
              if (used) { usedCount++; }
              if (!used && exp != null && exp.isAfter(DateTime.now())) {
                if (next == null) {
                  next = entry;
                } else {
                  final a = DateTime.tryParse(next!["starttime"]?.toString() ?? "");
                  final b = DateTime.tryParse(entry["starttime"]?.toString() ?? "");
                  if (b != null && a != null && b.isBefore(a)) { next = entry; }
                }
              }
            }
          });
        }
      });
    }

    if (mounted) {
      setState(() {
        _userName    = name;
        _nextBooking = next;
        _totalViewed = usedCount;
        _loadingNext = false;
      });
    }
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return "Good morning";
    if (h < 17) return "Good afternoon";
    return "Good evening";
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(child: CustomScrollView(slivers: [

      SliverToBoxAdapter(child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_greeting, style: const TextStyle(
              fontSize: 13, color: AppColors.textSecondary,
              fontWeight: FontWeight.w500)),
            Text(_userName.isEmpty ? "Welcome" : _userName,
              style: const TextStyle(fontSize: 26,
                fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
          ]),
          Row(children: [
            Container(
              width: 44, height: 44,
              decoration: const BoxDecoration(shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [AppColors.primary, AppColors.accent],
                  begin: Alignment.topLeft, end: Alignment.bottomRight)),
              child: Center(child: Text(
                _userName.isEmpty ? "?" : _userName[0].toUpperCase(),
                style: const TextStyle(color: Colors.white,
                  fontSize: 18, fontWeight: FontWeight.w800)))),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: () async {
                await FirebaseAuth.instance.signOut();
                if (!context.mounted) return;
                Navigator.pushReplacement(context,
                  FadeSlideRoute(page: const LoginScreen()));
              },
              child: Container(
                width: 44, height: 44,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border)),
                child: const Icon(Icons.logout_rounded,
                  color: AppColors.textSecondary, size: 18))),
          ]),
        ]),
      )),

      const SliverToBoxAdapter(child: SizedBox(height: 20)),

      SliverToBoxAdapter(child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(children: [
          _MiniStat(
            icon: Icons.home_work_rounded,
            label: "Houses viewed",
            value: "$_totalViewed",
            color: AppColors.primary),
          const SizedBox(width: 10),
          _MiniStat(
            icon: Icons.shield_rounded,
            label: "Lockbox status",
            value: "Online",
            color: AppColors.success,
            showPulse: true),
        ]),
      )),

      const SliverToBoxAdapter(child: SizedBox(height: 20)),

      SliverToBoxAdapter(child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text("Next viewing", style: TextStyle(
            fontSize: 16, fontWeight: FontWeight.w700,
            color: AppColors.textPrimary)),
          const SizedBox(height: 12),
          _loadingNext
            ? const NextBookingSkeleton()
            : _nextBooking == null
              ? _emptyBookingCard(context)
              : _nextBookingCard(_nextBooking!),
        ]),
      )),

      const SliverToBoxAdapter(child: SizedBox(height: 20)),

      SliverToBoxAdapter(child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text("Viewing checklist", style: TextStyle(
            fontSize: 16, fontWeight: FontWeight.w700,
            color: AppColors.textPrimary)),
          const SizedBox(height: 12),
          const _ViewingChecklist(),
        ]),
      )),

      const SliverToBoxAdapter(child: SizedBox(height: 20)),

      SliverToBoxAdapter(child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text("How it works", style: TextStyle(
            fontSize: 16, fontWeight: FontWeight.w700,
            color: AppColors.textPrimary)),
          const SizedBox(height: 12),
          const _HowItWorks(),
        ]),
      )),

      const SliverToBoxAdapter(child: SizedBox(height: 100)),
    ]));
  }

  Widget _nextBookingCard(Map<String, dynamic> b) {
    final start   = DateTime.tryParse(b["starttime"]?.toString() ?? "");
    final exp     = DateTime.tryParse(b["exptime"]?.toString() ?? "");
    final now     = DateTime.now();
    final isNow   = start != null && exp != null &&
        now.isAfter(start) && now.isBefore(exp);
    final isToday = start != null &&
        start.year == now.year &&
        start.month == now.month &&
        start.day == now.day;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, Color(0xFF1E88E5)],
          begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(
          color: AppColors.primary.withValues(alpha: 0.4),
          blurRadius: 20, offset: const Offset(0, 8))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20)),
            child: Text(
              isNow ? "Access Active Now" : isToday ? "Today" : "Upcoming",
              style: const TextStyle(color: Colors.white,
                fontSize: 11, fontWeight: FontWeight.w700))),
          const Icon(Icons.house_rounded, color: Colors.white54, size: 28),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          const Icon(Icons.location_on_rounded, color: Colors.white70, size: 14),
          const SizedBox(width: 4),
          Text("Property viewing scheduled",
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75), fontSize: 12)),
        ]),
        const SizedBox(height: 8),
        Text(start != null ? DateFormat("EEEE, MMMM d").format(start) : "—",
          style: const TextStyle(color: Colors.white,
            fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(start != null && exp != null
          ? "${DateFormat('h:mm a').format(start)}  →  ${DateFormat('h:mm a').format(exp)}"
          : "",
          style: TextStyle(color: Colors.white.withValues(alpha: 0.75),
            fontSize: 14, fontWeight: FontWeight.w500)),
        if (isNow) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10)),
            child: const Row(children: [
              Icon(Icons.qr_code_rounded, color: Colors.white, size: 14),
              SizedBox(width: 8),
              Text("Go to Bookings tab to scan in",
                style: TextStyle(color: Colors.white,
                  fontSize: 12, fontWeight: FontWeight.w600)),
            ])),
        ],
      ]),
    );
  }

  Widget _emptyBookingCard(BuildContext context) => GestureDetector(
    onTap: () => Navigator.push(context,
      FadeSlideRoute(page: const BookingCreateScreen())),
    child: Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border)),
      child: Row(children: [
        Container(
          width: 48, height: 48,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(14)),
          child: const Icon(Icons.add_home_rounded,
            color: AppColors.primary, size: 24)),
        const SizedBox(width: 16),
        const Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text("No upcoming viewings", style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700, fontSize: 14)),
          SizedBox(height: 2),
          Text("Book a slot to view a property",
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        ])),
        const Icon(Icons.arrow_forward_ios_rounded,
          color: AppColors.textSecondary, size: 14),
      ]),
    ),
  );
}

class _MiniStat extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final bool showPulse;
  const _MiniStat({required this.icon, required this.label,
    required this.value, required this.color, this.showPulse = false});

  @override
  Widget build(BuildContext context) => Expanded(child: Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.border)),
    child: Row(children: [
      Container(
        width: 36, height: 36,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: color, size: 18)),
      const SizedBox(width: 10),
      Expanded(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(value, style: TextStyle(
            color: color, fontSize: 16, fontWeight: FontWeight.w800)),
          if (showPulse) ...[
            const SizedBox(width: 6),
            PulsingDot(color: color, size: 5),
          ],
        ]),
        Text(label, style: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 10, fontWeight: FontWeight.w500)),
      ])),
    ]),
  ));
}

class _ViewingChecklist extends StatefulWidget {
  const _ViewingChecklist();
  @override
  State<_ViewingChecklist> createState() => _ViewingChecklistState();
}

class _ViewingChecklistState extends State<_ViewingChecklist> {
  final List<bool> _checked = List.filled(6, false);

  static const _tips = [
    ("Check natural lighting in each room",      Icons.wb_sunny_rounded),
    ("Test all taps and water pressure",          Icons.water_drop_rounded),
    ("Inspect walls and ceilings for damp",       Icons.format_paint_rounded),
    ("Check phone signal throughout the house",   Icons.signal_cellular_alt_rounded),
    ("Note storage space and cupboard sizes",     Icons.inventory_2_rounded),
    ("Check the boiler age and condition",        Icons.thermostat_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final done = _checked.where((c) => c).length;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border)),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Row(children: [
            Expanded(child: Text("$done / ${_tips.length} checked",
              style: const TextStyle(color: AppColors.textSecondary,
                fontSize: 12, fontWeight: FontWeight.w600))),
            Text("${(done / _tips.length * 100).round()}%",
              style: TextStyle(
                color: done == _tips.length ? AppColors.success : AppColors.primary,
                fontSize: 12, fontWeight: FontWeight.w800)),
          ])),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: done / _tips.length,
              backgroundColor: AppColors.border,
              valueColor: AlwaysStoppedAnimation(
                done == _tips.length ? AppColors.success : AppColors.primary),
              minHeight: 4))),
        const SizedBox(height: 4),
        ...List.generate(_tips.length, (i) {
          final (tip, icon) = _tips[i];
          return InkWell(
            onTap: () => setState(() => _checked[i] = !_checked[i]),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.border, width: 0.5))),
              child: Row(children: [
                Icon(icon,
                  color: _checked[i] ? AppColors.success : AppColors.textSecondary,
                  size: 16),
                const SizedBox(width: 12),
                Expanded(child: Text(tip, style: TextStyle(
                  color: _checked[i] ? AppColors.textSecondary : AppColors.textPrimary,
                  fontSize: 13, fontWeight: FontWeight.w500,
                  decoration: _checked[i] ? TextDecoration.lineThrough : null,
                  decorationColor: AppColors.textSecondary))),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 22, height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _checked[i] ? AppColors.success : Colors.transparent,
                    border: Border.all(
                      color: _checked[i] ? AppColors.success : AppColors.border,
                      width: 1.5)),
                  child: _checked[i]
                    ? const Icon(Icons.check_rounded, color: Colors.white, size: 13)
                    : null),
              ]))
            );
        }),
      ]),
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  static const _steps = [
    (Icons.calendar_month_rounded,  "Book a viewing",   "Pick a date and time slot",     AppColors.primary),
    (Icons.qr_code_rounded,         "Receive QR code",  "Sent to your email instantly",  AppColors.accent),
    (Icons.door_front_door_rounded, "Scan & enter",     "Lockbox unlocks for your slot", AppColors.success),
    (Icons.lock_rounded,            "Leave & secure",   "Lockbox auto-locks behind you", Color(0xFF7C4DFF)),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border)),
      child: Column(
        children: List.generate(_steps.length, (i) {
          final (icon, title, sub, color) = _steps[i];
          final isLast = i == _steps.length - 1;
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Column(children: [
              Container(
                width: 40, height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  shape: BoxShape.circle),
                child: Icon(icon, color: color, size: 18)),
              if (!isLast)
                Container(
                  width: 2, height: 28,
                  margin: const EdgeInsets.symmetric(vertical: 2),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        color.withValues(alpha: 0.5),
                        _steps[i + 1].$4.withValues(alpha: 0.5),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter),
                    borderRadius: BorderRadius.circular(1))),
            ]),
            const SizedBox(width: 14),
            Expanded(child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 16, top: 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(sub, style: const TextStyle(
                  color: AppColors.textSecondary, fontSize: 12)),
              ]))),
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Container(
                width: 22, height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: 0.12)),
                child: Center(child: Text("${i + 1}",
                  style: TextStyle(color: color, fontSize: 11,
                    fontWeight: FontWeight.w800))))),
          ]);
        }),
      ),
    );
  }
}