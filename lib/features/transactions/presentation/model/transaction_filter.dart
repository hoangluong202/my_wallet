import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../categories/domain/category.dart';
import '../../../categories/presentation/model/category_view_data.dart';
import '../../../wallets/presentation/model/wallet_view_data.dart';
import '../constants/transaction_type.dart';

class TransactionFilter {
  const TransactionFilter({
    this.types = const {},
    this.category,
    this.wallet,
    this.range,
    this.allTime = false,
  }) : assert(!allTime || range == null);
  final Set<CategoryType> types;
  final CategoryViewData? category;
  final WalletViewData? wallet;
  final DateTimeRange? range;
  final bool allTime;
  bool get useTabs => range == null && !allTime;
  bool get active =>
      !useTabs || types.isNotEmpty || category != null || wallet != null;
  String get period {
    final dates = range;
    if (dates == null) return allTime ? 'All time' : 'Month tabs';
    final format = DateFormat('dd/MM/yyyy');
    return dates.start == dates.end
        ? format.format(dates.start)
        : '${format.format(dates.start)} – ${format.format(dates.end)}';
  }

  String get label =>
      [if (!useTabs) period, if (criteria.isNotEmpty) criteria].join(' · ');
  String get criteria => [
    for (final type in types) TransactionTypeConstants.getStyle(type).label,
    if (category != null) category!.name,
    if (wallet != null) wallet!.name,
  ].join(' · ');
}
