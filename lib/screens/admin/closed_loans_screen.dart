import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/state_views.dart';
import '../../providers/auth_provider.dart';
import '../../providers/closed_loan_provider.dart';
import '../../providers/customer_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/due_provider.dart';
import '../../providers/loan_provider.dart';
import '../../services/closed_loan_service.dart';

class ClosedLoansScreen extends ConsumerStatefulWidget {
  const ClosedLoansScreen({super.key});

  @override
  ConsumerState<ClosedLoansScreen> createState() => _ClosedLoansScreenState();
}

class _ClosedLoansScreenState extends ConsumerState<ClosedLoansScreen> {
  final currencyFormat = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
  final dateFormat = DateFormat('dd MMM yyyy');

  @override
  Widget build(BuildContext context) {
    final closedLoansAsync = ref.watch(closedLoanListProvider);
    final isSuperAdmin = ref.watch(authProvider).user?.isSuperAdmin ?? false;

    return Scaffold(
      backgroundColor: AppTheme.surfaceLight,
      appBar: AppBar(
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        title: const Text('Closed Loans Archive', style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white)),
      ),
      body: closedLoansAsync.when(
        loading: () => const LoadingView(),
        error: (err, _) => ErrorView(
          message: err.toString(),
          onRetry: () => ref.refresh(closedLoanListProvider),
        ),
        data: (loans) {
          if (loans.isEmpty) {
            return const EmptyStateView(
              message: 'No closed loans found',
              icon: Icons.archive_outlined,
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.refresh(closedLoanListProvider),
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: loans.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final loan = loans[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: AppTheme.cardWhite,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.successColor.withValues(alpha: 0.07),
                        blurRadius: 16,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () async {
                        await context.push('/admin/loans/${loan.loanId}');
                        ref.invalidate(closedLoanListProvider);
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppTheme.successColor.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.archive_outlined, color: AppTheme.successColor, size: 18),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                loan.customerName,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppTheme.textDark),
                                maxLines: 2,
                                softWrap: true,
                              ),
                            ),
                            Text(
                              Formatters.currency(loan.totalCollected),
                              style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.successColor, fontSize: 15),
                            ),
                            if (isSuperAdmin)
                              IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.grey, size: 20),
                                tooltip: 'Delete Closed Loan',
                                onPressed: () async {
                                  final confirm = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      title: const Text('Delete Closed Loan?'),
                                      content: Text('Permanently delete closed loan #${loan.loanNumber ?? ""} for ${loan.customerName}?'),
                                      actions: [
                                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorColor, foregroundColor: Colors.white),
                                          onPressed: () => Navigator.pop(ctx, true),
                                          child: const Text('Delete'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirm == true) {
                                    try {
                                      await ClosedLoanService().deleteClosedLoan(loan.id);
                                      ref.invalidate(closedLoanListProvider);
                                      ref.invalidate(closedLoanDetailProvider(loan.id));
                                      ref.invalidate(adminLoanListProvider);
                                      ref.invalidate(loanListProvider(loan.customerId));
                                      ref.invalidate(loanDetailProvider(loan.loanId));
                                      ref.invalidate(customerListProvider);
                                      ref.invalidate(customerDetailProvider(loan.customerId));
                                      ref.invalidate(adminSummaryProvider);
                                      ref.invalidate(upcomingDuesProvider);
                                      ref.invalidate(overdueDuesProvider);
                                      ref.invalidate(todaysDuesProvider);
                                      ref.invalidate(duesByCustomerProvider);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text('Closed loan #${loan.loanNumber ?? ""} deleted permanently'),
                                            backgroundColor: AppTheme.successColor,
                                          ),
                                        );
                                      }
                                    } catch (e) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text('Failed to delete closed loan: $e'),
                                            backgroundColor: AppTheme.errorColor,
                                          ),
                                        );
                                      }
                                    }
                                  }
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Icon(Icons.phone_outlined, size: 13, color: Colors.grey.shade400),
                            const SizedBox(width: 4),
                            Text(loan.customerPhone, style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
                            if (loan.loanNumber != null) ...[
                              const SizedBox(width: 12),
                              Icon(Icons.tag, size: 13, color: Colors.grey.shade400),
                              const SizedBox(width: 2),
                              Text(loan.loanNumber!, style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.check_circle_outline, size: 13, color: AppTheme.successColor),
                            const SizedBox(width: 4),
                            Text(
                              'Closed on ${dateFormat.format(loan.closedAt)}',
                              style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
              },
            ),
          );
        },
      ),
    );
  }
}
