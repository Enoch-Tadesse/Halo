import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../models/time_entry.dart';
import '../theme/app_theme.dart';

/// Result returned from [EditTimestampSheet].
class EditTimestampResult {
  const EditTimestampResult({
    required this.checkedInAt,
    this.checkedOutAt,
    this.deleted = false,
  });

  final DateTime checkedInAt;
  final DateTime? checkedOutAt;
  final bool deleted;
}

/// Dark modal bottom sheet for editing check-in (and optionally check-out) times.
class EditTimestampSheet extends StatefulWidget {
  const EditTimestampSheet({
    super.key,
    required this.entry,
    required this.referenceNow,
    this.allowDelete = false,
  });

  final TimeEntry entry;
  final DateTime referenceNow;
  final bool allowDelete;

  static Future<EditTimestampResult?> show(
    BuildContext context, {
    required TimeEntry entry,
    required DateTime referenceNow,
    bool allowDelete = false,
  }) {
    return showModalBottomSheet<EditTimestampResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => EditTimestampSheet(
        entry: entry,
        referenceNow: referenceNow,
        allowDelete: allowDelete,
      ),
    );
  }

  @override
  State<EditTimestampSheet> createState() => _EditTimestampSheetState();
}

class _EditTimestampSheetState extends State<EditTimestampSheet> {
  late DateTime _checkedInAt;
  DateTime? _checkedOutAt;
  String? _error;

  @override
  void initState() {
    super.initState();
    _checkedInAt = widget.entry.checkedInAt;
    _checkedOutAt = widget.entry.checkedOutAt;
  }

  bool get _isActive => widget.entry.isActive;

  String? _validate(DateTime checkIn, DateTime? checkOut) {
    final now = DateTime.now().isAfter(widget.referenceNow)
        ? DateTime.now()
        : widget.referenceNow;
    if (checkIn.isAfter(now)) {
      return 'Check-in time cannot be in the future.';
    }
    if (checkOut != null) {
      if (checkOut.isAfter(now)) {
        return 'Check-out time cannot be in the future.';
      }
      if (!checkOut.isAfter(checkIn) && checkOut != checkIn) {
        return 'Check-out must be on or after check-in.';
      }
      if (checkOut.isBefore(checkIn)) {
        return 'Check-in time must be before check-out time.';
      }
    }
    return null;
  }

  Future<void> _pickDateTime({required bool isCheckIn}) async {
    final initial = isCheckIn
        ? _checkedInAt
        : (_checkedOutAt ?? DateTime.now());
    final now = DateTime.now();

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (pickedTime == null || !mounted) return;

    final combined = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );

    setState(() {
      if (isCheckIn) {
        _checkedInAt = combined;
      } else {
        _checkedOutAt = combined;
      }
      _error = _validate(_checkedInAt, _checkedOutAt);
    });
  }

  void _nudgeCheckIn(Duration offset) {
    final candidate = _checkedInAt.add(offset);
    setState(() {
      _checkedInAt = candidate;
      _error = _validate(_checkedInAt, _checkedOutAt);
    });
  }

  void _save() {
    final validation = _validate(_checkedInAt, _checkedOutAt);
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    Navigator.of(context).pop(
      EditTimestampResult(
        checkedInAt: _checkedInAt,
        checkedOutAt: _checkedOutAt,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dtFmt = DateFormat('EEE, MMM d • h:mm a');

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _isActive ? 'Edit Check-In Time' : 'Edit Session',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                if (widget.allowDelete && !_isActive)
                  IconButton(
                    tooltip: 'Delete session',
                    onPressed: () {
                      Navigator.of(context).pop(
                        EditTimestampResult(
                          checkedInAt: _checkedInAt,
                          checkedOutAt: _checkedOutAt,
                          deleted: true,
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppTheme.danger,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _TimestampTile(
              label: 'CHECK IN',
              value: dtFmt.format(_checkedInAt),
              onTap: () => _pickDateTime(isCheckIn: true),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _QuickChip(
                  label: '-15m',
                  onTap: () => _nudgeCheckIn(const Duration(minutes: -15)),
                ),
                _QuickChip(
                  label: '-30m',
                  onTap: () => _nudgeCheckIn(const Duration(minutes: -30)),
                ),
                _QuickChip(
                  label: '-1h',
                  onTap: () => _nudgeCheckIn(const Duration(hours: -1)),
                ),
                _QuickChip(
                  label: '+15m',
                  onTap: () => _nudgeCheckIn(const Duration(minutes: 15)),
                ),
              ],
            ),
            if (!_isActive && _checkedOutAt != null) ...[
              const SizedBox(height: 14),
              _TimestampTile(
                label: 'CHECK OUT',
                value: dtFmt.format(_checkedOutAt!),
                onTap: () => _pickDateTime(isCheckIn: false),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.danger,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.accentTeal,
                  foregroundColor: AppTheme.background,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _error == null ? _save : null,
                child: const Text(
                  'Save Changes',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimestampTile extends StatelessWidget {
  const _TimestampTile({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.1,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.edit_calendar_rounded,
              size: 19,
              color: AppTheme.accentTeal,
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      label: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppTheme.textSecondary,
        ),
      ),
      backgroundColor: AppTheme.background,
      side: const BorderSide(color: AppTheme.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      onPressed: onTap,
    );
  }
}
