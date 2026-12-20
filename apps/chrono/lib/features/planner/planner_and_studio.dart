import 'package:flutter/material.dart';
import '../../core/date_math.dart';
import '../../core/holiday_packs.dart';
import '../../data/caldav_adapter.dart';
import '../../data/chrono_file_io.dart';
import '../../data/chrono_repository.dart';
import '../../theme/chrono_surfaces.dart';
import '../../theme/chrono_themes.dart';
import 'timezone_heatmap.dart';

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
    this.calDavTransport,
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
  final CalDavTransport? calDavTransport;

  @override
  State<PlannerAndStudioView> createState() => _PlannerAndStudioViewState();
}

class _PlannerAndStudioViewState extends State<PlannerAndStudioView> {
  int _utcHour = 14;
  String _exportPreview = '';
  final _icsImportCtrl = TextEditingController();
  String _statusMsg = '';
  late bool _calDavEnabled;
  late final TextEditingController _calDavUrlCtrl;
  late final TextEditingController _calDavUserCtrl;
  final _calDavPassCtrl = TextEditingController();
  CalDavSyncStatus _calDavStatus = CalDavSyncStatus.idle;
  String _calDavMessage = 'Opt-in CalDAV disabled.';

  @override
  void initState() {
    super.initState();
    final cfg = widget.repository.loadCalDavConfig();
    _calDavEnabled = cfg.enabled;
    _calDavUrlCtrl = TextEditingController(text: cfg.serverUrl);
    _calDavUserCtrl = TextEditingController(text: cfg.username);
  }

  @override
  void dispose() {
    _icsImportCtrl.dispose();
    _calDavUrlCtrl.dispose();
    _calDavUserCtrl.dispose();
    _calDavPassCtrl.dispose();
    super.dispose();
  }

  void _saveCalDavPrefs() {
    widget.repository.saveCalDavConfig(CalDavConfig(
      enabled: _calDavEnabled,
      serverUrl: _calDavUrlCtrl.text.trim(),
      username: _calDavUserCtrl.text.trim(),
    ));
  }

  Future<void> _exportFile(String ext, String content, String mime) async {
    final res = await ChronoFileService.exportTextFile(
      filename: 'chrono_backup.$ext',
      content: content,
      mimeType: mime,
    );
    if (!mounted) return;
    setState(() => _statusMsg = res.message);
  }

  Future<void> _pickAndImportFile() async {
    final res = await ChronoFileService.importTextFile(filePath: _icsImportCtrl.text.trim());
    if (!mounted) return;
    if (!res.ok || res.content == null) {
      setState(() => _statusMsg = res.message);
      return;
    }
    final raw = res.content!;
    if (raw.trimLeft().startsWith('[')) {
      final restored = widget.repository.restoreFromJsonBackup(raw);
      widget.onRepositoryUpdated();
      setState(() => _statusMsg = 'Restored $restored entry(s) from JSON file.');
    } else {
      final imported = widget.repository.importFromIcs(raw);
      widget.onRepositoryUpdated();
      setState(() => _statusMsg = 'Imported $imported ICS event(s) from file.');
    }
  }

  Future<void> _runCalDavSync() async {
    _saveCalDavPrefs();
    setState(() {
      _calDavStatus = CalDavSyncStatus.connecting;
      _calDavMessage = 'Connecting...';
    });
    final res = await CalDavSyncEngine.sync(
      config: widget.repository.loadCalDavConfig(),
      password: _calDavPassCtrl.text,
      repository: widget.repository,
      transport: widget.calDavTransport ?? createDefaultCalDavTransport(),
    );
    if (!mounted) return;
    if (res.importedCount > 0) {
      widget.onRepositoryUpdated();
    }
    setState(() {
      _calDavStatus = res.status;
      _calDavMessage = res.message;
    });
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
          WorldTimezoneHeatmapCard(
            selectedDate: widget.selectedDate,
            selectedUtcHour: _utcHour,
            onSelectUtcHour: (h) => setState(() => _utcHour = h),
          ),
          const SizedBox(height: 10),
          Builder(builder: (context) {
            final activeSpec = ChronoThemes.byId(widget.themeId);
            final primaryRatio = ChronoThemes.contrastRatio(activeSpec.textPrimary, activeSpec.surface);
            final secondaryRatio = ChronoThemes.contrastRatio(activeSpec.textSecondary, activeSpec.surface);
            return ChronoGlassPanel(
              spec: activeSpec,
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
                      Chip(
                        label: Text(
                          'WCAG AA ${primaryRatio.toStringAsFixed(1)}:1 / ${secondaryRatio.toStringAsFixed(1)}:1',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('${activeSpec.name} — ${activeSpec.tagline}', style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: ChronoThemes.catalog.map((t) {
                      return ChoiceChip(
                        avatar: CircleAvatar(backgroundColor: t.accent, radius: 6),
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
            );
          }),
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
                      const Text(
                        'Background Notifications',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Chip(
                        label: Text(
                          'Permission: ${widget.repository.notifier.permissionState.name}',
                        ),
                      ),
                      Chip(
                        label: Text(
                          'Scheduled: ${widget.repository.notifier.scheduled.length}',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.notifications_active_outlined, size: 16),
                        label: const Text('Request Permission'),
                        onPressed: () async {
                          await widget.repository.notifier.requestPermission();
                          if (mounted) setState(() {});
                        },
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
                    runSpacing: 6,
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
                      FilledButton.tonal(
                        onPressed: () => _exportFile('ics', widget.repository.exportAsIcs(), 'text/calendar'),
                        child: const Text('Save .ICS'),
                      ),
                      FilledButton.tonal(
                        onPressed: () => _exportFile('json', widget.repository.exportAsJson(), 'application/json'),
                        child: const Text('Save .JSON'),
                      ),
                      FilledButton.tonal(
                        onPressed: () => _exportFile('csv', widget.repository.exportAsCsv(), 'text/csv'),
                        child: const Text('Save .CSV'),
                      ),
                    ],
                  ),
                  if (_exportPreview.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SelectableText(_exportPreview, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                  ],
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('ics-import-field'),
                    controller: _icsImportCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Paste ICS/JSON Backup or Native File Path',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilledButton(
                        onPressed: () {
                          final count = widget.repository.importFromIcs(_icsImportCtrl.text);
                          widget.onRepositoryUpdated();
                          setState(() => _statusMsg = 'Imported $count ICS event(s).');
                        },
                        child: const Text('Import ICS'),
                      ),
                      OutlinedButton(
                        onPressed: () {
                          final count = widget.repository.restoreFromJsonBackup(_icsImportCtrl.text);
                          widget.onRepositoryUpdated();
                          setState(() => _statusMsg = 'Restored $count JSON entry(s).');
                        },
                        child: const Text('Restore JSON'),
                      ),
                      OutlinedButton(
                        onPressed: _pickAndImportFile,
                        child: const Text('Load File'),
                      ),
                      if (_statusMsg.isNotEmpty) Text(_statusMsg),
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
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text('Opt-In CalDAV Sync Adapter', style: TextStyle(fontWeight: FontWeight.bold)),
                      Chip(label: Text('Status: ${_calDavStatus.name}')),
                    ],
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Enable CalDAV Sync'),
                    value: _calDavEnabled,
                    onChanged: (v) {
                      setState(() => _calDavEnabled = v);
                      _saveCalDavPrefs();
                    },
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SizedBox(
                        width: 260,
                        child: TextField(
                          key: const Key('caldav-url-field'),
                          controller: _calDavUrlCtrl,
                          decoration: const InputDecoration(
                            isDense: true,
                            labelText: 'CalDAV URL (https://...)',
                            border: OutlineInputBorder(),
                          ),
                          onChanged: (_) => _saveCalDavPrefs(),
                        ),
                      ),
                      SizedBox(
                        width: 170,
                        child: TextField(
                          key: const Key('caldav-user-field'),
                          controller: _calDavUserCtrl,
                          decoration: const InputDecoration(
                            isDense: true,
                            labelText: 'Username',
                            border: OutlineInputBorder(),
                          ),
                          onChanged: (_) => _saveCalDavPrefs(),
                        ),
                      ),
                      SizedBox(
                        width: 170,
                        child: TextField(
                          controller: _calDavPassCtrl,
                          obscureText: true,
                          decoration: const InputDecoration(
                            isDense: true,
                            labelText: 'App Password (session only)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilledButton(
                        key: const Key('caldav-sync-btn'),
                        onPressed: _calDavStatus == CalDavSyncStatus.connecting ? null : _runCalDavSync,
                        child: const Text('Test & Sync CalDAV'),
                      ),
                      Text(_calDavMessage),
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
