import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../auth/data/services/firebase_auth_service.dart';
import '../../data/models/admin_overview.dart';
import '../../data/models/admin_moderation.dart';
import '../../data/services/admin_api_service.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key, this.apiService});
  final AdminApiService? apiService;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late final AdminApiService _api =
      widget.apiService ??
      AdminApiService(ApiClient(authService: FirebaseAuthService()));
  AdminOverview? _overview;
  List<AdminModerationReport> _reports = const [];
  List<AdminAuditEntry> _audit = const [];
  List<AdminAccount> _accounts = const [];
  final _accountSearch = TextEditingController();
  String? _error;
  String? _moderationError;
  String? _accountError;
  bool _loading = true;
  bool _moderationLoading = true;
  bool _accountLoading = false;
  String? _busyReportId;
  String? _busyAuditId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _api.getOverview();
      if (!mounted) return;
      setState(() => _overview = result);
      await _loadModeration();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = AdminApiService.errorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadModeration() async {
    if (!mounted) return;
    setState(() {
      _moderationLoading = true;
      _moderationError = null;
    });
    try {
      final reports = await _api.getOpenReports();
      final audit = await _api.getAuditLog();
      if (!mounted) return;
      setState(() {
        _reports = reports;
        _audit = audit;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _moderationError = AdminApiService.errorMessage(error));
    } finally {
      if (mounted) setState(() => _moderationLoading = false);
    }
  }

  Future<void> _resolveReport(
    AdminModerationReport report,
    String decision,
  ) async {
    setState(() => _busyReportId = report.reportId);
    try {
      await _api.resolveReport(report.reportId, decision: decision);
      await _loadModeration();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              decision == 'HIDE'
                  ? 'Content hidden and action recorded.'
                  : 'Report dismissed and action recorded.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AdminApiService.errorMessage(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _busyReportId = null);
    }
  }

  Future<void> _restore(AdminAuditEntry entry) async {
    setState(() => _busyAuditId = entry.id);
    try {
      if (entry.targetType == 'USER') {
        await _api.setUserStatus(
          userId: entry.targetId,
          status: 'ACTIVE',
          note: 'Restored from admin audit history',
        );
      } else {
        await _api.setContentVisibility(
          contentType: entry.targetType,
          contentId: entry.targetId,
          status: 'VISIBLE',
        );
      }
      if (!mounted) return;
      await _loadModeration();
      if (entry.targetType == 'USER') await _searchAccounts();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AdminApiService.errorMessage(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _busyAuditId = null);
    }
  }

  Future<String?> _requestNote(String title) => showDialog<String>(
    context: context,
    builder: (_) => _AdminNoteDialog(title: title),
  );

  Future<void> _searchAccounts() async {
    final query = _accountSearch.text.trim();
    if (query.length < 2) {
      setState(() {
        _accountError = 'Enter at least 2 username characters.';
        _accounts = const [];
      });
      return;
    }
    setState(() {
      _accountLoading = true;
      _accountError = null;
    });
    try {
      final accounts = await _api.searchAccounts(query);
      if (mounted) setState(() => _accounts = accounts);
    } catch (error) {
      if (mounted) {
        setState(() => _accountError = AdminApiService.errorMessage(error));
      }
    } finally {
      if (mounted) setState(() => _accountLoading = false);
    }
  }

  Future<void> _changeAccountStatus(AdminAccount account) async {
    final suspend = account.status == 'ACTIVE';
    final note = await _requestNote(
      suspend ? 'Suspend ${account.username}' : 'Restore ${account.username}',
    );
    if (!mounted || note == null) return;
    if (note.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a reason for this action.')),
      );
      return;
    }
    setState(() => _busyAuditId = account.id);
    try {
      await _api.setUserStatus(
        userId: account.id,
        status: suspend ? 'SUSPENDED' : 'ACTIVE',
        note: note,
      );
      if (!mounted) return;
      await _searchAccounts();
      await _loadModeration();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AdminApiService.errorMessage(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _busyAuditId = null);
    }
  }

  @override
  void dispose() {
    _accountSearch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final overview = _overview;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Refresh dashboard',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: _load, child: const Text('Retry')),
                  ],
                ),
              ),
            )
          : overview == null
          ? const Center(child: Text('No dashboard data available.'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Operational totals',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Read-only overview. Access is checked by the server using '
                  'the configured administrator Firebase UID allowlist.',
                ),
                const SizedBox(height: 16),
                _MetricTile(label: 'Users', value: overview.users),
                _MetricTile(
                  label: 'Patient profiles',
                  value: overview.patients,
                ),
                _MetricTile(label: 'Medicines', value: overview.medicines),
                _MetricTile(
                  label: 'Prescriptions',
                  value: overview.prescriptions,
                ),
                _MetricTile(
                  label: 'Dose schedules',
                  value: overview.doseSchedules,
                ),
                _MetricTile(label: 'Dose logs', value: overview.doseLogs),
                _MetricTile(
                  label: 'Active pharmacies',
                  value: overview.activePharmacies,
                ),
                _MetricTile(
                  label: 'Community posts',
                  value: overview.communityPosts,
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Community moderation',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh moderation queue',
                      onPressed: _moderationLoading ? null : _loadModeration,
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
                if (_moderationLoading)
                  const Center(child: CircularProgressIndicator())
                else if (_moderationError != null)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_moderationError!),
                      TextButton(
                        onPressed: _loadModeration,
                        child: const Text('Retry moderation queue'),
                      ),
                    ],
                  )
                else if (_reports.isEmpty)
                  const Card(
                    child: ListTile(
                      leading: Icon(Icons.verified_outlined),
                      title: Text('No open community reports'),
                    ),
                  )
                else
                  for (final report in _reports)
                    _ReportCard(
                      report: report,
                      busy: _busyReportId == report.reportId,
                      onHide: () => _resolveReport(report, 'HIDE'),
                      onDismiss: () => _resolveReport(report, 'DISMISS'),
                    ),
                const SizedBox(height: 16),
                Text(
                  'User account moderation',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _accountSearch,
                        maxLength: 50,
                        decoration: const InputDecoration(
                          labelText: 'Search username',
                          counterText: '',
                        ),
                        onSubmitted: (_) => _searchAccounts(),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Search accounts',
                      onPressed: _accountLoading ? null : _searchAccounts,
                      icon: const Icon(Icons.search),
                    ),
                  ],
                ),
                if (_accountLoading)
                  const Center(child: CircularProgressIndicator())
                else if (_accountError != null)
                  Text(_accountError!)
                else
                  for (final account in _accounts)
                    Card(
                      child: ListTile(
                        title: Text(account.username),
                        subtitle: Text('Account status: ${account.status}'),
                        trailing: OutlinedButton(
                          onPressed: _busyAuditId == account.id
                              ? null
                              : () => _changeAccountStatus(account),
                          child: Text(
                            _busyAuditId == account.id
                                ? 'Saving...'
                                : account.status == 'ACTIVE'
                                ? 'Suspend'
                                : 'Restore',
                          ),
                        ),
                      ),
                    ),
                const SizedBox(height: 16),
                Text(
                  'Recent administrator actions',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (!_moderationLoading && _moderationError == null)
                  if (_audit.isEmpty)
                    const Card(
                      child: ListTile(
                        title: Text('No moderation actions recorded yet.'),
                      ),
                    )
                  else
                    for (final entry in _audit)
                      Card(
                        child: ListTile(
                          title: Text(entry.action.replaceAll('_', ' ')),
                          subtitle: Text(
                            '${entry.targetType} · ${entry.createdAt.toLocal()}'
                            '${entry.reason == null ? '' : '\n${entry.reason}'}',
                          ),
                          isThreeLine: entry.reason != null,
                          trailing: entry.canRestore
                              ? TextButton(
                                  onPressed: _busyAuditId == entry.id
                                      ? null
                                      : () => _restore(entry),
                                  child: Text(
                                    _busyAuditId == entry.id
                                        ? 'Restoring...'
                                        : 'Restore',
                                  ),
                                )
                              : null,
                        ),
                      ),
              ],
            ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.report,
    required this.busy,
    required this.onHide,
    required this.onDismiss,
  });

  final AdminModerationReport report;
  final bool busy;
  final VoidCallback onHide;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${report.contentType} report'
            '${report.contentTitle == null ? '' : ': ${report.contentTitle}'}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (report.authorUsername != null)
            Text('Author: ${report.authorUsername}'),
          const SizedBox(height: 8),
          Text('Reason: ${report.reason}'),
          const SizedBox(height: 8),
          Text(report.content),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: busy ? null : onHide,
                child: Text(busy ? 'Saving...' : 'Hide content'),
              ),
              OutlinedButton(
                onPressed: busy ? null : onDismiss,
                child: const Text('Dismiss report'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _AdminNoteDialog extends StatefulWidget {
  const _AdminNoteDialog({required this.title});

  final String title;

  @override
  State<_AdminNoteDialog> createState() => _AdminNoteDialogState();
}

class _AdminNoteDialogState extends State<_AdminNoteDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _note,
      autofocus: true,
      maxLength: 500,
      maxLines: 3,
      decoration: const InputDecoration(labelText: 'Reason for action'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _note.text),
        child: const Text('Continue'),
      ),
    ],
  );
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: const Icon(Icons.analytics_outlined),
      title: Text(label),
      trailing: Text('$value', style: Theme.of(context).textTheme.titleMedium),
    ),
  );
}
