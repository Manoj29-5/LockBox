import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';
import '../theme.dart';
import '../ui_helpers.dart';
import '../notification_service.dart';
import 'bookings_screen.dart';


class BookingCreateScreen extends StatefulWidget {
  const BookingCreateScreen({super.key});
  @override
  State<BookingCreateScreen> createState() => _BookingCreateScreenState();
}


class _BookingCreateScreenState extends State<BookingCreateScreen> {
  DateTime       _selectedDate  = DateTime.now();
  final Set<int> _selectedSlots = {};
  Map<int, bool> _takenSlots    = {};
  bool   _isLoading    = false;
  bool   _isFetching   = true;
  String _errorMessage = "";
  static const int _totalSlots = 29;
  String? _generatedPin;
  String  _failSafeMethod = 'rfid';


  String _slotLabel(int i) {
    final h  = 9 + (i ~/ 2);       final m  = (i % 2) * 30;
    final h2 = 9 + ((i + 1) ~/ 2); final m2 = ((i + 1) % 2) * 30;
    String fmt(int hh, int mm) =>
      "${hh > 12 ? hh - 12 : hh}:${mm.toString().padLeft(2, '0')} ${hh >= 12 ? 'PM' : 'AM'}";
    return "${fmt(h, m)}\n${fmt(h2, m2)}";
  }


  String _slotStartTime(int i) {
    final h = 9 + (i ~/ 2); final m = (i % 2) * 30;
    return DateFormat("yyyy-MM-dd HH:mm:ss").format(DateTime(
      _selectedDate.year, _selectedDate.month, _selectedDate.day, h, m));
  }


  String _slotExpTime(int i) {
    final h = 9 + ((i + 1) ~/ 2); final m = ((i + 1) % 2) * 30;
    return DateFormat("yyyy-MM-dd HH:mm:ss").format(DateTime(
      _selectedDate.year, _selectedDate.month, _selectedDate.day, h, m));
  }


  void _generatePin() {
    _generatedPin = (1000 + math.Random().nextInt(9000)).toString();
  }


  @override
  void initState() {
    super.initState();
    _fetchTakenSlots();
    _generatePin();
  }


  Future<void> _fetchTakenSlots() async {
    setState(() { _isFetching = true; _takenSlots = {}; });
    final dateStr = DateFormat("yyyy-MM-dd").format(_selectedDate);
    final Map<int, bool> taken = {};

    final snap = await FirebaseDatabase.instance.ref("qrcodes").get();
    if (snap.exists && snap.value is Map) {
      (snap.value as Map).forEach((emailKey, pushEntries) {
        if (pushEntries is Map) {
          pushEntries.forEach((pushId, qrData) {
            if (qrData is Map) {
              final st = qrData["starttime"]?.toString() ?? "";
              if (st.startsWith(dateStr)) {
                final dt = DateTime.tryParse(st);
                if (dt != null) {
                  final idx = (dt.hour - 9) * 2 + (dt.minute == 30 ? 1 : 0);
                  if (idx >= 0 && idx < _totalSlots) taken[idx] = true;
                }
              }
            }
          });
        }
      });
    }

    final ps = await FirebaseDatabase.instance.ref("pending_bookings").get();
    if (ps.exists && ps.value is Map) {
      (ps.value as Map).forEach((_, data) {
        if (data is Map) {
          final st     = data["starttime"]?.toString() ?? "";
          final status = data["status"]?.toString() ?? "";
          // Only count pending or processing — ignore failed/done
          if (st.startsWith(dateStr) &&
              (status == "pending" || status == "processing" || status == "done")) {
            final dt = DateTime.tryParse(st);
            if (dt != null) {
              final idx = (dt.hour - 9) * 2 + (dt.minute == 30 ? 1 : 0);
              if (idx >= 0 && idx < _totalSlots) taken[idx] = true;
            }
          }
        }
      });
    }

    setState(() { _takenSlots = taken; _isFetching = false; });
  }


  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
      builder: (context, child) => Theme(
        data: ThemeData.dark().copyWith(
          colorScheme: const ColorScheme.dark(
            primary: AppColors.primary,
            onPrimary: Colors.white,
            surface: AppColors.surface,
            onSurface: AppColors.textPrimary,
          ),
          dialogTheme: const DialogThemeData(
            backgroundColor: AppColors.darkBg),
        ),
        child: child!,
      ),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() { _selectedDate = picked; _selectedSlots.clear(); });
      _fetchTakenSlots();
    }
  }


  Future<void> _submitBooking() async {
    if (_selectedSlots.isEmpty) {
      setState(() => _errorMessage = "Please select at least one slot.");
      return;
    }
    setState(() { _isLoading = true; _errorMessage = ""; });
    final email = FirebaseAuth.instance.currentUser!.email!;
    try {
      for (final i in _selectedSlots) {
        await FirebaseDatabase.instance.ref("pending_bookings").push().set({
          "email":          email,
          "starttime":      _slotStartTime(i),
          "exptime":        _slotExpTime(i),
          "status":         "pending",
          "created_at":     DateTime.now().toIso8601String(),
          "failSafeMethod": _failSafeMethod,
          "pin":            _failSafeMethod == 'pin' ? _generatedPin : "",
        });
        final start = DateTime.tryParse(_slotStartTime(i));
        if (start != null) {
          final id = NotificationService.idFromStartTime(_slotStartTime(i));
          await NotificationService().scheduleSlotReminder(
            id: id,
            slotStart: start,
            dateLabel: DateFormat("MMM d").format(start),
            timeLabel: DateFormat("h:mm a").format(start),
          );
        }
      }
      if (!mounted) return;
      _showSuccessSheet(email);
    } catch (e) {
      setState(() => _errorMessage = "Booking failed: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }


  void _showSuccessSheet(String email) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      isDismissible: false,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(28, 28, 28, 40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 56, height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.success.withValues(alpha: 0.15)),
            child: const Icon(Icons.check_rounded,
              color: AppColors.success, size: 28)),
          const SizedBox(height: 16),
          const Text("Booking Confirmed!",
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(
            "${_selectedSlots.length} slot(s) booked for "
            "${DateFormat('MMMM d, yyyy').format(_selectedDate)}.\n"
            "QR code will be sent to $email",
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary, fontSize: 13, height: 1.5)),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity, height: 50,
            child: ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pushReplacement(context, FadeSlideRoute(
                  page: const BookingsScreen()));
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text("View My Bookings",
                style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w700)),
            ),
          ),
        ]),
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(child: Column(children: [

        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Row(children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                width: 40, height: 40,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border)),
                child: const Icon(Icons.arrow_back_rounded,
                  color: AppColors.textPrimary, size: 20)),
            ),
            const SizedBox(width: 16),
            const Expanded(child: Text("Book a Slot",
              style: TextStyle(
                fontSize: 20, fontWeight: FontWeight.w800,
                color: AppColors.textPrimary))),
          ]),
        ),

        const SizedBox(height: 20),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: GestureDetector(
            onTap: _pickDate,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border)),
              child: Row(children: [
                Container(
                  width: 36, height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.calendar_month_rounded,
                    color: AppColors.primary, size: 18)),
                const SizedBox(width: 12),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text("Selected date",
                    style: TextStyle(
                      color: AppColors.textSecondary, fontSize: 11)),
                  const SizedBox(height: 2),
                  Text(DateFormat("EEEE, MMMM d, yyyy").format(_selectedDate),
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700, fontSize: 14)),
                ])),
                const Icon(Icons.edit_calendar_rounded,
                  color: AppColors.textSecondary, size: 18),
              ]),
            ),
          ),
        ),

        const SizedBox(height: 16),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text("Backup access method",
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: _FailSafeOption(
                icon: Icons.credit_card_rounded,
                title: "RFID Card",
                subtitle: "Tap to unlock",
                selected: _failSafeMethod == 'rfid',
                onTap: () => setState(() => _failSafeMethod = 'rfid'),
              )),
              const SizedBox(width: 10),
              Expanded(child: _FailSafeOption(
                icon: Icons.pin_outlined,
                title: "PIN Code",
                subtitle: "4-digit",
                selected: _failSafeMethod == 'pin',
                selectedColor: AppColors.warning,
                onTap: () => setState(() => _failSafeMethod = 'pin'),
              )),
            ]),
          ]),
        ),

        const SizedBox(height: 16),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(children: [
            Text("Select time slots",
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12, fontWeight: FontWeight.w600)),
            const Spacer(),
            _dot(AppColors.primary,       "Selected"),
            const SizedBox(width: 12),
            _dot(AppColors.surface2,      "Available"),
            const SizedBox(width: 12),
            _dot(const Color(0xFF2A0F0F), "Taken"),
          ]),
        ),
        const SizedBox(height: 8),

        Expanded(
          child: _isFetching
            ? const Center(child: CircularProgressIndicator(
                color: AppColors.accent, strokeWidth: 2))
            : GridView.builder(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3, mainAxisSpacing: 8,
                  crossAxisSpacing: 8, childAspectRatio: 1.7,
                ),
                itemCount: _totalSlots,
                itemBuilder: (context, i) {
                  final isTaken    = _takenSlots[i] == true;
                  final isSelected = _selectedSlots.contains(i);
                  return GestureDetector(
                    onTap: isTaken ? null : () => setState(() =>
                        isSelected
                          ? _selectedSlots.remove(i)
                          : _selectedSlots.add(i)),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      decoration: BoxDecoration(
                        color: isTaken
                          ? const Color(0xFF1C0A0A)
                          : isSelected
                            ? AppColors.primary
                            : AppColors.surface2,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                            ? AppColors.primary
                            : isTaken
                              ? const Color(0xFF4A1A1A)
                              : AppColors.border,
                          width: 1),
                        boxShadow: isSelected ? [BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.3),
                          blurRadius: 8, offset: const Offset(0, 3))] : [],
                      ),
                      child: Center(child: Text(_slotLabel(i),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10, fontWeight: FontWeight.w600,
                          height: 1.4,
                          color: isSelected
                            ? Colors.white
                            : isTaken
                              ? const Color(0xFF6B2020)
                              : AppColors.textSecondary))),
                    ),
                  );
                },
              ),
        ),

        Container(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: const Border(
              top: BorderSide(color: AppColors.border, width: 0.5)),
          ),
          child: SafeArea(
            top: false,
            child: Column(children: [
              if (_errorMessage.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.error.withValues(alpha: 0.3))),
                    child: Row(children: [
                      const Icon(Icons.error_outline_rounded,
                        color: AppColors.error, size: 14),
                      const SizedBox(width: 8),
                      Expanded(child: Text(_errorMessage,
                        style: const TextStyle(
                          color: AppColors.error, fontSize: 12))),
                    ]),
                  ),
                ),
              SizedBox(
                width: double.infinity, height: 52,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: _selectedSlots.isEmpty ? null
                      : const LinearGradient(
                          colors: [AppColors.primary, Color(0xFF1E88E5)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight),
                    color: _selectedSlots.isEmpty ? AppColors.border : null,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: _selectedSlots.isEmpty ? [] : [BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.3),
                      blurRadius: 12, offset: const Offset(0, 4))],
                  ),
                  child: ElevatedButton(
                    onPressed: _isLoading || _selectedSlots.isEmpty
                      ? null : _submitBooking,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      foregroundColor: Colors.white,
                      disabledForegroundColor:
                        AppColors.textSecondary.withValues(alpha: 0.6),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    ),
                    child: _isLoading
                      ? const SizedBox(width: 22, height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2.5))
                      : Text(
                          _selectedSlots.isEmpty
                            ? "Select slots above"
                            : "Confirm ${_selectedSlots.length} Slot${_selectedSlots.length == 1 ? '' : 's'}",
                          style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700,
                            letterSpacing: 0.3)),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ])),
    );
  }


  Widget _dot(Color color, String label) => Row(children: [
    Container(width: 8, height: 8,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: AppColors.border, width: 0.5))),
    const SizedBox(width: 4),
    Text(label, style: const TextStyle(
      fontSize: 10, color: AppColors.textSecondary)),
  ]);
}


class _FailSafeOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final Color selectedColor;
  final VoidCallback onTap;
  const _FailSafeOption({
    required this.icon, required this.title, required this.subtitle,
    required this.selected, required this.onTap,
    this.selectedColor = AppColors.primary,
  });


  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
        decoration: BoxDecoration(
          color: selected
            ? selectedColor.withValues(alpha: 0.1)
            : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? selectedColor : AppColors.border,
            width: selected ? 1.5 : 1),
        ),
        child: Row(children: [
          Icon(icon,
            color: selected ? selectedColor : AppColors.textSecondary,
            size: 20),
          const SizedBox(width: 10),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
              style: TextStyle(
                color: selected ? selectedColor : AppColors.textPrimary,
                fontSize: 13, fontWeight: FontWeight.w700)),
            Text(subtitle,
              style: TextStyle(
                color: AppColors.textSecondary, fontSize: 11)),
          ])),
          if (selected)
            Icon(Icons.check_circle_rounded,
              color: selectedColor, size: 16),
        ]),
      ),
    );
  }
}