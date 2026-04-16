import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';
import '../theme.dart';
import '../ui_helpers.dart';
import '../notification_service.dart';
import 'qr_screen.dart';

class BookingsScreen extends StatefulWidget {
  const BookingsScreen({super.key});
  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen>
    with SingleTickerProviderStateMixin {
  final _db = FirebaseDatabase.instance.ref("qrcodes");
  List<Map<String, dynamic>> _bookings = [];
  bool _isLoading = true;
  late TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    _loadBookings();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  void _loadBookings() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final safeKey = sanitizeEmail(user.email ?? '');

    _db.onValue.listen((event) async {
      final data = event.snapshot.value;
      final List<Map<String, dynamic>> all = [];

      if (data != null && data is Map) {
        data.forEach((userid, qrEntries) {
          if (userid.toString() != safeKey) return;
          if (qrEntries is Map) {
            qrEntries.forEach((pushId, qrData) {
              if (qrData is Map) {
                final entry = Map<String, dynamic>.from(qrData);
                entry["_pushid"] = pushId.toString();
                all.add(entry);
              }
            });
          }
        });
      }

      final pendingSnap = await FirebaseDatabase.instance
          .ref("pending_bookings").get();
      if (pendingSnap.exists && pendingSnap.value is Map) {
        final pending = pendingSnap.value as Map;
        for (final entry in all) {
          final hasMethod = entry["failSafeMethod"] != null &&
                            entry["failSafeMethod"].toString().isNotEmpty;
          if (!hasMethod) {
            final entryEmail = entry["email"]?.toString() ?? "";
            final entryStart = (entry["starttime"]?.toString() ?? "")
                .replaceAll('T', ' ');
            final entryPrefix = entryStart.length >= 16
                ? entryStart.substring(0, 16) : entryStart;
            pending.forEach((_, pData) {
              if (pData is Map) {
                final pEmail = pData["email"]?.toString() ?? "";
                final pStart = (pData["starttime"]?.toString() ?? "")
                    .replaceAll('T', ' ');
                final pPrefix = pStart.length >= 16
                    ? pStart.substring(0, 16) : pStart;
                if (pEmail == entryEmail && pPrefix == entryPrefix) {
                  entry["failSafeMethod"] = pData["failSafeMethod"] ?? "rfid";
                  entry["pin"]            = pData["pin"] ?? "";
                }
              }
            });
          }
        }
      }

      all.sort((a, b) =>
          (b["starttime"] ?? "").compareTo(a["starttime"] ?? ""));
      if (mounted) setState(() { _bookings = all; _isLoading = false; });
    });
  }

  String _getStatus(Map<String, dynamic> b) {
    if (b["used"] == true || b["used"] == 1) return "Used";
    final exp = DateTime.tryParse(b["exptime"]?.toString() ?? "")?.toLocal();
    if (exp != null && exp.isBefore(DateTime.now())) return "Expired";
    return "Active";
  }

  List<Map<String, dynamic>> _filtered(String filter) {
    if (filter == "All") return _bookings;
    return _bookings.where((b) => _getStatus(b) == filter).toList();
  }

  @override
  Widget build(BuildContext context) {
    final active  = _bookings.where((b) => _getStatus(b) == "Active").length;
    final used    = _bookings.where((b) => _getStatus(b) == "Used").length;
    final expired = _bookings.where((b) => _getStatus(b) == "Expired").length;

    return SafeArea(
      child: Column(children: [

        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text("My Bookings",
              style: TextStyle(
                fontSize: 26, fontWeight: FontWeight.w800,
                color: AppColors.textPrimary)),
            const SizedBox(height: 16),
            Row(children: [
              _StatPill(label: "Active",  value: active,
                color: AppColors.success),
              const SizedBox(width: 8),
              _StatPill(label: "Used",    value: used,
                color: AppColors.accent),
              const SizedBox(width: 8),
              _StatPill(label: "Expired", value: expired,
                color: AppColors.textSecondary),
            ]),
            const SizedBox(height: 16),
          ]),
        ),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border)),
            child: TabBar(
              controller: _tabCtrl,
              dividerColor: Colors.transparent,
              indicator: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(10)),
              indicatorSize: TabBarIndicatorSize.tab,
              labelColor: Colors.white,
              unselectedLabelColor: AppColors.textSecondary,
              labelStyle: const TextStyle(
                fontSize: 12, fontWeight: FontWeight.w700),
              tabs: const [
                Tab(text: "All"),
                Tab(text: "Active"),
                Tab(text: "Past"),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        Expanded(child: _isLoading
          ? ListView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              children: List.generate(4, (_) => const BookingCardSkeleton()),
            )
          : TabBarView(
              controller: _tabCtrl,
              children: [
                _BookingList(
                  bookings: _filtered("All"),
                  getStatus: _getStatus),
                _BookingList(
                  bookings: _filtered("Active"),
                  getStatus: _getStatus),
                _BookingList(
                  bookings: _bookings.where((b) =>
                    _getStatus(b) != "Active").toList(),
                  getStatus: _getStatus),
              ],
            ),
        ),
      ]),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  const _StatPill({required this.label, required this.value,
    required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.25))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text("$value",
          style: TextStyle(
            color: color, fontSize: 13,
            fontWeight: FontWeight.w800)),
        const SizedBox(width: 4),
        Text(label,
          style: TextStyle(
            color: color.withValues(alpha: 0.8),
            fontSize: 12, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

class _BookingList extends StatelessWidget {
  final List<Map<String, dynamic>> bookings;
  final String Function(Map<String, dynamic>) getStatus;
  const _BookingList({required this.bookings, required this.getStatus});

  String _fmtTime(String dt) {
    final d = DateTime.tryParse(dt);
    return d != null ? DateFormat("h:mm a").format(d.toLocal()) : dt;
  }

  @override
  Widget build(BuildContext context) {
    if (bookings.isEmpty) {
      return Center(child: Column(
        mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          width: 72, height: 72,
          decoration: BoxDecoration(
            color: AppColors.surface,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.border)),
          child: const Icon(Icons.inbox_rounded,
            color: AppColors.textSecondary, size: 32)),
        const SizedBox(height: 16),
        const Text("No bookings here",
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text("Your bookings will appear here",
          style: TextStyle(
            color: AppColors.textSecondary, fontSize: 13)),
      ]));
    }

    final Map<String, List<Map<String, dynamic>>> grouped = {};
    for (final b in bookings) {
      final start = DateTime.tryParse(b["starttime"]?.toString() ?? "")?.toLocal();
      final key = start != null
        ? DateFormat("MMMM d, yyyy").format(start)
        : "Unknown";
      grouped.putIfAbsent(key, () => []).add(b);
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      itemCount: grouped.length,
      itemBuilder: (context, gi) {
        final dateKey = grouped.keys.elementAt(gi);
        final items   = grouped[dateKey]!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(dateKey.toUpperCase(),
              style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
                letterSpacing: 0.8))),
          ...items.map((b) {
            final status   = getStatus(b);
            final isActive = status == "Active";
            final start    = b["starttime"]?.toString() ?? "";
            final exp      = b["exptime"]?.toString() ?? "";

            Color statusColor = isActive
              ? AppColors.success
              : status == "Used"
                  ? AppColors.accent
                  : AppColors.textSecondary;

            return _SwipeToDeleteCard(
              canDelete: status != "Used",
              pushId: b["_pushid"]?.toString() ?? "",
              email: b["email"]?.toString() ?? "",
              starttime: start,
              child: GestureDetector(
              onTap: isActive ? () => Navigator.push(context,
                FadeSlideRoute(page: QRScreen(
                  codehash:       b["codehash"]?.toString() ?? "",
                  starttime:      start,
                  exptime:        exp,
                  pin:            b["pin"]?.toString() ?? "",
                  failSafeMethod: b["failSafeMethod"]?.toString() ?? "rfid",
                ))) : null,
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isActive
                      ? AppColors.primary.withValues(alpha: 0.35)
                      : AppColors.border),
                ),
                child: Row(children: [
                  Container(
                    width: 44, height: 44,
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12)),
                    child: Icon(
                      isActive
                        ? Icons.qr_code_rounded
                        : Icons.qr_code_2_rounded,
                      color: statusColor, size: 22)),
                  const SizedBox(width: 14),
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text("${_fmtTime(start)}  –  ${_fmtTime(exp)}",
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700, fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(isActive ? "Tap to view QR code" : status,
                      style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12)),
                  ])),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20)),
                    child: Text(status,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 11, fontWeight: FontWeight.w700))),
                  if (isActive) ...[
                    const SizedBox(width: 8),
                    const Icon(Icons.arrow_forward_ios_rounded,
                      color: AppColors.textSecondary, size: 12),
                  ],
                ]),
              ),
            ));
          }),
        ]);
      },
    );
  }
}

class _SwipeToDeleteCard extends StatefulWidget {
  final Widget child;
  final bool canDelete;
  final String pushId;
  final String email;
  final String starttime;
  const _SwipeToDeleteCard({
    required this.child,
    required this.canDelete,
    required this.pushId,
    required this.email,
    required this.starttime,
  });

  @override
  State<_SwipeToDeleteCard> createState() => _SwipeToDeleteCardState();
}

class _SwipeToDeleteCardState extends State<_SwipeToDeleteCard>
    with SingleTickerProviderStateMixin {
  double _dragX = 0;
  static const double _maxDrag = 80;
  late AnimationController _snapCtrl;
  late Animation<double> _snapAnim;
  double _snapFrom = 0;

  @override
  void initState() {
    super.initState();
    _snapCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 200));
    _snapAnim = Tween<double>(begin: 0, end: 0).animate(_snapCtrl)
      ..addListener(() => setState(() => _dragX = _snapAnim.value));
  }

  @override
  void dispose() {
    _snapCtrl.dispose();
    super.dispose();
  }

  void _onHorizontalDragUpdate(DragUpdateDetails d) {
    if (!widget.canDelete) return;
    setState(() {
      _dragX = (_dragX + d.delta.dx).clamp(-_maxDrag, 0);
    });
  }

  void _onHorizontalDragEnd(DragEndDetails d) {
    if (!widget.canDelete) return;
    if (_dragX < -_maxDrag / 2) {
      _snapTo(-_maxDrag);
    } else {
      _snapTo(0);
    }
  }

  void _snapTo(double target) {
    _snapFrom = _dragX;
    _snapAnim = Tween<double>(begin: _snapFrom, end: target)
        .animate(CurvedAnimation(parent: _snapCtrl, curve: Curves.easeOut))
      ..addListener(() => setState(() => _dragX = _snapAnim.value));
    _snapCtrl.forward(from: 0);
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Cancel booking?",
          style: TextStyle(color: AppColors.textPrimary,
            fontWeight: FontWeight.w700)),
        content: const Text(
          "This will permanently remove your booking and QR code.",
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text("Keep it",
              style: TextStyle(color: AppColors.textSecondary))),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Cancel booking",
              style: TextStyle(color: AppColors.error,
                fontWeight: FontWeight.w700))),
        ],
      ),
    );

    if (confirmed != true) {
      _snapTo(0);
      return;
    }

    try {
      final safeKey = sanitizeEmail(widget.email);
      await FirebaseDatabase.instance
          .ref("qrcodes/$safeKey/${widget.pushId}")
          .remove();

      final notifId = NotificationService.idFromStartTime(widget.starttime);
      await NotificationService().cancelReminder(notifId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12)),
          content: const Text("Booking cancelled",
            style: TextStyle(color: Colors.white,
              fontWeight: FontWeight.w600)),
        ));
      }
    } catch (e) {
      _snapTo(0);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12)),
          content: Text("Failed to cancel: $e",
            style: const TextStyle(color: Colors.white)),
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onHorizontalDragUpdate: _onHorizontalDragUpdate,
      onHorizontalDragEnd: _onHorizontalDragEnd,
      child: Stack(children: [

        if (widget.canDelete)
          Positioned(
            right: 0, top: 0, bottom: 10,
            child: GestureDetector(
              onTap: _confirmDelete,
              child: Container(
                width: _maxDrag,
                decoration: BoxDecoration(
                  color: AppColors.error,
                  borderRadius: BorderRadius.circular(16)),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.delete_rounded, color: Colors.white, size: 22),
                  SizedBox(height: 4),
                  Text("Delete", style: TextStyle(
                    color: Colors.white, fontSize: 11,
                    fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
          ),

        Transform.translate(
          offset: Offset(_dragX, 0),
          child: GestureDetector(
            onLongPress: widget.canDelete ? _confirmDelete : null,
            child: widget.child,
          ),
        ),
      ]),
    );
  }
}