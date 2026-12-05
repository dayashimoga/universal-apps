import 'package:flutter/material.dart';
import '../../core/date_math.dart';
import '../../core/rrule_engine.dart';
import '../../data/chrono_repository.dart';

class EventEditorResult {
  const EventEditorResult({this.savedEntry, this.deletedId, this.skipDate});

  final ChronoEntry? savedEntry;
  final String? deletedId;
  final CivilDate? skipDate;
}

class EventEditorSheet extends StatefulWidget {
  const EventEditorSheet({
    super.key,
    required this.anchorDate,
    this.existing,
    this.occurrenceDate,
    this.initialHour,
  });

  final CivilDate anchorDate;
  final ChronoEntry? existing;
  final CivilDate? occurrenceDate;
  final int? initialHour;

  static Future<EventEditorResult?> show(
    BuildContext context, {
    required CivilDate anchorDate,
    ChronoEntry? existing,
    CivilDate? occurrenceDate,
    int? initialHour,
  }) {
    return showDialog<EventEditorResult>(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 540),
          child: EventEditorSheet(
            anchorDate: anchorDate,
            existing: existing,
            occurrenceDate: occurrenceDate,
            initialHour: initialHour,
          ),
        ),
      ),
    );
  }

  @override
  State<EventEditorSheet> createState() => _EventEditorSheetState();
}

class _EventEditorSheetState extends State<EventEditorSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _dateCtrl;
  late final TextEditingController _endDateCtrl;
  late final TextEditingController _locationCtrl;
  late final TextEditingController _notesCtrl;

  late EntryKind _kind;
  late String _category;
  late int _startHour;
  late int _startMinute;
  late int _endHour;
  late int _endMinute;
  late bool _allDay;
  int? _reminderMinutes;

  // Visual RRULE builder state
  String _freq = 'NONE';
  int _interval = 1;
  final Set<int> _byDay = {};
  int? _count;
  late List<CivilDate> _exdates;
  late List<CivilDate> _rdates;

  static const _dayCodes = ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _dateCtrl = TextEditingController(text: (e?.date ?? widget.anchorDate).toIso());
    _endDateCtrl = TextEditingController(text: e?.endDate?.toIso() ?? '');
    _locationCtrl = TextEditingController(text: e?.location ?? '');
    _notesCtrl = TextEditingController(text: e?.notes ?? '');

    _kind = e?.kind ?? EntryKind.event;
    _category = e?.category ?? 'work';
    _startHour = e?.hour ?? widget.initialHour ?? 9;
    _startMinute = e?.minute ?? 0;
    _endHour = e?.endHour ?? ((_startHour + 1).clamp(0, 23));
    _endMinute = e?.endMinute ?? 0;
    _allDay = e?.allDay ?? false;
    _reminderMinutes = e?.reminderMinutes;
    _exdates = List<CivilDate>.from(e?.exdates ?? const []);
    _rdates = List<CivilDate>.from(e?.rdates ?? const []);

    final parsedRule = e?.rrule != null ? ChronoRRuleEngine.parseRRule(e!.rrule!) : null;
    if (parsedRule != null) {
      _freq = switch (parsedRule.freq) {
        RRuleFreq.daily => 'DAILY',
        RRuleFreq.weekly => 'WEEKLY',
        RRuleFreq.monthly => 'MONTHLY',
        RRuleFreq.yearly => 'YEARLY',
      };
      _interval = parsedRule.interval;
      _count = parsedRule.count;
      _byDay.addAll(parsedRule.byDay);
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _dateCtrl.dispose();
    _endDateCtrl.dispose();
    _locationCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  String? _buildRRuleString() {
    if (_freq == 'NONE') return null;
    final parts = <String>['FREQ=$_freq'];
    if (_interval > 1) parts.add('INTERVAL=$_interval');
    if (_freq == 'WEEKLY' && _byDay.isNotEmpty) {
      final sorted = _byDay.toList()..sort();
      parts.add('BYDAY=${sorted.map((d) => _dayCodes[d - 1]).join(',')}');
    }
    if (_count != null && _count! > 0) parts.add('COUNT=$_count');
    return parts.join(';');
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null && !widget.existing!.isVirtualHoliday;
    final occDate = widget.occurrenceDate ?? widget.anchorDate;
    final previewRule = _buildRRuleString();

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                isEdit ? 'Edit Item' : 'New Event / Task',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    key: const Key('editor-title-field'),
                    controller: _titleCtrl,
                    decoration: const InputDecoration(labelText: 'Title'),
                  ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: EntryKind.values
                  .map(
                    (k) => ChoiceChip(
                      selected: _kind == k,
                      label: Text(k.name),
                      onSelected: (_) => setState(() => _kind = k),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: ChronoCategories.catalog.map((c) {
                final color = Color(c.colorValue);
                return ChoiceChip(
                  selected: _category == c.id,
                  avatar: CircleAvatar(backgroundColor: color, radius: 6),
                  label: Text(c.label),
                  onSelected: (_) => setState(() => _category = c.id),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _dateCtrl,
                    decoration: const InputDecoration(labelText: 'Start Date (YYYY-MM-DD)', isDense: true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _endDateCtrl,
                    decoration: const InputDecoration(labelText: 'End Date (optional)', isDense: true),
                  ),
                ),
              ],
            ),
            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('All-Day Event'),
              value: _allDay,
              onChanged: (v) => setState(() => _allDay = v),
            ),
            if (!_allDay)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  DropdownButton<int>(
                    value: _startHour,
                    onChanged: (v) => setState(() => _startHour = v ?? _startHour),
                    items: List.generate(
                      24,
                      (h) => DropdownMenuItem(value: h, child: Text('Start ${h.toString().padLeft(2, '0')}h')),
                    ),
                  ),
                  DropdownButton<int>(
                    value: _startMinute,
                    onChanged: (v) => setState(() => _startMinute = v ?? _startMinute),
                    items: [0, 15, 30, 45]
                        .map((m) => DropdownMenuItem(value: m, child: Text(':${m.toString().padLeft(2, '0')}')))
                        .toList(),
                  ),
                  const Text('to'),
                  DropdownButton<int>(
                    value: _endHour,
                    onChanged: (v) => setState(() => _endHour = v ?? _endHour),
                    items: List.generate(
                      24,
                      (h) => DropdownMenuItem(value: h, child: Text('End ${h.toString().padLeft(2, '0')}h')),
                    ),
                  ),
                  DropdownButton<int>(
                    value: _endMinute,
                    onChanged: (v) => setState(() => _endMinute = v ?? _endMinute),
                    items: [0, 15, 30, 45]
                        .map((m) => DropdownMenuItem(value: m, child: Text(':${m.toString().padLeft(2, '0')}')))
                        .toList(),
                  ),
                ],
              ),
            const Divider(),
            Text('Recurrence & Exceptions', style: Theme.of(context).textTheme.labelLarge),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DropdownButton<String>(
                  value: _freq,
                  onChanged: (v) => setState(() => _freq = v ?? 'NONE'),
                  items: const [
                    DropdownMenuItem(value: 'NONE', child: Text('Repeat: One-time')),
                    DropdownMenuItem(value: 'DAILY', child: Text('Repeat: DAILY')),
                    DropdownMenuItem(value: 'WEEKLY', child: Text('Repeat: WEEKLY')),
                    DropdownMenuItem(value: 'MONTHLY', child: Text('Repeat: MONTHLY')),
                    DropdownMenuItem(value: 'YEARLY', child: Text('Repeat: YEARLY')),
                  ],
                ),
                if (_freq != 'NONE') ...[
                  DropdownButton<int>(
                    value: _interval,
                    onChanged: (v) => setState(() => _interval = v ?? 1),
                    items: [1, 2, 3, 4]
                        .map((n) => DropdownMenuItem(value: n, child: Text('Every $n')))
                        .toList(),
                  ),
                  DropdownButton<int?>(
                    value: _count,
                    onChanged: (v) => setState(() => _count = v),
                    items: const [
                      DropdownMenuItem<int?>(value: null, child: Text('Forever')),
                      DropdownMenuItem<int?>(value: 4, child: Text('4x')),
                      DropdownMenuItem<int?>(value: 10, child: Text('10x')),
                      DropdownMenuItem<int?>(value: 12, child: Text('12x')),
                    ],
                  ),
                ],
              ],
            ),
            if (_freq == 'WEEKLY')
              Wrap(
                spacing: 4,
                children: List.generate(7, (idx) {
                  final dow = idx + 1;
                  return FilterChip(
                    selected: _byDay.contains(dow),
                    label: Text(_dayCodes[idx]),
                    onSelected: (sel) => setState(() {
                      if (sel) {
                        _byDay.add(dow);
                      } else {
                        _byDay.remove(dow);
                      }
                    }),
                  );
                }),
              ),
            if (previewRule != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('RRULE:$previewRule', style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
              ),
            if (isEdit && _freq != 'NONE')
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context, EventEditorResult(skipDate: occDate));
                  },
                  icon: const Icon(Icons.event_busy, size: 16),
                  label: Text('Skip ${occDate.toIso()} (EXDATE)'),
                ),
              ),
            if (_exdates.isNotEmpty)
              Wrap(
                spacing: 6,
                children: _exdates
                    .map(
                      (d) => InputChip(
                        label: Text('EX: ${d.toIso()}'),
                        onDeleted: () => setState(() => _exdates.remove(d)),
                      ),
                    )
                    .toList(),
              ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int?>(
              initialValue: _reminderMinutes,
              decoration: const InputDecoration(labelText: 'Reminder', isDense: true),
              onChanged: (v) => setState(() => _reminderMinutes = v),
              items: const [
                DropdownMenuItem<int?>(value: null, child: Text('No reminder')),
                DropdownMenuItem<int?>(value: 0, child: Text('At start time')),
                DropdownMenuItem<int?>(value: 10, child: Text('10 minutes before')),
                DropdownMenuItem<int?>(value: 30, child: Text('30 minutes before')),
                DropdownMenuItem<int?>(value: 60, child: Text('1 hour before')),
                DropdownMenuItem<int?>(value: 1440, child: Text('1 day before')),
              ],
            ),
            TextField(
              controller: _locationCtrl,
              decoration: const InputDecoration(labelText: 'Location (optional)', isDense: true),
            ),
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Notes', isDense: true),
            ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (isEdit)
                TextButton.icon(
                  onPressed: () => Navigator.pop(context, EventEditorResult(deletedId: widget.existing!.id)),
                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                  label: const Text('Delete', style: TextStyle(color: Colors.redAccent)),
                ),
              const Spacer(),
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () {
                  final parsedDate = CivilDate.tryParseIso(_dateCtrl.text) ?? widget.anchorDate;
                  final parsedEnd = CivilDate.tryParseIso(_endDateCtrl.text);
                  final base = widget.existing;
                  final out = ChronoEntry(
                    id: base?.id ?? '',
                    title: _titleCtrl.text.trim().isEmpty ? 'Untitled' : _titleCtrl.text.trim(),
                    date: parsedDate,
                    endDate: parsedEnd,
                    kind: _kind,
                    hour: _startHour,
                    minute: _startMinute,
                    endHour: _endHour,
                    endMinute: _endMinute,
                    allDay: _allDay,
                    category: _category,
                    location: _locationCtrl.text.trim(),
                    reminderMinutes: _reminderMinutes,
                    rrule: previewRule,
                    exdates: List.unmodifiable(_exdates),
                    rdates: List.unmodifiable(_rdates),
                    completed: base?.completed ?? false,
                    notes: _notesCtrl.text,
                  );
                  Navigator.pop(context, EventEditorResult(savedEntry: out));
                },
                child: const Text('Save'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
