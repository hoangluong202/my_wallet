import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:my_wallet/core/di/injector.dart';
import 'package:my_wallet/features/categories/data/repositories/categories_repository_impl.dart';
import 'package:my_wallet/features/backup/presentation/backup_page.dart';
import 'package:my_wallet/features/backup/data/backup_files.dart';
import 'package:my_wallet/features/backup/presentation/backup_viewmodel.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/database/app_database.dart';
import 'package:my_wallet/features/backup/data/backup_repository.dart';
import 'package:my_wallet/features/backup/domain/backup_data.dart';

import 'package:my_wallet/features/backup/domain/transaction_review.dart';

void main() {
  late AppDatabase db;
  late BackupRepository repo;
  late Uint8List bytes;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = BackupRepository(db);
    await db.customStatement('PRAGMA foreign_keys = ON');
    for (final sql in [
      "INSERT INTO wallets VALUES ('w','Ví chính',-140,1,1,100,100)",
      "INSERT INTO categories VALUES ('a','Food',1,'expense',NULL,NULL,100,100)",
      "INSERT INTO categories VALUES ('b','Lunch',1,'expense',NULL,'a',100,100)",
      "INSERT INTO categories VALUES ('c','Borrow',1,'debt',NULL,NULL,100,100)",
      "INSERT INTO transactions VALUES ('x','b','w',200,NULL,100,100,100)",
      "INSERT INTO transactions VALUES ('y','c','w',100,'test',100,100,100)",
      "INSERT INTO balance_adjustments VALUES ('z','w',-10,'cash',100)",
      "INSERT INTO debt_obligations VALUES ('o','y','debt',100,100)",
      "INSERT INTO debt_repayments VALUES ('r','o','w',30,NULL,100,100,100)",
      "INSERT INTO budgets VALUES ('d','a',500,100,200,100,100)",
      "INSERT INTO budget_revisions VALUES ('e','d','a',100,500)",
      "INSERT INTO users VALUES ('u','User','private@example.test','excluded',100,100)",
    ]) {
      await db.customStatement(sql);
    }
    bytes = (await repo.snapshot()).encode();
    await db.customStatement("UPDATE wallets SET balance=55");
  });
  tearDown(() async => db.close());

  test(
    'export handles revision left by an old deleted budget without changing SQLite',
    () async {
      await db.customStatement('PRAGMA foreign_keys = OFF');
      await db.customStatement(
        "INSERT INTO budget_revisions VALUES ('old','removed','a',100,300)",
      );
      final files = _Files();
      final vm = BackupViewModel(repo, files);
      addTearDown(vm.dispose);
      await vm.export();
      expect(vm.message, 'Backup saved.');
      final data = repo.preview(files.selected!);
      expect(data.budgetRevisions.single.id, 'e');
      expect(data.wallets.single.balance, 55);
      expect((await db.select(db.budgetRevisions).get()).length, 2);
      expect((await repo.snapshot()).excludedRevisions, 1);
      late Uint8List recovery;
      await repo.restore(bytes, (copy) async {
        recovery = copy;
      });
      expect(repo.preview(recovery).contentDigest, data.contentDigest);
    },
  );

  test(
    'deleting a budget also removes its revisions without SQLite cascades',
    () async {
      await db.customStatement('PRAGMA foreign_keys = OFF');
      await db.budgetDao.deleteBudget('d');
      expect(await db.select(db.budgetRevisions).get(), isEmpty);
    },
  );

  test(
    'category deletion removes the linked budget and revisions with foreign keys off',
    () async {
      await db.customStatement('PRAGMA foreign_keys = OFF');
      await db.customStatement(
        "UPDATE categories SET parent_category_id=NULL WHERE id='b'",
      );
      await CategoriesRepositoryImpl(db).deleteCategory('a');
      final data = repo.preview((await repo.snapshot()).encode());
      expect(data.budgets, isEmpty);
      expect(data.budgetRevisions, isEmpty);
      expect(data.transactions, hasLength(2));
    },
  );

  test(
    'a broken transaction link blocks export with a specific local error',
    () async {
      await db.customStatement('PRAGMA foreign_keys = OFF');
      await db.customStatement(
        "UPDATE transactions SET wallet_id='missing' WHERE id='x'",
      );
      final files = _Files();
      final vm = BackupViewModel(repo, files);
      addTearDown(vm.dispose);
      await vm.export();
      expect(vm.message, contains('Check transaction'));
      expect(files.selected, isNull);
      expect(await db.select(db.transactions).get(), hasLength(2));
    },
  );

  test(
    'round trip preserves all financial rows without replaying transactions',
    () async {
      expect(utf8.decode(bytes), isNot(contains('private@example.test')));
      late Uint8List recovery;
      await repo.restore(bytes, (data) async {
        recovery = data;
      });
      final result = await repo.snapshot();
      final expected = repo.preview(bytes).records;
      for (final entry in result.records.entries) {
        expect(entry.value, unorderedEquals(expected[entry.key] as List));
      }
      expect(result.wallets.single.balance, -140);
      expect(result.wallets.single.isArchived, isTrue);
      expect((await db.select(db.users).get()).length, 1);
      await repo.restore(recovery, (_) async {});
      expect((await repo.snapshot()).wallets.single.balance, 55);
    },
  );

  test(
    'rejects corruption, unsupported schema and invalid references before saving recovery',
    () async {
      for (final mutate in <void Function(dynamic)>[
        (m) => m['databaseVersion'] = 999,
        (m) => m['data']['budgetRevisions'][0]['budgetId'] = 'removed',
        (m) => m['data'].remove('wallets'),
        (m) => m['data']['transactions'][0]['walletId'] = 'missing',
        (m) => m['data']['categories'][0]['parentCategoryId'] = 'b',
        (m) => m['data']['debtRepayments'][0]['amount'] = 101,
        (m) => m['data']['wallets'].add(m['data']['wallets'][0]),
        (m) => m['data']['transactions'][0]['amount'] = 0,
      ]) {
        final body = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
        body.remove('sha256');
        mutate(body);
        body['sha256'] = BackupData.checksum(body);
        await expectLater(
          repo.restore(
            utf8.encode(jsonEncode(body)),
            (_) async => fail('unexpected write'),
          ),
          throwsFormatException,
        );
      }
      final damaged = utf8.encode(
        utf8.decode(bytes).replaceFirst('Lunch', 'Dinner'),
      );
      expect(() => repo.preview(damaged), throwsFormatException);
      expect((await repo.snapshot()).wallets.single.balance, 55);
    },
  );

  test(
    'failed safety copy and late database error leave original records intact',
    () async {
      final before = await repo.snapshot();
      await expectLater(
        repo.restore(bytes, (_) async => throw StateError('full')),
        throwsStateError,
      );
      expect((await repo.snapshot()).records, before.records);
      await db.customStatement(
        "CREATE TRIGGER abort_restore BEFORE INSERT ON budget_revisions BEGIN SELECT RAISE(ABORT,'forced'); END",
      );
      var copied = false;
      await expectLater(
        repo.restore(bytes, (_) async {
          copied = true;
        }),
        throwsA(anything),
      );
      expect(copied, isTrue);
      expect((await repo.snapshot()).records, before.records);
    },
  );

  test(
    'save, preview, cancel and confirm using the same selected bytes',
    () async {
      final files = _Files();
      final vm = BackupViewModel(repo, files);
      addTearDown(vm.dispose);
      await vm.load();
      await vm.export();
      expect(repo.preview(files.selected!).wallets.single.balance, 55);
      files.selected = bytes;
      var finished = false;
      await vm.restore(false, (data) async {
        expect(data.wallets.single.balance, -140);
        return false;
      }, () => finished = true);
      expect(finished, isFalse);
      expect(files.safety, isNull);
      expect((await repo.snapshot()).wallets.single.balance, 55);
      await vm.restore(false, (_) async => true, () => finished = true);
      expect(finished, isTrue);
      expect(repo.preview(files.safety!).wallets.single.balance, 55);
      expect((await repo.snapshot()).wallets.single.balance, -140);
    },
  );

  test(
    'backup survives closing and reopening a different SQLite database',
    () async {
      final folder = await Directory.systemTemp.createTemp('wallet_test');
      addTearDown(() => folder.delete(recursive: true));
      final backup = File('${folder.path}/saved.mywallet');
      await backup.writeAsBytes(bytes, flush: true);
      final target = File('${folder.path}/new.db');
      final dest = AppDatabase.forTesting(NativeDatabase(target));
      try {
        await BackupRepository(dest).restore(await backup.readAsBytes(), (
          copy,
        ) async {
          await File(
            '${folder.path}/recovery.mywallet',
          ).writeAsBytes(copy, flush: true);
        });
      } finally {
        await dest.close();
      }
      final reopened = AppDatabase.forTesting(NativeDatabase(target));
      addTearDown(reopened.close);
      final saved = await BackupRepository(reopened).snapshot();
      expect(saved.contentDigest, repo.preview(bytes).contentDigest);
      expect(
        saved.debtObligations.single.principal -
            saved.debtRepayments.single.amount,
        70,
      );
    },
  );

  test(
    'review fixes only invalid fields in the export and keeps the source intact',
    () async {
      await db.customStatement('PRAGMA foreign_keys = OFF');
      await db.customStatement('PRAGMA ignore_check_constraints = ON');
      await db.customStatement(
        "UPDATE transactions SET wallet_id='lost',amount=0 WHERE id='x'",
      );
      await db.customStatement(
        "UPDATE transactions SET category_id='lost' WHERE id='y'",
      );
      final original = await repo.snapshot();
      final files = _Files();
      final vm = BackupViewModel(repo, files);
      addTearDown(vm.dispose);
      await vm.export(
        review: (data, issues) async {
          expect(
            issues.map((issue) => issue.description),
            unorderedEquals([
              'invalid amount, missing wallet',
              'missing category',
            ]),
          );
          return null;
        },
      );
      expect(files.selected, isNull);
      await vm.export(
        review: (data, issues) async => {
          'x': (walletId: 'w', categoryId: 'c', amount: 200),
          'y': (walletId: null, categoryId: 'c', amount: 500),
        },
      );
      expect(
        repo.preview(files.selected!).contentDigest,
        original.correctedCopy({
          'x': (walletId: 'w', categoryId: null, amount: 200),
          'y': (walletId: null, categoryId: 'c', amount: null),
        }).contentDigest,
      );
      expect(
        repo.preview(files.selected!).transactions,
        repo.preview(bytes).transactions,
      );
      expect(repo.preview(files.selected!).wallets.single.balance, 55);
      expect((await repo.snapshot()).records, original.records);
    },
  );

  testWidgets('confirm budget omissions before grouping 20 lost wallet links', (
    tester,
  ) async {
    final data = repo.preview(bytes);
    final broken = BackupData(
      createdAt: data.createdAt,
      databaseVersion: data.databaseVersion,
      categories: data.categories,
      wallets: data.wallets,
      budgets: [
        ...data.budgets,
        data.budgets.single.copyWith(id: 'bad', categoryId: 'gone'),
      ],
      budgetRevisions: [
        ...data.budgetRevisions,
        data.budgetRevisions.single.copyWith(id: 'badRev', budgetId: 'bad'),
      ],
      debtObligations: data.debtObligations,
      debtRepayments: data.debtRepayments,
      balanceAdjustments: data.balanceAdjustments,
      transactions: [
        ...data.transactions,
        for (var i = 0; i < 20; i++)
          data.transactions
              .firstWhere((t) => t.id == 'x')
              .copyWith(id: 'lost$i', walletId: 'gone'),
      ],
    );
    final files = _Files();
    getIt.registerFactory(
      () => BackupViewModel(_PreviewRepo(db, broken), files),
    );
    addTearDown(() => getIt.reset());
    await tester.pumpWidget(const MaterialApp(home: BackupPage()));
    await tester.pumpAndSettle();
    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    await tap(find.text('Save backup'));
    expect(
      find.textContaining('1 budget(s) and 1 revision(s)'),
      findsOneWidget,
    );
    expect(find.byType(CheckboxListTile), findsNothing);
    await tap(find.text('Cancel'));
    expect(files.selected, isNull);
    await tap(find.text('Save backup'));
    await tap(find.text('Continue without them'));
    await tap(find.byType(DropdownButtonFormField<String>));
    await tap(find.text('Ví chính (archived)').last);
    await tap(find.byType(CheckboxListTile));
    await tap(find.text('Next'));
    final saved = repo.preview(files.selected!);
    expect(saved.budgets, data.budgets);
    expect(saved.budgetRevisions, data.budgetRevisions);
    expect(saved.transactions, hasLength(22));
    expect(saved.transactionIssues, isEmpty);
    expect(saved.wallets, data.wallets);
    expect(broken.transactionIssues, hasLength(20));
    expect(broken.budgets, hasLength(2));
  });

  testWidgets('save requires an explicit choice for a missing wallet', (
    tester,
  ) async {
    final data = repo.preview(bytes);
    final broken = BackupData(
      createdAt: data.createdAt,
      databaseVersion: data.databaseVersion,
      categories: data.categories,
      wallets: data.wallets,
      budgets: data.budgets,
      budgetRevisions: data.budgetRevisions,
      debtObligations: data.debtObligations,
      debtRepayments: data.debtRepayments,
      balanceAdjustments: data.balanceAdjustments,
      transactions: data.transactions
          .map((t) => t.id == 'x' ? t.copyWith(walletId: 'missing') : t)
          .toList(),
    );
    final files = _Files();
    getIt.registerFactory(
      () => BackupViewModel(_PreviewRepo(db, broken), files),
    );
    addTearDown(() => getIt.reset());
    await tester.pumpWidget(const MaterialApp(home: BackupPage()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save backup'));
    await tester.tap(find.text('Save backup'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('missing wallet'), findsOneWidget);
    await tester.tap(find.text('Use in export'));
    await tester.pump();
    expect(files.selected, isNull);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Ví chính (archived)').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Use in export'));
    await tester.pumpAndSettle();
    expect(repo.preview(files.selected!).records, data.records);
  });
  testWidgets(
    'phone preview warns before replacement and cancel leaves data alone',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final files = _Files()..selected = bytes;
      final local = _PreviewRepo(db, repo.preview(bytes));
      getIt.registerFactory(() => BackupViewModel(local, files));
      addTearDown(() => getIt.reset());
      await tester.pumpWidget(const MaterialApp(home: BackupPage()));
      await tester.pumpAndSettle();
      expect(find.textContaining('not encrypted'), findsOneWidget);
      final open = find.text('Restore from file');
      await tester.scrollUntilVisible(open, 200);
      await tester.pumpAndSettle();
      await tester.tap(open);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Replace all'), findsOneWidget);
      expect(find.text('Restore preview'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Restore preview'), findsNothing);
      expect(files.safety, isNull);
    },
  );
}

class _PreviewRepo extends BackupRepository {
  final BackupData data;
  _PreviewRepo(super.db, this.data);
  @override
  Future<BackupData> snapshot() async => data;
}

class _Files extends BackupFiles {
  Uint8List? selected;
  Uint8List? safety;
  @override
  Future<DateTime?> lastSaved() async => null;
  @override
  Future<bool> hasRecovery() async => safety != null;
  @override
  Future<Uint8List?> pick() async => selected;
  @override
  Future<bool> save(String name, Uint8List bytes, DateTime created) async {
    expect(name, endsWith('.mywallet'));
    selected = bytes;
    return true;
  }

  @override
  Future<void> saveRecovery(Uint8List bytes) async {
    safety = bytes;
  }
}
