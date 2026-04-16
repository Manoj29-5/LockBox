import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:intl/intl.dart';
import '../theme.dart';
import '../ui_helpers.dart';

class QRScreen extends StatefulWidget {
  final String codehash;
  final String starttime;
  final String exptime;
  final String pin;
  final String failSafeMethod;

  const QRScreen({
    super.key,
    required this.codehash,
    required this.starttime,
    required this.exptime,
    required this.pin,
    required this.failSafeMethod,
  });

  @override
  State<QRScreen> createState() => _QRScreenState();
}

class _QRScreenState extends State<QRScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _flipCtrl;
  late Animation<double>   _flipAnim;
  bool _showingFailSafe = false;

  Timer? _countdownTimer;
  Duration _remaining = Duration.zero;
  bool _slotStarted = false;

  bool get _hasPin => widget.failSafeMethod == 'pin';

  @override
  void initState() {
    super.initState();
    _flipCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _flipAnim = Tween<double>(begin: 0, end: math.pi)
        .animate(CurvedAnimation(parent: _flipCtrl, curve: Curves.easeInOut));

    _initCountdown();
  }

  void _initCountdown() {
    final start = DateTime.tryParse(widget.starttime);
    final exp   = DateTime.tryParse(widget.exptime);
    if (start == null || exp == null) return;

    final now = DateTime.now();
    _slotStarted = now.isAfter(start);
    final target = _slotStarted ? exp : start;
    _remaining = target.difference(now);
    if (_remaining.isNegative) _remaining = Duration.zero;

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final newNow = DateTime.now();
      final wasStarted = _slotStarted;
      _slotStarted = newNow.isAfter(start);
      final newTarget = _slotStarted ? exp : start;
      final newRemaining = newTarget.difference(newNow);

      setState(() {
        _remaining = newRemaining.isNegative ? Duration.zero : newRemaining;
        if (!wasStarted && _slotStarted) _slotStarted = true;
      });
    });
  }

  @override
  void dispose() {
    _flipCtrl.dispose();
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _toggle() {
    _showingFailSafe ? _flipCtrl.reverse() : _flipCtrl.forward();
    setState(() => _showingFailSafe = !_showingFailSafe);
  }

  String _pad(int n) => n.toString().padLeft(2, '0');

  String get _countdownLabel {
    final h = _remaining.inHours;
    final m = _remaining.inMinutes.remainder(60);
    final s = _remaining.inSeconds.remainder(60);
    if (h > 0) return '${_pad(h)}:${_pad(m)}:${_pad(s)}';
    return '${_pad(m)}:${_pad(s)}';
  }

  Color get _countdownColor {
    if (_remaining.inMinutes < 5)  return AppColors.error;
    if (_remaining.inMinutes < 15) return AppColors.warning;
    return AppColors.success;
  }

  @override
  Widget build(BuildContext context) {
    final start = DateTime.tryParse(widget.starttime);
    final exp   = DateTime.tryParse(widget.exptime);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(children: [
        Positioned(top: 80, left: 0, right: 0,
          child: Center(child: Container(
            width: 280, height: 280,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withValues(alpha: 0.05))))),

        SafeArea(child: Column(children: [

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
              const Expanded(child: Text("Access QR Code",
                style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary))),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppColors.success.withValues(alpha: 0.3))),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  PulsingDot(color: AppColors.success, size: 6),
                  const SizedBox(width: 6),
                  const Text("Active",
                    style: TextStyle(
                      color: AppColors.success,
                      fontSize: 11, fontWeight: FontWeight.w700)),
                ]),
              ),
            ]),
          ),

          if (start != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border)),
                child: Row(children: [
                  const Icon(Icons.access_time_rounded,
                    color: AppColors.accent, size: 18),
                  const SizedBox(width: 10),
                  Text(DateFormat("EEE, MMM d").format(start),
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700, fontSize: 13)),
                  const Spacer(),
                  Text(
                    "${DateFormat('h:mm a').format(start)} – "
                    "${DateFormat('h:mm a').format(exp ?? start)}",
                    style: TextStyle(
                      color: AppColors.textSecondary, fontSize: 12)),
                ]),
              ),
            ),

          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: _countdownColor.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _countdownColor.withValues(alpha: 0.25))),
              child: Row(children: [
                Icon(
                  _slotStarted
                    ? Icons.timer_outlined
                    : Icons.schedule_rounded,
                  color: _countdownColor, size: 20),
                const SizedBox(width: 12),
                Expanded(child: Text(
                  _slotStarted
                    ? "Slot expires in"
                    : "Slot starts in",
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13))),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  ..._countdownLabel.split('').map((ch) {
                    if (ch == ':') {
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Text(":",
                          style: TextStyle(
                            color: _countdownColor.withValues(alpha: 0.6),
                            fontSize: 20, fontWeight: FontWeight.w700)));
                    }
                    return Container(
                      width: 28, height: 36,
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      decoration: BoxDecoration(
                        color: _countdownColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6)),
                      child: Center(child: Text(ch,
                        style: TextStyle(
                          color: _countdownColor,
                          fontSize: 18,
                          fontWeight: FontWeight.w800))));
                  }),
                ]),
              ]),
            ),
          ),

          Expanded(child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 16, 28, 16),
            child: GestureDetector(
              onTap: _toggle,
              child: AnimatedBuilder(
                animation: _flipAnim,
                builder: (context, child) {
                  final showFront = _flipAnim.value < math.pi / 2;
                  final angle = showFront
                      ? _flipAnim.value
                      : _flipAnim.value - math.pi;
                  return Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.001)
                      ..rotateY(angle),
                    child: showFront ? _qrFace() : _failSafeFace(),
                  );
                },
              ),
            ),
          )),

          if (exp != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.timer_outlined,
                    color: AppColors.textSecondary, size: 15),
                  const SizedBox(width: 8),
                  Text("Valid until ${DateFormat('h:mm a').format(exp)}",
                    style: TextStyle(
                      color: AppColors.textSecondary, fontSize: 12)),
                  const SizedBox(width: 12),
                  Container(width: 1, height: 12,
                    color: AppColors.border),
                  const SizedBox(width: 12),
                  const Icon(Icons.touch_app_rounded,
                    color: AppColors.textSecondary, size: 15),
                  const SizedBox(width: 6),
                  Text("Tap card to switch view",
                    style: TextStyle(
                      color: AppColors.textSecondary, fontSize: 12)),
                ]),
              ),
            ),
        ])),
      ]),
    );
  }

  Widget _qrFace() {
  return LayoutBuilder(
    builder: (context, constraints) {
      final qrSize = constraints.maxWidth - 36; 
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.4), width: 1.5),
          boxShadow: [BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.15),
            blurRadius: 32, spreadRadius: 2)],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: QrImageView(
                data: widget.codehash,
                version: QrVersions.auto,
                size: qrSize,
                backgroundColor: Colors.white,
              ),
            ),
          ],
        ),
      );
    },
  );
}

  Widget _failSafeFace() {
    return _hasPin ? _pinFace() : _rfidFace();
  }

  Widget _pinFace() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      decoration: BoxDecoration(
        color: const Color(0xFF1A0F00),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: AppColors.warning.withValues(alpha: 0.5), width: 1.5),
        boxShadow: [BoxShadow(
          color: AppColors.warning.withValues(alpha: 0.1),
          blurRadius: 32, spreadRadius: 2)],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
        Container(
          width: 52, height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.warning.withValues(alpha: 0.15)),
          child: Icon(Icons.lock_rounded,
            size: 24, color: AppColors.warning)),
        const SizedBox(height: 12),
        Text("Backup PIN",
          style: TextStyle(
            fontSize: 16, fontWeight: FontWeight.w800,
            color: AppColors.warning)),
        const SizedBox(height: 4),
        Text("Enter on lockbox keypad after 3 QR fails",
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          textAlign: TextAlign.center),
        const SizedBox(height: 28),
        Row(mainAxisAlignment: MainAxisAlignment.center,
          children: widget.pin.split('').map((d) => Container(
            width: 54, height: 66,
            margin: const EdgeInsets.symmetric(horizontal: 5),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.warning.withValues(alpha: 0.4), width: 1.5)),
            child: Center(child: Text(d,
              style: TextStyle(
                fontSize: 30, fontWeight: FontWeight.w800,
                color: AppColors.warning))),
          )).toList(),
        ),
      ]),
    );
  }

  Widget _rfidFace() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: AppColors.accent.withValues(alpha: 0.4), width: 1.5),
        boxShadow: [BoxShadow(
          color: AppColors.accent.withValues(alpha: 0.1),
          blurRadius: 32, spreadRadius: 2)],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
        Container(
          width: 200, height: 120,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.primary.withValues(alpha: 0.6),
                AppColors.accent.withValues(alpha: 0.6),
              ],
              begin: Alignment.topLeft, end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.15))),
          child: Stack(children: [
            Positioned(left: 20, top: 20,
              child: Container(
                width: 34, height: 26,
                decoration: BoxDecoration(
                  color: Colors.amber.shade300,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: Colors.amber.shade500)),
                child: Center(child: Icon(Icons.grid_view_rounded,
                  size: 14, color: Colors.amber.shade800)))),
            Positioned(right: 18, top: 14,
              child: Icon(Icons.wifi_rounded,
                color: Colors.white.withValues(alpha: 0.6), size: 28)),
            Positioned(bottom: 14, left: 20,
              child: Text("RFID ACCESS",
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.6),
                  fontSize: 10, letterSpacing: 2,
                  fontWeight: FontWeight.w700))),
          ]),
        ),
        const SizedBox(height: 24),
        const Text("Tap RFID Card",
          style: TextStyle(
            fontSize: 18, fontWeight: FontWeight.w800,
            color: AppColors.textPrimary)),
        const SizedBox(height: 6),
        Text("Hold your card against the lockbox reader",
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          textAlign: TextAlign.center),
      ]),
    );
  }
}