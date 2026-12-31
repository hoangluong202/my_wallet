import '../domain/transaction_review.dart';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '../data/backup_files.dart';
import '../data/backup_repository.dart';
import '../domain/backup_data.dart';

class BackupViewModel extends ChangeNotifier {
  BackupViewModel(this.repo, this.files);
  final BackupRepository repo;
  final BackupFiles files;
  bool busy = false;
  bool hasRecovery = false;
  DateTime? lastSaved;
  BackupData? current;
  String? message;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    busy = true;
    message = null;
    notifyListeners();
    try {
      await action();
    } on FormatException catch (e) {
      message = e.message;
    } catch (_) {
      message = 'Operation failed. Check your file and available storage.';
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> load() => run(() async {
    current = await repo.snapshot();
    lastSaved = await files.lastSaved();
    hasRecovery = await files.hasRecovery();
  });

  Future<void> export({
    Rect? origin,
    Future<bool> Function(List<String> reasons, int revisions)?
    confirmExclusions,
    Future<Map<String, TransactionCorrection>?> Function(
      BackupData,
      List<TransactionIssue>,
    )?
    review,
  }) => run(() async {
    var data = await repo.snapshot();
    if (_disposed) return;
    final problems = data.budgetProblems;
    if (problems.isNotEmpty) {
      data = data.excludingBudgets(problems.keys.toSet());
    }
    final issues = data.transactionIssues;
    if (issues.isNotEmpty) data.validateBeforeReview();
    if (problems.isNotEmpty) {
      if (issues.isEmpty) data.validate();
      if (confirmExclusions == null) {
        throw FormatException('Cannot create backup. ${problems.values.first}');
      }
      if (!await confirmExclusions(
            problems.values.toList(),
            data.excludedRevisions,
          ) ||
          _disposed) {
        return;
      }
    }
    if (issues.isNotEmpty) {
      if (review == null) {
        throw FormatException(
          'Cannot create backup. Check transaction: ${issues.first.description}.',
        );
      }
      final fixes = await review(data, issues);
      if (_disposed || fixes == null) return;
      data = data.correctedCopy(fixes);
    }
    final name =
        'MyWallet_${DateFormat('yyyy-MM-dd_HHmmss').format(data.createdAt.toLocal())}.mywallet';
    final bytes = data.encode();
    if (origin != null) {
      await files.share(name, bytes, origin);
    } else if (await files.save(name, bytes, data.createdAt)) {
      lastSaved = data.createdAt;
      message = problems.isNotEmpty
          ? 'Backup saved without ${problems.length} affected budget(s). Local data is unchanged.'
          : issues.isEmpty
          ? 'Backup saved.'
          : 'Backup saved with corrections. Local data is unchanged.';
    }
  });

  Future<void> restore(
    bool recovery,
    Future<bool> Function(BackupData) confirm,
    VoidCallback done,
  ) => run(() async {
    final bytes = recovery ? await files.recovery() : await files.pick();
    if (bytes == null || _disposed) return;
    final incoming = repo.preview(bytes);
    current = await repo.snapshot();
    if (_disposed || !await confirm(incoming) || _disposed) return;
    await repo.restore(bytes, files.saveRecovery);
    if (!_disposed) done();
  });
}
