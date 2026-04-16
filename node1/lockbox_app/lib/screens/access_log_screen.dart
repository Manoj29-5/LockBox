import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';
import '../theme.dart';
import '../ui_helpers.dart';

class AccessLogScreen extends StatefulWidget {
  const AccessLogScreen({super.key});
  @override
  State<AccessLogScreen> createState() => _AccessLogScreenState();
}

class _AccessLogScreenState extends State<AccessLogScreen> {
  List<Map<String, dynamic>> _logs = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  void _loadLogs() {
    FirebaseDatabase.instance.ref("accesslog").onValue.listen((event) {
      final data = event.snapshot.value;
      final List<Map<String, dynamic>> all = [];

      if (data != null && data is Map) {
        data.forEach((key, value) {
          if (value is Map) {
            final entry = Map<String, dynamic>.from(value);
            entry["_key"] = key.toString();
            all.add(entry);
          }
        });
      }

      all.sort((a, b) =>
          (b["timestamp"] ?? "").compareTo(a["timestamp"] ?? ""));

      if (mounted) setState(() { _logs = all; _isLoading = false; });
    });
  }

  String _fmtTimestamp(String? ts) {
    if (ts == null) return "—";
    final d = DateTime.tryParse(ts);
    if (d == null) return ts;
    return DateFormat("MMM d, yyyy  h:mm a").format(d);
  }

  Color _methodColor(String method) {
    switch (method.toUpperCase()) {
      case "QR":   return AppColors.primary;
      case "RFID": return AppColors.accent;
      case "PIN":  return AppColors.warning;
      default:     return AppColors.textSecondary;
    }
  }

  IconData _methodIcon(String method) {
    switch (method.toUpperCase()) {
      case "QR":   return Icons.qr_code_rounded;
      case "RFID": return Icons.credit_card_rounded;
      case "PIN":  return Icons.pin_outlined;
      default:     return Icons.key_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final granted = _logs.where((l) => l["success"] == 1 || l["success"] == true).length;
    final denied  = _logs.length - granted;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(child: Column(children: [

        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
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
            const Expanded(child: Text("Access Log",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800,
                color: AppColors.textPrimary))),
          ]),
        ),

        const SizedBox(height: 16),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(children: [
            _StatCard(label: "Total", value: _logs.length,
              color: AppColors.textSecondary),
            const SizedBox(width: 10),
            _StatCard(label: "Granted", value: granted,
              color: AppColors.success),
            const SizedBox(width: 10),
            _StatCard(label: "Denied", value: denied,
              color: AppColors.error),
          ]),
        ),

        const SizedBox(height: 16),

        Expanded(child: _isLoading
          ? ListView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              children: List.generate(5, (_) => const BookingCardSkeleton()))
          : _logs.isEmpty
            ? Center(child: Column(
                mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(
                  width: 72, height: 72,
                  decoration: BoxDecoration(
                    color: AppColors.surface, shape: BoxShape.circle,
                    border: Border.all(color: AppColors.border)),
                  child: const Icon(Icons.history_rounded,
                    color: AppColors.textSecondary, size: 32)),
                const SizedBox(height: 16),
                const Text("No access events yet",
                  style: TextStyle(color: AppColors.textPrimary,
                    fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text("Events appear here when the lockbox is used",
                  style: TextStyle(color: AppColors.textSecondary,
                    fontSize: 12)),
              ]))
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                itemCount: _logs.length,
                itemBuilder: (context, i) {
                  final log       = _logs[i];
                  final success   = log["success"] == 1 || log["success"] == true;
                  final method    = log["method"]?.toString() ?? "UNKNOWN";
                  final timestamp = log["timestamp"]?.toString();
                  final userId    = log["userid"]?.toString() ?? "Unknown";
                  final color     = _methodColor(method);
                  final statusColor = success ? AppColors.success : AppColors.error;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: success
                          ? AppColors.border
                          : AppColors.error.withValues(alpha: 0.3))),
                    child: Row(children: [
                      Container(
                        width: 44, height: 44,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12)),
                        child: Icon(_methodIcon(method),
                          color: color, size: 20)),
                      const SizedBox(width: 14),
                      Expanded(child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Text(method.toUpperCase(),
                              style: TextStyle(color: color,
                                fontWeight: FontWeight.w800, fontSize: 13)),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10)),
                              child: Text(success ? "Granted" : "Denied",
                                style: TextStyle(color: statusColor,
                                  fontSize: 10, fontWeight: FontWeight.w700))),
                          ]),
                          const SizedBox(height: 3),
                          Text(_fmtTimestamp(timestamp),
                            style: TextStyle(
                              color: AppColors.textSecondary, fontSize: 12)),
                          if (userId != "null" && userId.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text("User: $userId",
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11)),
                          ],
                        ],
                      )),
                      Icon(
                        success ? Icons.check_circle_rounded
                                : Icons.cancel_rounded,
                        color: statusColor, size: 20),
                    ]),
                  );
                }),
        ),
      ])),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  const _StatCard({required this.label, required this.value,
    required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25))),
      child: Column(children: [
        Text("$value",
          style: TextStyle(color: color,
            fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(label,
          style: TextStyle(color: AppColors.textSecondary,
            fontSize: 11, fontWeight: FontWeight.w600)),
      ]),
    ));
  }
}