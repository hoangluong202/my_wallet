import '../../../../../core/utils/currency_formatter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../../core/widgets/month_picker_bottom_sheet.dart';
import '../../../../transactions/presentation/list/transaction_collection_page.dart';
import '../../../../transactions/presentation/viewmodel/transactions_viewmodel.dart';
import 'category_expense_list_item.dart';
import '../../../../../core/widgets/list_feedback.dart';
import 'home_card_skeleton.dart';

class CategoryExpensePieChart extends StatelessWidget {
  const CategoryExpensePieChart({
    super.key,
    required this.transactionsViewModel,
    required this.selectedMonth,
    required this.onMonthChanged,
    this.compact = false,
    this.onToggle,
  });

  final bool compact;
  final VoidCallback? onToggle;
  final TransactionsViewModel transactionsViewModel;
  final DateTime selectedMonth;
  final ValueChanged<DateTime> onMonthChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: LiveData<Map<String, int>>(
          key: ValueKey(selectedMonth),
          label: 'expenses by category',
          load: () => transactionsViewModel.watchCategoryExpensesByMonth(
            selectedMonth.year,
            selectedMonth.month,
          ),
          loading: const HomeCardSkeleton(type: HomeCardSkeletonType.category),
          builder: (context, categoryExpenses) {
            if (categoryExpenses.isEmpty) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(context),
                  const ListFeedback(
                    icon: Icons.pie_chart_outline,
                    title: 'No expense data',
                    message:
                        'Add an expense or choose another month to see spending by category.',
                  ),
                ],
              );
            }

            final colorPalette = [
              Colors.orange,
              Colors.blue,
              Colors.purple,
              Colors.pink,
              Colors.teal,
              Colors.amber,
              Colors.cyan,
              Colors.indigo,
              Colors.lime,
              Colors.deepOrange,
            ];

            final categories = categoryExpenses.entries.toList()
              ..sort((a, b) => b.value.compareTo(a.value));
            final categoriesWithColors = List.generate(categories.length, (
              index,
            ) {
              return {
                'name': categories[index].key,
                'amount': categories[index].value,
                'color': colorPalette[index % colorPalette.length],
              };
            });

            final total = categoryExpenses.values.fold<int>(
              0,
              (sum, amount) => sum + amount,
            );

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(context),
                const SizedBox(height: 20),
                if (!compact)
                  Center(
                    child: SizedBox(
                      height: 200,
                      width: 200,
                      child: PieChart(
                        PieChartData(
                          sectionsSpace: 3,
                          centerSpaceRadius: 60,
                          sections: categoriesWithColors.map((category) {
                            final amount = category['amount'] as int;
                            final percentage = (amount / total * 100)
                                .toStringAsFixed(0);
                            return PieChartSectionData(
                              value: amount.toDouble(),
                              title: amount / total < .08 ? '' : '$percentage%',
                              color: category['color'] as Color,
                              radius: 40,
                              titleStyle: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                ...List.generate(
                  compact && categories.length > 3
                      ? 3
                      : categoriesWithColors.length,
                  (index) {
                    final category = categoriesWithColors[index];
                    final amount = category['amount'] as int;
                    final percentage = amount / total * 100;
                    return Padding(
                      padding: EdgeInsets.only(
                        bottom: index == categoriesWithColors.length - 1
                            ? 0
                            : 8,
                      ),
                      child: CategoryExpenseListItem(
                        rank: index + 1,
                        name: category['name'] as String,
                        amountLabel: CurrencyFormatter.formatVNDWithSymbol(
                          amount,
                        ),
                        percentage: percentage,
                        color: category['color'] as Color,
                        onTap: () => _openCategoryTransactions(
                          context,
                          category['name'] as String,
                          category['color'] as Color,
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                if (onToggle != null)
                  TextButton.icon(
                    onPressed: onToggle,
                    icon: Icon(compact ? Icons.donut_large : Icons.expand_less),
                    label: Text(compact ? 'See all categories' : 'Show less'),
                  ),
                if (!compact)
                  Wrap(
                    spacing: 12,
                    children: [
                      const Text('Total expense'),
                      Text(
                        CurrencyFormatter.formatVNDWithSymbol(total),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        Text(
          compact ? 'Top categories' : 'Expense by Category',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Previous month',
                onPressed: () => onMonthChanged(
                  DateTime(selectedMonth.year, selectedMonth.month - 1),
                ),
                icon: Icon(
                  Icons.chevron_left,
                  size: 18,
                  color: Colors.grey.shade700,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 48,
                  height: 48,
                ),
              ),
              Flexible(
                child: InkWell(
                  onTap: () => _pickMonth(context),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 15,
                    ),
                    child: Text(
                      '${_getMonthName(selectedMonth.month)} ${selectedMonth.year}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Next month',
                onPressed: () => onMonthChanged(
                  DateTime(selectedMonth.year, selectedMonth.month + 1),
                ),
                icon: Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: Colors.grey.shade700,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 48,
                  height: 48,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _pickMonth(BuildContext context) async {
    final picked = await showMonthPickerBottomSheet(
      context: context,
      initialMonth: selectedMonth,
    );
    if (picked != null) onMonthChanged(picked);
  }

  void _openCategoryTransactions(
    BuildContext context,
    String categoryName,
    Color categoryColor,
  ) {
    final startDate = DateTime(selectedMonth.year, selectedMonth.month);
    final endDate = DateTime(selectedMonth.year, selectedMonth.month + 1, 0);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TransactionCollectionPage(
          title: 'Category Transactions',
          categoryName: categoryName,
          categoryIcon: Icons.category_outlined,
          categoryColor: categoryColor,
          startDate: startDate,
          endDate: endDate,
          transactionsStream: () =>
              transactionsViewModel.watchCategoryTransactionsByMonth(
                categoryName,
                selectedMonth.year,
                selectedMonth.month,
              ),
          groupByCategory: true,
        ),
      ),
    );
  }

  String _getMonthName(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[month - 1];
  }
}
