import 'package:flutter/material.dart';
import '../../core/date_math.dart';
import '../../core/holiday_packs.dart';
import '../../data/chrono_repository.dart';
import '../../theme/chrono_themes.dart';

class PlannerAndStudioView extends StatefulWidget {
  const PlannerAndStudioView({
    super.key,
    required this.selectedDate,
    required this.themeId,
    required this.fontScale,
    required this.weekendDays,
    required this.firstDayOfWeek,
    required this.repository,
    required this.onChangeTheme,
    required this.onChangeFontScale,
    required this.onChangeWeekendDays,
    required this.onChangeFirstDay,
    required this.onRepositoryUpdated,
  });

  final CivilDate selectedDate;
  final ChronoThemeId themeId;
  final double fontScale;
  final Set<int> weekendDays;
  final int firstDayOfWeek;
  final ChronoRepository repository;
  final ValueChanged<ChronoThemeId> onChangeTheme;
  final ValueChanged<double> onChangeFontScale;
  final ValueChanged<Set<int>> onChangeWeekendDays;
  final ValueChanged<int> onChangeFirstDay;
  final VoidCallback onRepositoryUpdated;

  @override
  State<PlannerAndStudioView> createState() => _PlannerAndStudioViewState();
}

class _PlannerAndStudioViewState extends State<PlannerAndStudioView> {
  int _utcHour = 14;
  String _exportPreview = '';
  final _icsImportCtrl = TextEditingController();
  String _statusMsg = '';

  @override
  void dispose() {
    _icsImportCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Multi-Timezone World Planner (${widget.selectedDate.toIso()} @ ${_utcHour.toString().padLeft(2, '0')}:00 UTC)',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  Slider(
                    value: _utcHour.toDouble(),
                    min: 0,
                    max: 23,
                    divisions: 23,
                    label: '$_utcHour:00 UTC',
                    onChanged: (v) => setState(() => _utcHour = v.round()),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: ChronoMath.supportedZones.map((z) {
                      final offsetMin = ChronoMath.zoneOffsetMinutesForDate(z, widget.selectedDate);
                      final totalMin = _utcHour * 60 + offsetMin;
                      final localHr = ((totalMin ~/ 60) % 24 + 24) % 24;
                      final localMin = (totalMin % 60 + 60) % 60;
                      final dayShift = totalMin < 0 ? ' (-1d)' : (totalMin >= 1440 ? ' (+1d)' : '');
                      return Chip(
                        label: Text(
                          '${z.label}: ${localHr.toString().padLeft(2, '0')}:${localMin.toString().padLeft(2, '0')}$dayShift',
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text('8 Curated Themes & Layout Studio', style: TextStyle(fontWeight: FontWeight.bold)),
                      Chip(label: Text('Storage: ${widget.repository.storage.backendLabel}')),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: ChronoThemes.catalog.map((t) {
                      return ChoiceChip(
                        selected: widget.themeId == t.id,
                        label: Text(t.name),
                        onSelected: (_) => widget.onChangeTheme(t.id),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Text('Font Scale: '),
                      Expanded(
                        child: Slider(
                          value: widget.fontScale,
                          min: 0.85,
                          max: 1.25,
                          divisions: 8,
                          onChanged: widget.onChangeFontScale,
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        selected: widget.weekendDays.contains(6) && widget.weekendDays.contains(7),
                        label: const Text('Weekend: Sat–Sun'),
                        onSelected: (_) => widget.onChangeWeekendDays({6, 7}),
                      ),
                      ChoiceChip(
                        selected: widget.weekendDays.contains(5) && widget.weekendDays.contains(6),
                        label: const Text('Weekend: Fri–Sat'),
                        onSelected: (_) => widget.onChangeWeekendDays({5, 6}),
                      ),
                      ChoiceChip(
                        selected: widget.firstDayOfWeek == 1,
                        label: const Text('Start: Monday'),
                        onSelected: (_) => widget.onChangeFirstDay(1),
                      ),
                      ChoiceChip(
                        selected: widget.firstDayOfWeek == 7,
                        label: const Text('Start: Sunday'),
                        onSelected: (_) => widget.onChangeFirstDay(7),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Regional Holiday Packs (${widget.selectedDate.year})',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: ChronoHolidayPacks.catalog.map((pack) {
                      final active = widget.repository.loadEnabledHolidayPacks().contains(pack.id);
                      return FilterChip(
                        selected: active,
                        label: Text('${pack.label} · ${pack.regionName}'),
                        onSelected: (_) {
                          widget.repository.toggleHolidayPack(pack.id);
                          widget.onRepositoryUpdated();
                          setState(() {});
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('RFC 5545 ICS / JSON / CSV Import & Backup', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: () => setState(() => _exportPreview = widget.repository.exportAsIcs()),
                        child: const Text('Export ICS'),
                      ),
                      OutlinedButton(
                        onPressed: () => setState(() => _exportPreview = widget.repository.exportAsJson()),
                        child: const Text('Export JSON'),
                      ),
                      OutlinedButton(
                        onPressed: () => setState(() => _exportPreview = widget.repository.exportAsCsv()),
                        child: const Text('Export CSV'),
                      ),
                    ],
                  ),
                  if (_exportPreview.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SelectableText(_exportPreview, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                  ],
                  const SizedBox(height: 8),
                  TextField(
                    controller: _icsImportCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Paste RFC 5545 VCALENDAR / ICS to Import',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      FilledButton(
                        onPressed: () {
                          final count = widget.repository.importFromIcs(_icsImportCtrl.text);
                          widget.onRepositoryUpdated();
                          setState(() => _statusMsg = 'Imported $count ICS event(s).');
                        },
                        child: const Text('Import ICS'),
                      ),
                      const SizedBox(width: 12),
                      if (_statusMsg.isNotEmpty) Text(_statusMsg),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
