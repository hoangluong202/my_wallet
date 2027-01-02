import 'transaction_review_dialog.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/di/injector.dart';
import '../../../core/router/app_router.dart';
import '../domain/backup_data.dart';
import 'backup_viewmodel.dart';

class BackupPage extends StatefulWidget {
  const BackupPage({super.key});
  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  late final vm = getIt<BackupViewModel>()..load();
  String date(DateTime value) =>
      DateFormat('dd MMM yyyy • HH:mm').format(value.toLocal());

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<bool> confirm(BackupData incoming) async {
    final current = vm.current!.counts;
    final counts = incoming.counts;
    return await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: const Text('Restore preview'),
            scrollable: true,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(date(incoming.createdAt)),
                const SizedBox(height: 16),
                Table(
                  columnWidths: const {
                    0: FlexColumnWidth(2),
                    1: IntrinsicColumnWidth(),
                    2: IntrinsicColumnWidth(),
                  },
                  children: [
                    for (final key in ['', ...counts.keys])
                      TableRow(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Text(key),
                          ),
                          Text(
                            key.isEmpty ? 'Current' : '${current[key]}',
                            textAlign: TextAlign.end,
                          ),
                          Padding(
                            padding: const EdgeInsets.only(left: 12),
                            child: Text(
                              key.isEmpty ? 'File' : '${counts[key]}',
                              textAlign: TextAlign.end,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'This will replace all financial data on this device. A local recovery copy will replace any previous recovery copy. Only restore files you trust.',
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(dialog).colorScheme.error,
                ),
                onPressed: () => Navigator.pop(dialog, true),
                child: const Text('Replace all'),
              ),
            ],
          ),
        ) ??
        false;
  }

  void exportBackup([Rect? origin]) {
    vm.export(
      origin: origin,
      confirmExclusions: (reasons, revisions) async {
        if (!mounted) return false;
        final counts = <String, int>{};
        for (final reason in reasons) {
          counts[reason] = (counts[reason] ?? 0) + 1;
        }
        return await showDialog<bool>(
              context: context,
              builder: (dialog) => AlertDialog(
                scrollable: true,
                title: const Text('Export without affected budgets?'),
                content: Text(
                  [
                    'This file will omit ${reasons.length} budget(s) and $revisions revision(s).',
                    for (final e in counts.entries) '${e.key}: ${e.value}',
                    'These records cannot be restored from this file. Local data stays unchanged.',
                  ].join('\n\n'),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialog, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: const Text('Continue without them'),
                  ),
                ],
              ),
            ) ??
            false;
      },
      review: (data, issues) => reviewTransactions(context, data, issues),
    );
  }

  void restored() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Data restored.')));
    Navigator.pushNamedAndRemoveUntil(context, AppRouter.main, (_) => false);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: vm,
    builder: (context, _) {
      final theme = Theme.of(context);
      return PopScope(
        canPop: !vm.busy,
        child: Scaffold(
          backgroundColor: theme.colorScheme.surfaceContainerLow,
          appBar: AppBar(title: const Text('Backup & Restore')),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (vm.busy) const LinearProgressIndicator(),
                if (vm.message != null)
                  ListTile(
                    title: Text(vm.message!),
                    trailing: IconButton(
                      tooltip: 'Retry',
                      onPressed: vm.load,
                      icon: const Icon(Icons.refresh),
                    ),
                  ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Last saved backup',
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          vm.lastSaved == null
                              ? 'No backup saved yet'
                              : date(vm.lastSaved!),
                        ),
                        const Divider(height: 28),
                        for (final item
                            in vm.current?.counts.entries ??
                                const <MapEntry<String, int>>[])
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                Expanded(child: Text(item.key)),
                                Text('${item.value}'),
                              ],
                            ),
                          ),
                        const SizedBox(height: 18),
                        if ((vm.current?.excludedRevisions ?? 0) > 0)
                          Text(
                            'Excluded revisions for deleted budgets: ${vm.current!.excludedRevisions}. Your local data is unchanged.',
                          ),
                        const ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.lock_open_outlined),
                          title: Text(
                            'Backups are not encrypted. Anyone with the file can read your financial data. Save or share it only in a secure location.',
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: vm.busy ? null : () => exportBackup(),
                          icon: const Icon(Icons.save_alt),
                          label: const Text('Save backup'),
                        ),
                        Builder(
                          builder: (button) => OutlinedButton.icon(
                            onPressed: vm.busy
                                ? null
                                : () {
                                    final box =
                                        button.findRenderObject()! as RenderBox;
                                    exportBackup(
                                      box.localToGlobal(Offset.zero) & box.size,
                                    );
                                  },
                            icon: const Icon(Icons.share_outlined),
                            label: const Text('Share backup'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  leading: const Icon(Icons.restore),
                  title: const Text('Restore from file'),
                  subtitle: const Text('Preview a .mywallet backup'),
                  trailing: const Icon(Icons.chevron_right),
                  enabled: !vm.busy,
                  onTap: () => vm.restore(false, confirm, restored),
                ),
                if (vm.hasRecovery)
                  ListTile(
                    leading: const Icon(Icons.history),
                    title: const Text('Restore local recovery copy'),
                    subtitle: const Text('Data from before the last restore'),
                    enabled: !vm.busy,
                    onTap: () => vm.restore(true, confirm, restored),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
