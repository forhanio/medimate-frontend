import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../auth/data/services/firebase_auth_service.dart';
import '../../../patients/data/models/patient_model.dart';
import '../../../patients/data/services/patient_api_service.dart';
import '../../data/models/report_outcomes_model.dart';
import '../../data/services/report_export_service.dart';
import '../../data/services/report_api_service.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({
    super.key,
    this.patientService,
    this.reportService,
    this.exportService,
  });
  final PatientApiService? patientService;
  final ReportApiService? reportService;
  final ReportExportService? exportService;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late final ApiClient _client = ApiClient(authService: FirebaseAuthService());
  late final PatientApiService _patientsApi =
      widget.patientService ?? PatientApiService(_client);
  late final ReportApiService _reportsApi =
      widget.reportService ?? ReportApiService(_client);
  late final ReportExportService _exporter =
      widget.exportService ?? ReportExportService();
  List<PatientModel> _patients = const [];
  String? _patientId;
  ReportOutcomesModel? _report;
  bool _busy = true;
  bool _exporting = false;
  String? _error;
  DateTimeRange _range = DateTimeRange(
    start: DateTime.now().subtract(const Duration(days: 29)),
    end: DateTime.now(),
  );

  @override
  void initState() {
    super.initState();
    _loadPatients();
  }

  String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _errorMessage(Object error) {
    if (error is DioException) {
      switch (error.response?.statusCode) {
        case 401:
          return 'Session expired. Sign in again.';
        case 403:
          return 'Email verification required.';
        case 404:
          return 'Patient not found or no longer accessible.';
        case 409:
          return 'Sync your profile on Home first.';
        case 400:
          return 'Invalid report date range.';
        case 503:
          return 'Report service unavailable. Retry.';
      }
    }
    return 'Unable to load report. Please try again.';
  }

  Future<void> _loadPatients() async {
    setState(() {
      _busy = true;
      _error = null;
      _report = null;
    });
    try {
      final patients = await _patientsApi.getPatients();
      if (!mounted) return;
      setState(() {
        _patients = patients;
        if (!patients.any((p) => p.id == _patientId)) {
          _patientId = patients.isEmpty ? null : patients.first.id;
        }
      });
      if (_patientId != null) {
        await _loadReport();
      }
    } catch (error) {
      if (mounted) setState(() => _error = _errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadReport() async {
    final id = _patientId;
    if (id == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _report = null;
    });
    try {
      final result = await _reportsApi.getOutcomes(
        patientId: id,
        from: _ymd(_range.start),
        to: _ymd(_range.end),
      );
      if (mounted && _patientId == id) setState(() => _report = result);
    } catch (error) {
      if (mounted && _patientId == id) {
        setState(() => _error = _errorMessage(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _selectRange() async {
    final now = DateTime.now();
    final chosen = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now,
      initialDateRange: _range,
      helpText: 'Recorded outcomes date range (max 366 days)',
    );
    if (chosen == null || !mounted) return;
    if (chosen.end.difference(chosen.start).inDays > 365) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maximum report range is 366 days.')),
      );
      return;
    }
    setState(() => _range = chosen);
    await _loadReport();
  }

  Future<void> _exportReport() async {
    final report = _report;
    if (report == null || _busy || _exporting) return;
    await _saveExport(() => _exporter.save(report));
  }

  Future<void> _exportCrystal() async {
    final patientId = _patientId;
    if (patientId == null || _busy || _exporting) return;
    final selected = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDate: _range.end,
      helpText: 'Choose a date in the export month',
    );
    if (selected == null || !mounted || _patientId != patientId) return;
    await _saveExport(() async {
      final range = ReportExportService.crystalMonthRange(selected);
      final report = await _reportsApi.getOutcomes(
        patientId: patientId,
        from: range.from,
        to: range.to,
      );
      if (!mounted) return false;
      if (report.patientId != patientId) {
        throw const FormatException('Unexpected patient in report.');
      }
      return _exporter.saveCrystal(report, selected);
    });
  }

  Future<void> _saveExport(Future<bool> Function() save) async {
    setState(() => _exporting = true);
    try {
      final saved = await save();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saved ? 'Report exported.' : 'Report export was cancelled.',
          ),
        ),
      );
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is DioException
                ? _errorMessage(error)
                : 'Unable to export report. Please retry.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Medication Reports'),
        actions: [
          IconButton(
            tooltip: 'Export report as CSV',
            onPressed: _busy || _exporting || _report == null
                ? null
                : _exportReport,
            icon: const Icon(Icons.download_outlined),
          ),
          IconButton(
            tooltip: 'Refresh Reports',
            onPressed: _busy || _exporting ? null : _loadPatients,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Recorded Dose Outcomes',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Counts include only recorded TAKEN, MISSED and SKIPPED results. Unrecorded scheduled doses are not counted. This is not an adherence percentage.',
          ),
          const SizedBox(height: 18),
          if (_patients.isNotEmpty)
            DropdownButtonFormField<String>(
              key: ValueKey(_patientId),
              initialValue: _patientId,
              decoration: const InputDecoration(
                labelText: 'Patient',
                border: OutlineInputBorder(),
              ),
              items: _patients
                  .map(
                    (p) => DropdownMenuItem(
                      value: p.id,
                      child: Text(p.displayName),
                    ),
                  )
                  .toList(),
              onChanged: _busy || _exporting
                  ? null
                  : (value) {
                      if (value == null) return;
                      setState(() => _patientId = value);
                      _loadReport();
                    },
            ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy || _exporting || _patients.isEmpty
                ? null
                : _selectRange,
            icon: const Icon(Icons.date_range_outlined),
            label: Text('${_ymd(_range.start)}  →  ${_ymd(_range.end)}'),
          ),
          if (_patientId != null)
            OutlinedButton.icon(
              onPressed: _busy || _exporting ? null : _exportCrystal,
              icon: const Icon(Icons.file_download_outlined),
              label: const Text('Export monthly Crystal XML'),
            ),
          const SizedBox(height: 20),
          if (_busy) const Center(child: CircularProgressIndicator()),
          if (!_busy && _error != null) ...[
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            Center(
              child: FilledButton(
                onPressed: _loadPatients,
                child: const Text('Retry'),
              ),
            ),
          ],
          if (!_busy && _error == null && _patients.isEmpty)
            const Center(
              child: Text(
                'No patient profiles yet. Add a patient in My Patients first.',
              ),
            ),
          if (!_busy && _error == null && report != null) ...[
            Text(
              '${report.patientName} · ${report.from} to ${report.to}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _StatCard(
                  label: 'TAKEN',
                  count: report.taken,
                  icon: Icons.check_circle_outline,
                ),
                _StatCard(
                  label: 'MISSED',
                  count: report.missed,
                  icon: Icons.remove_circle_outline,
                ),
                _StatCard(
                  label: 'SKIPPED',
                  count: report.skipped,
                  icon: Icons.skip_next_outlined,
                ),
                _StatCard(
                  label: 'TOTAL RECORDED',
                  count: report.totalRecorded,
                  icon: Icons.list_alt_outlined,
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (report.totalRecorded == 0)
              const Text('No recorded dose outcomes in this date range.'),
            if (report.daily.isNotEmpty) ...[
              Text(
                'Daily Outcomes Chart',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              _DailyOutcomeChart(days: report.daily),
              const SizedBox(height: 18),
              Text(
                'Daily Breakdown',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              ...report.daily.map(
                (day) => Card(
                  child: ListTile(
                    title: Text(day.day),
                    subtitle: Text(
                      'Taken: ${day.taken}   Missed: ${day.missed}   Skipped: ${day.skipped}',
                    ),
                    trailing: Text('${day.total}'),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _DailyOutcomeChart extends StatelessWidget {
  const _DailyOutcomeChart({required this.days});
  final List<ReportDay> days;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final day in days)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                SizedBox(width: 92, child: Text(day.day)),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox(
                      height: 14,
                      child: Row(
                        children: [
                          if (day.taken > 0)
                            Expanded(
                              flex: day.taken,
                              child: ColoredBox(color: colors.primary),
                            ),
                          if (day.missed > 0)
                            Expanded(
                              flex: day.missed,
                              child: ColoredBox(color: colors.error),
                            ),
                          if (day.skipped > 0)
                            Expanded(
                              flex: day.skipped,
                              child: ColoredBox(color: colors.tertiary),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 36,
                  child: Text('${day.total}', textAlign: TextAlign.end),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          children: [
            _ChartLegend(color: colors.primary, label: 'Taken'),
            _ChartLegend(color: colors.error, label: 'Missed'),
            _ChartLegend(color: colors.tertiary, label: 'Skipped'),
          ],
        ),
      ],
    );
  }
}

class _ChartLegend extends StatelessWidget {
  const _ChartLegend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(width: 10, height: 10, color: color),
      const SizedBox(width: 4),
      Text(label),
    ],
  );
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.count,
    required this.icon,
  });
  final String label;
  final int count;
  final IconData icon;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 155,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon),
            const SizedBox(height: 8),
            Text('$count', style: Theme.of(context).textTheme.headlineMedium),
            Text(label, style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
      ),
    ),
  );
}
