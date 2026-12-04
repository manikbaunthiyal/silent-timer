import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const List<String> _weekdayShort = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
const List<String> _weekdayNames = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

String formatDaysMask(int mask) {
  if (mask == 127) return 'Every day';
  if (mask == 31) return 'Weekdays';
  if (mask == 96) return 'Weekends';
  if (mask == 0) return 'No days';
  return [
    for (int i = 0; i < 7; i++)
      if ((mask & (1 << i)) != 0) _weekdayNames[i],
  ].join(', ');
}

String formatMinutesOfDay(BuildContext context, int minutes) {
  return MaterialLocalizations.of(context).formatTimeOfDay(
    TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
  );
}

class ParsedLocation {
  const ParsedLocation({
    this.latitude,
    this.longitude,
    this.label,
    this.isShortMapLink = false,
  });

  final double? latitude;
  final double? longitude;
  final String? label;
  final bool isShortMapLink;

  bool get hasCoordinates => latitude != null && longitude != null;
}

bool _isValidLatLng(double lat, double lng) {
  return lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180;
}

ParsedLocation parseLocationInput(String raw, {String? title}) {
  final text = raw.trim();
  String? label = title?.trim().isNotEmpty == true ? title!.trim() : null;

  if (text.isEmpty) {
    return ParsedLocation(label: label);
  }

  final decoded = Uri.decodeFull(text);

  // Extract explicit pin label from geo:... (Label) or non-numeric ?q=Label.
  final parenLabel = RegExp(r'\(([^()]{2,60})\)').firstMatch(decoded);
  if (label == null && parenLabel != null) {
    final candidate = parenLabel.group(1)!.replaceAll('+', ' ').trim();
    if (!RegExp(r'^-?\d+(?:\.\d+)?[,\s]+-?\d+(?:\.\d+)?$').hasMatch(candidate)) {
      label = candidate;
    }
  }
  if (label == null) {
    final qLabel = RegExp(r'[?&]q=([^&\r\n]{2,60})', caseSensitive: false)
        .firstMatch(decoded);
    if (qLabel != null) {
      final candidate = qLabel.group(1)!.replaceAll('+', ' ').trim();
      if (!RegExp(r'^-?\d+(?:\.\d+)?[,\s]+-?\d+(?:\.\d+)?$')
          .hasMatch(candidate)) {
        label = candidate;
      }
    }
  }

  // Extract human-readable title line from share sheet payload ("Place Name\nhttps://...").
  if (label == null) {
    for (final rawLine in text.split(RegExp(r'[\r\n]+'))) {
      final line = rawLine.trim();
      if (line.isEmpty ||
          line.startsWith('http://') ||
          line.startsWith('https://') ||
          line.startsWith('geo:') ||
          line.toLowerCase() == 'dropped pin' ||
          RegExp(r'^[(-]?\d+(?:\.\d+)?[,\s]+-?\d+(?:\.\d+)?\)?$').hasMatch(line)) {
        continue;
      }
      label = line.length > 60 ? line.substring(0, 60).trim() : line;
      break;
    }
  }

  final patterns = <RegExp>[
    // Exact Google Maps place pin coordinates (!3dLAT!4dLNG) take priority over viewport @lat,lng.
    RegExp(r'!3d(-?\d+(?:\.\d+)?)!4d(-?\d+(?:\.\d+)?)'),
    RegExp(r'@(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)'),
    RegExp(
      r'[?&](?:q|ll|center|sll|destination|origin)=(-?\d+(?:\.\d+)?)[,\s+]+(-?\d+(?:\.\d+)?)',
      caseSensitive: false,
    ),
    RegExp(r'mlat=(-?\d+(?:\.\d+)?)&mlon=(-?\d+(?:\.\d+)?)', caseSensitive: false),
    RegExp(r'#map=\d+/(-?\d+(?:\.\d+)?)/(-?\d+(?:\.\d+)?)', caseSensitive: false),
    RegExp(r'geo:(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)', caseSensitive: false),
    // Bare numeric coordinates require >=3 decimal digits to avoid matching plain street numbers.
    RegExp(r'(?:^|[\s(])(-?\d{1,2}\.\d{3,})[,\s]+(-?\d{1,3}\.\d{3,})(?:$|[\s),])'),
  ];

  for (final pattern in patterns) {
    final match = pattern.firstMatch(decoded);
    if (match == null) continue;
    final lat = double.tryParse(match.group(1) ?? '');
    final lng = double.tryParse(match.group(2) ?? '');
    if (lat != null && lng != null && _isValidLatLng(lat, lng)) {
      return ParsedLocation(latitude: lat, longitude: lng, label: label);
    }
  }

  final isShort = decoded.contains('maps.app.goo.gl') || decoded.contains('goo.gl/maps');
  return ParsedLocation(label: label, isShortMapLink: isShort);
}

Widget _timeWindowRow(
  BuildContext context, {
  required int startMinutes,
  required int endMinutes,
  required VoidCallback onPickStart,
  required VoidCallback onPickEnd,
  required String overnightLabel,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: onPickStart,
              child: Text('Start: ${formatMinutesOfDay(context, startMinutes)}'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton(
              onPressed: onPickEnd,
              child: Text('End: ${formatMinutesOfDay(context, endMinutes)}'),
            ),
          ),
        ],
      ),
      if (endMinutes < startMinutes)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            overnightLabel,
            style: const TextStyle(
              fontSize: 11.5,
              color: _AutomationSheetColors.secondary,
            ),
          ),
        ),
    ],
  );
}

class _AutomationSheetColors {
  const _AutomationSheetColors({
    required this.isDark,
    required this.sheetBg,
    required this.cardBg,
    required this.fieldBg,
    required this.titleColor,
    required this.blue,
    required this.red,
    required this.hairline,
  });

  factory _AutomationSheetColors.of(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    return _AutomationSheetColors(
      isDark: dark,
      sheetBg: dark ? const Color(0xFF1C1C1E) : const Color(0xFFF2F2F7),
      cardBg: dark ? const Color(0xFF2C2C2E) : Colors.white,
      fieldBg: dark ? const Color(0xFF1C1C1E) : const Color(0xFFF2F2F7),
      titleColor: colors.onSurface,
      blue: colors.primary,
      red: colors.error,
      hairline: dark ? const Color(0xFF38383A) : const Color(0xFFC6C6C8),
    );
  }

  final bool isDark;
  final Color sheetBg;
  final Color cardBg;
  final Color fieldBg;
  final Color titleColor;
  final Color blue;
  final Color red;
  final Color hairline;
  static const Color secondary = Color(0xFF8E8E93);
  static const Color orange = Color(0xFFFF9500);
}

Widget _modalHeader({
  required BuildContext context,
  required _AutomationSheetColors palette,
  required String title,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(22, 10, 14, 6),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: _AutomationSheetColors.secondary.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
                color: palette.titleColor,
              ),
            ),
            const Spacer(),
            if (actionLabel != null && onAction != null)
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(foregroundColor: palette.blue),
                child: Text(
                  actionLabel,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            TextButton(
              onPressed: () {
                HapticFeedback.lightImpact();
                Navigator.pop(context);
              },
              style: TextButton.styleFrom(foregroundColor: palette.blue),
              child: const Text(
                'Done',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

Widget _weekdaySelector({
  required _AutomationSheetColors palette,
  required int mask,
  required ValueChanged<int> onChanged,
}) {
  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: List.generate(7, (i) {
      final selected = (mask & (1 << i)) != 0;
      return GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onChanged(mask ^ (1 << i));
        },
        child: Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? palette.blue.withValues(alpha: 0.16)
                : palette.fieldBg,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected
                  ? palette.blue
                  : palette.hairline.withValues(alpha: 0.5),
              width: selected ? 1.1 : 0.6,
            ),
          ),
          child: Text(
            _weekdayShort[i],
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: selected ? palette.blue : palette.titleColor,
            ),
          ),
        ),
      );
    }),
  );
}

Widget _twoOptionRow({
  required _AutomationSheetColors palette,
  required String label,
  required String firstValue,
  required String firstLabel,
  required String secondValue,
  required String secondLabel,
  required String currentValue,
  required ValueChanged<String> onChanged,
}) {
  Widget pill(String value, String text) {
    final selected = currentValue == value;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onChanged(value);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? palette.blue.withValues(alpha: 0.14) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: selected
                ? Border.all(color: palette.blue.withValues(alpha: 0.55), width: 0.8)
                : null,
          ),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? palette.blue : palette.titleColor,
            ),
          ),
        ),
      ),
    );
  }

  return Row(
    children: [
      SizedBox(
        width: 86,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: palette.titleColor,
          ),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: palette.fieldBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              pill(firstValue, firstLabel),
              pill(secondValue, secondLabel),
            ],
          ),
        ),
      ),
    ],
  );
}

class SchedulesSheet extends StatefulWidget {
  const SchedulesSheet({
    super.key,
    required this.channel,
    required this.defaultTargetMode,
    required this.defaultRestoreMode,
  });

  final MethodChannel channel;
  final String defaultTargetMode;
  final String defaultRestoreMode;

  @override
  State<SchedulesSheet> createState() => _SchedulesSheetState();
}

class _SchedulesSheetState extends State<SchedulesSheet> {
  List<Map<String, dynamic>> _rules = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final raw = await widget.channel.invokeMethod<List<dynamic>>('getSchedules');
      if (!mounted) return;
      setState(() {
        _rules = (raw ?? const [])
            .whereType<Map<dynamic, dynamic>>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _persist(List<Map<String, dynamic>> next) async {
    setState(() => _rules = next);
    try {
      await widget.channel.invokeMethod<bool>('saveSchedules', {'schedules': next});
    } catch (_) {}
  }

  Future<void> _addSchedule() async {
    HapticFeedback.lightImpact();
    final created = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ScheduleEditorSheet(
        defaultTargetMode: widget.defaultTargetMode,
        defaultRestoreMode: widget.defaultRestoreMode,
      ),
    );
    if (created != null) {
      HapticFeedback.mediumImpact();
      await _persist([..._rules, created]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = _AutomationSheetColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: palette.sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _modalHeader(
              context: context,
              palette: palette,
              title: 'Schedules',
              actionLabel: '+ Add',
              onAction: _addSchedule,
            ),
            Flexible(
              child: _loading
                  ? const Padding(
                      padding: EdgeInsets.all(32),
                      child: CircularProgressIndicator(),
                    )
                  : _rules.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'No weekly schedules yet.\nTap + Add to silence automatically on set days and hours.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: _AutomationSheetColors.secondary,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 14),
                              TextButton.icon(
                                onPressed: _addSchedule,
                                icon: const Icon(Icons.add_rounded, size: 18),
                                label: const Text('Add Schedule'),
                                style: TextButton.styleFrom(
                                  backgroundColor: palette.blue,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 22),
                          itemCount: _rules.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (_, index) {
                            final rule = _rules[index];
                            final enabled = rule['enabled'] as bool? ?? true;
                            final start = rule['startMinutes'] as int? ?? 540;
                            final end = rule['endMinutes'] as int? ?? 1020;
                            final mask = rule['daysMask'] as int? ?? 127;
                            final mode = (rule['targetMode'] == 'silent')
                                ? 'Silent'
                                : 'Vibrate';
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: palette.cardBg,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          (rule['label'] as String?) ?? 'Schedule',
                                          style: TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w600,
                                            color: palette.titleColor,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${formatMinutesOfDay(context, start)} – ${formatMinutesOfDay(context, end)} · $mode',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: _AutomationSheetColors.secondary,
                                          ),
                                        ),
                                        Text(
                                          formatDaysMask(mask),
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: palette.blue,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Switch.adaptive(
                                    value: enabled,
                                    onChanged: (val) {
                                      HapticFeedback.selectionClick();
                                      final updated = [
                                        for (int i = 0; i < _rules.length; i++)
                                          if (i == index)
                                            {..._rules[i], 'enabled': val}
                                          else
                                            _rules[i],
                                      ];
                                      _persist(updated);
                                    },
                                  ),
                                  IconButton(
                                    tooltip: 'Delete schedule',
                                    icon: Icon(
                                      Icons.delete_outline_rounded,
                                      color: palette.red,
                                      size: 20,
                                    ),
                                    onPressed: () {
                                      HapticFeedback.mediumImpact();
                                      final updated = [..._rules]..removeAt(index);
                                      _persist(updated);
                                    },
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScheduleEditorSheet extends StatefulWidget {
  const _ScheduleEditorSheet({
    required this.defaultTargetMode,
    required this.defaultRestoreMode,
  });

  final String defaultTargetMode;
  final String defaultRestoreMode;

  @override
  State<_ScheduleEditorSheet> createState() => _ScheduleEditorSheetState();
}

class _ScheduleEditorSheetState extends State<_ScheduleEditorSheet> {
  late final TextEditingController _labelController;
  int _daysMask = 31; // Mon-Fri
  int _startMinutes = 9 * 60;
  int _endMinutes = 17 * 60;
  late String _targetMode;
  late String _restoreMode;
  String? _error;

  @override
  void initState() {
    super.initState();
    _labelController = TextEditingController(text: 'Work');
    _targetMode = widget.defaultTargetMode;
    _restoreMode = widget.defaultRestoreMode;
  }

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  Future<void> _pickTime({required bool isStart}) async {
    HapticFeedback.selectionClick();
    final current = isStart ? _startMinutes : _endMinutes;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked == null || !mounted) return;
    setState(() {
      final mins = picked.hour * 60 + picked.minute;
      if (isStart) {
        _startMinutes = mins;
      } else {
        _endMinutes = mins;
      }
      _error = null;
    });
  }

  void _save() {
    if (_daysMask == 0) {
      HapticFeedback.vibrate();
      setState(() => _error = 'Select at least one weekday.');
      return;
    }
    if (_startMinutes == _endMinutes) {
      HapticFeedback.vibrate();
      setState(() => _error = 'Start and end time must be different.');
      return;
    }
    final label = _labelController.text.trim();
    Navigator.pop<Map<String, dynamic>>(context, {
      'id': 'sch_${DateTime.now().millisecondsSinceEpoch}',
      'label': label.isEmpty ? 'Schedule' : label,
      'daysMask': _daysMask,
      'startMinutes': _startMinutes,
      'endMinutes': _endMinutes,
      'targetMode': _targetMode,
      'restoreMode': _restoreMode,
      'enabled': true,
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = _AutomationSheetColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: palette.sheetBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _modalHeader(
                  context: context,
                  palette: palette,
                  title: 'New Schedule',
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.cardBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: palette.fieldBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: TextField(
                          controller: _labelController,
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            hintText: 'Label (e.g. Work, Class, Sleep)',
                          ),
                          style: TextStyle(color: palette.titleColor),
                        ),
                      ),
                      const SizedBox(height: 14),
                      _weekdaySelector(
                        palette: palette,
                        mask: _daysMask,
                        onChanged: (m) => setState(() {
                          _daysMask = m;
                          _error = null;
                        }),
                      ),
                      const SizedBox(height: 14),
                      _timeWindowRow(
                        context,
                        startMinutes: _startMinutes,
                        endMinutes: _endMinutes,
                        onPickStart: () => _pickTime(isStart: true),
                        onPickEnd: () => _pickTime(isStart: false),
                        overnightLabel: 'Overnight schedule (ends the next morning).',
                      ),
                      const SizedBox(height: 14),
                      _twoOptionRow(
                        palette: palette,
                        label: 'Mute Mode',
                        firstValue: 'vibrate',
                        firstLabel: 'Vibrate',
                        secondValue: 'silent',
                        secondLabel: 'Silent',
                        currentValue: _targetMode,
                        onChanged: (v) => setState(() => _targetMode = v),
                      ),
                      const SizedBox(height: 10),
                      _twoOptionRow(
                        palette: palette,
                        label: 'Restore To',
                        firstValue: 'previous',
                        firstLabel: 'Previous',
                        secondValue: 'ring',
                        secondLabel: 'Ring',
                        currentValue: _restoreMode,
                        onChanged: (v) => setState(() => _restoreMode = v),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _error!,
                          style: TextStyle(fontSize: 12.5, color: palette.red),
                        ),
                      ],
                      const SizedBox(height: 14),
                      TextButton(
                        onPressed: _save,
                        style: TextButton.styleFrom(
                          backgroundColor: palette.blue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Save Schedule',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class GeofencesSheet extends StatefulWidget {
  const GeofencesSheet({
    super.key,
    required this.channel,
    required this.defaultTargetMode,
    required this.defaultRestoreMode,
    this.initialSharedLocation,
  });

  final MethodChannel channel;
  final String defaultTargetMode;
  final String defaultRestoreMode;
  final Map<String, dynamic>? initialSharedLocation;

  @override
  State<GeofencesSheet> createState() => _GeofencesSheetState();
}

class _GeofencesSheetState extends State<GeofencesSheet>
    with WidgetsBindingObserver {
  List<Map<String, dynamic>> _places = [];
  bool _loading = true;
  bool _hasLocation = false;
  bool _hasBackgroundLocation = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadPermissions();
    }
  }

  Future<void> _loadPermissions() async {
    try {
      final fg = await widget.channel.invokeMethod<bool>('hasLocationPermission') ?? false;
      final bg = await widget.channel.invokeMethod<bool>('hasBackgroundLocationPermission') ?? false;
      if (mounted) {
        setState(() {
          _hasLocation = fg;
          _hasBackgroundLocation = bg;
        });
      }
    } catch (_) {}
  }

  Future<void> _load() async {
    await _loadPermissions();
    try {
      final raw = await widget.channel.invokeMethod<List<dynamic>>('getGeofences');
      if (!mounted) return;
      setState(() {
        _places = (raw ?? const [])
            .whereType<Map<dynamic, dynamic>>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _loading = false;
      });
      if (widget.initialSharedLocation != null && mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _addPlace(initialSharedLocation: widget.initialSharedLocation);
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _persist(List<Map<String, dynamic>> next) async {
    setState(() => _places = next);
    try {
      await widget.channel.invokeMethod<bool>('saveGeofences', {'geofences': next});
    } catch (_) {}
  }

  Future<void> _requestLocation() async {
    HapticFeedback.lightImpact();
    try {
      final granted = await widget.channel.invokeMethod<bool>('requestLocationPermission') ?? false;
      await _loadPermissions();
      if (!granted && mounted) {
        await widget.channel.invokeMethod<bool>('openAppLocationSettings');
      }
    } catch (_) {}
  }

  Future<void> _requestBackgroundLocation() async {
    HapticFeedback.lightImpact();
    try {
      final granted = await widget.channel.invokeMethod<bool>('requestBackgroundLocationPermission') ?? false;
      await _loadPermissions();
      if (!granted && mounted) {
        await widget.channel.invokeMethod<bool>('openAppLocationSettings');
      }
    } catch (_) {}
  }

  Future<void> _addPlace({Map<String, dynamic>? initialSharedLocation}) async {
    HapticFeedback.lightImpact();
    final created = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _GeofenceEditorSheet(
        channel: widget.channel,
        defaultTargetMode: widget.defaultTargetMode,
        defaultRestoreMode: widget.defaultRestoreMode,
        initialSharedLocation: initialSharedLocation,
      ),
    );
    if (created != null) {
      HapticFeedback.mediumImpact();
      await _persist([..._places, created]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = _AutomationSheetColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: palette.sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _modalHeader(
              context: context,
              palette: palette,
              title: 'Location Places',
              actionLabel: '+ Add',
              onAction: _addPlace,
            ),
            if (!_hasLocation || !_hasBackgroundLocation)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _AutomationSheetColors.orange.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: _AutomationSheetColors.orange,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          !_hasLocation
                              ? 'Allow Location permission to use GPS places.'
                              : 'Allow location "All the time" for arrival/exit auto-mute.',
                          style: TextStyle(fontSize: 12, color: palette.titleColor),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: !_hasLocation
                            ? _requestLocation
                            : _requestBackgroundLocation,
                        style: TextButton.styleFrom(
                          backgroundColor: palette.blue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          minimumSize: Size.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text('Allow', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ),
              ),
            Flexible(
              child: _loading
                  ? const Padding(
                      padding: EdgeInsets.all(32),
                      child: CircularProgressIndicator(),
                    )
                  : _places.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(24, 14, 24, 30),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'No saved places yet.\nSave your office, college, or gym GPS coordinates to mute on arrival and restore on exit.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: _AutomationSheetColors.secondary,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 14),
                              TextButton.icon(
                                onPressed: _addPlace,
                                icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                                label: const Text('Add Place'),
                                style: TextButton.styleFrom(
                                  backgroundColor: palette.blue,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 22),
                          itemCount: _places.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (_, index) {
                            final place = _places[index];
                            final enabled = place['enabled'] as bool? ?? true;
                            final radius = place['radiusMeters'] as int? ?? 200;
                            final mask = place['daysMask'] as int? ?? 127;
                            final startMin = place['startMinutes'] as int? ?? -1;
                            final endMin = place['endMinutes'] as int? ?? -1;
                            final hasWindow =
                                startMin >= 0 && endMin >= 0 && startMin != endMin;
                            final lat = (place['latitude'] as num?)?.toDouble() ?? 0.0;
                            final lng = (place['longitude'] as num?)?.toDouble() ?? 0.0;
                            final mode = place['targetMode'] == 'silent'
                                ? 'Silent'
                                : 'Vibrate';
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: palette.cardBg,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          (place['name'] as String?) ?? 'Place',
                                          style: TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w600,
                                            color: palette.titleColor,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${radius}m radius · $mode · ${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: _AutomationSheetColors.secondary,
                                          ),
                                        ),
                                        Text(
                                          hasWindow
                                              ? '${formatDaysMask(mask)} · ${formatMinutesOfDay(context, startMin)}–${formatMinutesOfDay(context, endMin)}'
                                              : '${formatDaysMask(mask)} · All day',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: palette.blue,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Switch.adaptive(
                                    value: enabled,
                                    onChanged: (val) {
                                      HapticFeedback.selectionClick();
                                      final updated = [
                                        for (int i = 0; i < _places.length; i++)
                                          if (i == index)
                                            {..._places[i], 'enabled': val}
                                          else
                                            _places[i],
                                      ];
                                      _persist(updated);
                                    },
                                  ),
                                  IconButton(
                                    tooltip: 'Delete place',
                                    icon: Icon(
                                      Icons.delete_outline_rounded,
                                      color: palette.red,
                                      size: 20,
                                    ),
                                    onPressed: () {
                                      HapticFeedback.mediumImpact();
                                      final updated = [..._places]..removeAt(index);
                                      _persist(updated);
                                    },
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GeofenceEditorSheet extends StatefulWidget {
  const _GeofenceEditorSheet({
    required this.channel,
    required this.defaultTargetMode,
    required this.defaultRestoreMode,
    this.initialSharedLocation,
  });

  final MethodChannel channel;
  final String defaultTargetMode;
  final String defaultRestoreMode;
  final Map<String, dynamic>? initialSharedLocation;

  @override
  State<_GeofenceEditorSheet> createState() => _GeofenceEditorSheetState();
}

class _GeofenceEditorSheetState extends State<_GeofenceEditorSheet> {
  final _nameController = TextEditingController(text: 'Office');
  final _latController = TextEditingController();
  final _lngController = TextEditingController();
  double _radius = 200;
  int _daysMask = 127;
  bool _useTimeWindow = false;
  int _startMinutes = 9 * 60;
  int _endMinutes = 17 * 60;
  late String _targetMode;
  late String _restoreMode;
  bool _locating = false;
  bool _searching = false;
  List<Map<String, dynamic>> _searchResults = const [];
  String? _statusNote;
  String? _error;

  @override
  void initState() {
    super.initState();
    _targetMode = widget.defaultTargetMode;
    _restoreMode = widget.defaultRestoreMode;
    final shared = widget.initialSharedLocation;
    if (shared != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _applyLocationText(
            (shared['raw'] as String?) ?? '',
            title: shared['title'] as String?,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
  }

  Future<void> _applyLocationText(String raw, {String? title}) async {
    final parsed = parseLocationInput(raw, title: title);
    if (parsed.label != null &&
        (_nameController.text.trim().isEmpty ||
            _nameController.text.trim() == 'Office')) {
      _nameController.text = parsed.label!;
    }
    if (parsed.hasCoordinates) {
      _latController.text = parsed.latitude!.toStringAsFixed(6);
      _lngController.text = parsed.longitude!.toStringAsFixed(6);
      HapticFeedback.mediumImpact();
      setState(() {
        _searchResults = const [];
        _error = null;
        _statusNote = 'Location coordinates applied';
      });
      return;
    }
    if (parsed.isShortMapLink && parsed.label != null && parsed.label!.isNotEmpty) {
      _nameController.text = parsed.label!;
      await _searchPlace(query: parsed.label);
      return;
    }
    setState(() {
      _error = parsed.isShortMapLink
          ? 'Short map links hide coordinates offline. Tap Search or copy pin numbers (e.g. 28.61, 77.20) from Maps.'
          : 'No coordinates found in clipboard. Search by name or copy pin coordinates from Maps.';
      _statusNote = null;
    });
  }

  Future<void> _searchPlace({String? query}) async {
    final q = (query ?? _nameController.text).trim();
    if (q.isEmpty) {
      setState(() => _error = 'Enter a place name or address to search.');
      return;
    }
    HapticFeedback.lightImpact();
    setState(() {
      _searching = true;
      _error = null;
      _statusNote = null;
      _searchResults = const [];
    });
    try {
      final raw = await widget.channel.invokeMethod<List<dynamic>>(
        'searchLocation',
        {'query': q},
      );
      if (!mounted) return;
      final results = (raw ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (results.isEmpty) {
        setState(() {
          _searching = false;
          _error = 'No offline/map matches found. Use Open Maps or Paste coordinates.';
        });
        return;
      }
      if (results.length == 1) {
        _selectSearchResult(results.first);
        setState(() => _searching = false);
      } else {
        setState(() {
          _searching = false;
          _searchResults = results.take(4).toList();
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _searching = false;
          _error = 'Search unavailable offline. Open Maps and paste or share pin coordinates.';
        });
      }
    }
  }

  void _selectSearchResult(Map<String, dynamic> item) {
    final lat = (item['latitude'] as num?)?.toDouble();
    final lng = (item['longitude'] as num?)?.toDouble();
    if (lat == null || lng == null) return;
    final name = (item['name'] as String?)?.trim();
    if (name != null && name.isNotEmpty) {
      _nameController.text = name;
    }
    _latController.text = lat.toStringAsFixed(6);
    _lngController.text = lng.toStringAsFixed(6);
    HapticFeedback.mediumImpact();
    setState(() {
      _searchResults = const [];
      _error = null;
      _statusNote = 'Location found';
    });
  }

  Future<void> _openMaps() async {
    HapticFeedback.lightImpact();
    final lat = double.tryParse(_latController.text.trim());
    final lng = double.tryParse(_lngController.text.trim());
    final query = _nameController.text.trim();
    try {
      final opened = await widget.channel.invokeMethod<bool>('openMapPicker', {
            'query': query == 'Office' ? '' : query,
            'latitude': lat,
            'longitude': lng,
          }) ??
          false;
      if (!mounted) return;
      setState(() {
        if (opened) {
          _statusNote = 'In Maps: Share -> Silent Timer, or copy pin coords and tap Paste.';
          _error = null;
        } else {
          _error = 'No map app found on this device.';
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not open map app.');
      }
    }
  }

  Future<void> _pasteFromClipboard() async {
    HapticFeedback.lightImpact();
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = data?.text ?? '';
    if (text.trim().isEmpty) {
      setState(() => _error = 'Clipboard is empty. Copy coordinates or a map link first.');
      return;
    }
    await _applyLocationText(text);
  }

  Future<void> _pickTime({required bool isStart}) async {
    HapticFeedback.selectionClick();
    final current = isStart ? _startMinutes : _endMinutes;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked == null || !mounted) return;
    setState(() {
      final mins = picked.hour * 60 + picked.minute;
      if (isStart) {
        _startMinutes = mins;
      } else {
        _endMinutes = mins;
      }
      _error = null;
    });
  }

  Future<void> _useCurrentGps() async {
    HapticFeedback.lightImpact();
    setState(() {
      _locating = true;
      _error = null;
      _statusNote = null;
    });
    try {
      var hasPerm =
          await widget.channel.invokeMethod<bool>('hasLocationPermission') ?? false;
      if (!hasPerm) {
        hasPerm = await widget.channel.invokeMethod<bool>('requestLocationPermission') ?? false;
      }
      if (!hasPerm) {
        if (mounted) {
          setState(() {
            _locating = false;
            _error = 'Location permission required to read GPS coordinates.';
          });
        }
        return;
      }

      final result =
          await widget.channel.invokeMethod<Map<dynamic, dynamic>>('getCurrentLocation');
      if (!mounted) return;
      if (result == null) {
        setState(() {
          _locating = false;
          _error = 'Unable to get GPS fix. Check Location toggle or enter coordinates.';
        });
        return;
      }

      final lat = (result['latitude'] as num).toDouble();
      final lng = (result['longitude'] as num).toDouble();
      final acc = (result['accuracy'] as num?)?.round();
      _latController.text = lat.toStringAsFixed(6);
      _lngController.text = lng.toStringAsFixed(6);
      HapticFeedback.mediumImpact();
      setState(() {
        _locating = false;
        _statusNote = acc != null ? 'GPS locked (±${acc}m)' : 'GPS coordinates filled';
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _locating = false;
          _error = 'Location lookup failed.';
        });
      }
    }
  }

  void _save() {
    final lat = double.tryParse(_latController.text.trim());
    final lng = double.tryParse(_lngController.text.trim());
    if (lat == null || lng == null || lat < -90 || lat > 90 || lng < -180 || lng > 180) {
      HapticFeedback.vibrate();
      setState(() => _error = 'Use Search, Maps, Paste, or Current GPS to set coordinates.');
      return;
    }
    if (_daysMask == 0) {
      HapticFeedback.vibrate();
      setState(() => _error = 'Select at least one active day.');
      return;
    }
    if (_useTimeWindow && _startMinutes == _endMinutes) {
      HapticFeedback.vibrate();
      setState(() => _error = 'Start and end time must be different.');
      return;
    }
    final name = _nameController.text.trim();
    Navigator.pop<Map<String, dynamic>>(context, {
      'id': 'geo_${DateTime.now().millisecondsSinceEpoch}',
      'name': name.isEmpty ? 'Place' : name,
      'latitude': lat,
      'longitude': lng,
      'radiusMeters': _radius.round().clamp(150, 500),
      'daysMask': _daysMask,
      'startMinutes': _useTimeWindow ? _startMinutes : -1,
      'endMinutes': _useTimeWindow ? _endMinutes : -1,
      'targetMode': _targetMode,
      'restoreMode': _restoreMode,
      'enabled': true,
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = _AutomationSheetColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: palette.sheetBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _modalHeader(
                  context: context,
                  palette: palette,
                  title: 'New Location Place',
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.cardBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.only(left: 12, right: 4),
                        decoration: BoxDecoration(
                          color: palette.fieldBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _nameController,
                                textInputAction: TextInputAction.search,
                                onSubmitted: (_) => _searchPlace(),
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  hintText: 'Place name or search address',
                                ),
                                style: TextStyle(color: palette.titleColor),
                              ),
                            ),
                            TextButton(
                              onPressed: _searching ? null : () => _searchPlace(),
                              style: TextButton.styleFrom(
                                foregroundColor: palette.blue,
                                minimumSize: Size.zero,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                              ),
                              child: _searching
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Text(
                                      'Search',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                            ),
                          ],
                        ),
                      ),
                      if (_searchResults.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          decoration: BoxDecoration(
                            color: palette.fieldBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (int i = 0; i < _searchResults.length; i++) ...[
                                if (i > 0)
                                  Divider(
                                    height: 0.5,
                                    color: palette.hairline.withValues(alpha: 0.4),
                                  ),
                                InkWell(
                                  onTap: () => _selectSearchResult(_searchResults[i]),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 9,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.place_outlined,
                                          size: 16,
                                          color: palette.blue,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            (_searchResults[i]['address'] as String?) ??
                                                (_searchResults[i]['name'] as String?) ??
                                                '',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: palette.titleColor,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            flex: 4,
                            child: OutlinedButton.icon(
                              onPressed: _locating ? null : _useCurrentGps,
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 10,
                                ),
                              ),
                              icon: _locating
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(Icons.my_location_rounded, size: 15),
                              label: Text(
                                _locating ? 'GPS...' : 'Current GPS',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            flex: 3,
                            child: OutlinedButton.icon(
                              onPressed: _openMaps,
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 10,
                                ),
                              ),
                              icon: const Icon(Icons.map_outlined, size: 15),
                              label: const Text('Maps', style: TextStyle(fontSize: 12)),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            flex: 3,
                            child: OutlinedButton.icon(
                              onPressed: _pasteFromClipboard,
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 10,
                                ),
                              ),
                              icon: const Icon(Icons.content_paste_rounded, size: 15),
                              label: const Text('Paste', style: TextStyle(fontSize: 12)),
                            ),
                          ),
                        ],
                      ),
                      if (_statusNote != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            _statusNote!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF30D158),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: palette.fieldBg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: TextField(
                                key: const ValueKey('geofence_lat_input'),
                                controller: _latController,
                                keyboardType: const TextInputType.numberWithOptions(
                                  signed: true,
                                  decimal: true,
                                ),
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  hintText: 'Latitude',
                                ),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: palette.titleColor,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: palette.fieldBg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: TextField(
                                key: const ValueKey('geofence_lng_input'),
                                controller: _lngController,
                                keyboardType: const TextInputType.numberWithOptions(
                                  signed: true,
                                  decimal: true,
                                ),
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  hintText: 'Longitude',
                                ),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: palette.titleColor,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Text(
                            'Radius: ${_radius.round()}m',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: palette.titleColor,
                            ),
                          ),
                          Expanded(
                            child: Slider(
                              min: 150,
                              max: 500,
                              divisions: 7,
                              value: _radius,
                              onChanged: (v) => setState(() => _radius = v),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      _weekdaySelector(
                        palette: palette,
                        mask: _daysMask,
                        onChanged: (m) => setState(() {
                          _daysMask = m;
                          _error = null;
                        }),
                      ),
                      const SizedBox(height: 12),
                      _twoOptionRow(
                        palette: palette,
                        label: 'Active Hours',
                        firstValue: 'all',
                        firstLabel: 'All Day',
                        secondValue: 'window',
                        secondLabel: 'Time Window',
                        currentValue: _useTimeWindow ? 'window' : 'all',
                        onChanged: (v) => setState(() {
                          _useTimeWindow = v == 'window';
                          _error = null;
                        }),
                      ),
                      if (_useTimeWindow) ...[
                        const SizedBox(height: 10),
                        _timeWindowRow(
                          context,
                          startMinutes: _startMinutes,
                          endMinutes: _endMinutes,
                          onPickStart: () => _pickTime(isStart: true),
                          onPickEnd: () => _pickTime(isStart: false),
                          overnightLabel: 'Overnight hours (ends next morning).',
                        ),
                      ],
                      const SizedBox(height: 14),
                      _twoOptionRow(
                        palette: palette,
                        label: 'Mute Mode',
                        firstValue: 'vibrate',
                        firstLabel: 'Vibrate',
                        secondValue: 'silent',
                        secondLabel: 'Silent',
                        currentValue: _targetMode,
                        onChanged: (v) => setState(() => _targetMode = v),
                      ),
                      const SizedBox(height: 10),
                      _twoOptionRow(
                        palette: palette,
                        label: 'Restore To',
                        firstValue: 'previous',
                        firstLabel: 'Previous',
                        secondValue: 'ring',
                        secondLabel: 'Ring',
                        currentValue: _restoreMode,
                        onChanged: (v) => setState(() => _restoreMode = v),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _error!,
                          style: TextStyle(fontSize: 12.5, color: palette.red),
                        ),
                      ],
                      const SizedBox(height: 14),
                      TextButton(
                        onPressed: _save,
                        style: TextButton.styleFrom(
                          backgroundColor: palette.blue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Save Place',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
