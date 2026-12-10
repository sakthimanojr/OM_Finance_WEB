import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/status_badge.dart';
import '../../providers/auth_provider.dart';
import '../../providers/closed_loan_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/due_provider.dart';
import '../../providers/loan_provider.dart';
import '../../services/payment_service.dart';
import '../../services/loan_service.dart';
import '../../providers/customer_provider.dart';
import 'edit_loan_dialog.dart';
import 'loan_profile_info_sheet.dart';

class LoanDetailScreen extends ConsumerWidget {
  const LoanDetailScreen({super.key, required this.loanId});
  final String loanId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loanAsync = ref.watch(loanDetailProvider(loanId));
    final authState = ref.watch(authProvider);
    final isSuperAdmin = authState.user?.isSuperAdmin ?? false;

    return Scaffold(
      backgroundColor: AppTheme.surfaceLight,
      appBar: AppBar(
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        title: const Text(
          'Loan Details',
          style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
        ),
        actions: [
          loanAsync.maybeWhen(
            data: (loan) {
              final customer =
                  ref.watch(customerDetailProvider(loan.customerId)).valueOrNull;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.info_outline_rounded),
                    tooltip: 'All Loan & Borrower Details',
                    onPressed: () => showLoanProfileInfoSheet(
                      context,
                      loan: loan,
                      customer: customer,
                    ),
                  ),
                  if (isSuperAdmin)
                    IconButton(
                      icon: const Icon(Icons.edit_note_rounded),
                      tooltip: 'Edit / Delete Loan (Super Admin)',
                      onPressed: () async {
                        final result = await EditLoanDialog.show(context, loan);
                        if (result == 'deleted') {
                          ref.invalidate(loanListProvider(loan.customerId));
                          ref.invalidate(customerDetailProvider(loan.customerId));
                          ref.invalidate(adminLoanListProvider);
                          ref.invalidate(customerListProvider);
                          if (context.mounted) Navigator.of(context).pop();
                        } else if (result != null) {
                          ref.invalidate(loanDetailProvider(loanId));
                          ref.invalidate(loanListProvider(loan.customerId));
                          ref.invalidate(customerDetailProvider(loan.customerId));
                          ref.invalidate(adminLoanListProvider);
                        }
                      },
                    ),
                ],
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),

      body: loanAsync.when(
        loading: () => const LoadingView(),
        error: (err, _) => ErrorView(
          message: err.toString(),
          onRetry: () => ref.refresh(loanDetailProvider(loanId)),
        ),
        data: (loan) => RefreshIndicator(
          onRefresh: () async => ref.refresh(loanDetailProvider(loanId)),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Premium loan header card
              Container(
                decoration: BoxDecoration(
                  gradient: AppTheme.primaryGradient,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primaryDark.withValues(alpha: 0.35),
                      blurRadius: 15,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    Positioned(
                      right: -30,
                      top: -30,
                      child: CircleAvatar(
                        radius: 60,
                        backgroundColor: Colors.white.withValues(alpha: 0.04),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (loan.customerName != null)
                                      Text(
                                        loan.customerName!,
                                        style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                          letterSpacing: 0.2,
                                        ),
                                      ),
                                    if (loan.loanNumber != null) ...[
                                      if (loan.customerName != null)
                                        const SizedBox(height: 2),
                                      Text(
                                        'Loan #${loan.loanNumber}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 20,
                                          letterSpacing: 0.2,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 6),
                                    Text(
                                      loan.type.replaceAll('_', ' '),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white.withValues(alpha: 0.72),
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  loan.status,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: _WhiteStatCol(
                                  'Principal',
                                  Formatters.currency(loan.principal),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _WhiteStatCol(
                                  'Collected',
                                  Formatters.currency(loan.totalCollection),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _WhiteStatCol(
                                  'Outstanding',
                                  Formatters.currency(loan.outstandingAmount),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Loan details card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                  border: Border.all(color: Colors.grey.shade100),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Loan Breakdown',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textDark,
                          ),
                        ),
                        const Spacer(),
                        Icon(
                          Icons.receipt_long_outlined,
                          color: Colors.grey.shade400,
                          size: 20,
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    _DetailRow(
                      'Disbursed Amount',
                      Formatters.currency(loan.disbursedAmount),
                    ),
                    _DetailRow(
                      'Interest Rate',
                      '${loan.interestRate}%',
                      valueColor: AppTheme.accentColor,
                    ),
                    if (loan.agreementFee > 0)
                      _DetailRow(
                        'Agreement Fee',
                        Formatters.currency(loan.agreementFee),
                      ),
                    _DetailRow('Start Date', Formatters.date(loan.startDate)),
                    if (loan.type == AppConstants.loanHighValue)
                      _DetailRow(
                        'Remaining Principal',
                        Formatters.currency(loan.principalOutstanding),
                        valueColor: AppTheme.primaryColor,
                      ),
                    if (loan.endDate != null)
                      _DetailRow('End Date', Formatters.date(loan.endDate)),
                  ],
                ),
              ),

              if (loan.status == 'CLOSED' && isSuperAdmin) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.amber.shade400),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.history_toggle_off_rounded,
                        color: Colors.amber.shade900,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Loan is currently Closed',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: Colors.amber.shade900,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Closed by mistake? Reactivate it to ACTIVE anytime.',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          foregroundColor: Colors.white,
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        icon: const Icon(Icons.replay_rounded, size: 16),
                        label: const Text(
                          'Reactivate',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        onPressed: () =>
                            _showReactivateDialog(context, ref, loan),
                      ),
                    ],
                  ),
                ),
              ],

              if (loan.type == AppConstants.loanHighValue &&
                  loan.status != 'COMPLETED' &&
                  loan.status != 'CLOSED') ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: AppTheme.primaryGradient,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _showRepayPrincipalDialog(
                        context,
                        ref,
                        loan.id,
                        loan.principalOutstanding,
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.payments_outlined,
                            color: Colors.white,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Record Principal Repayment',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),

              // Due schedule header
              Row(
                children: [
                  const Text(
                    'Due Schedule',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    loan.type == AppConstants.loanHighValue
                        ? '${loan.dues.where((d) => d.status == 'PAID').length} paid'
                        : '${loan.dues.where((d) => d.status == 'PAID').length}/${loan.dues.length} paid',
                    style: TextStyle(
                      color: Colors.grey.shade500,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (loan.type == AppConstants.loanHighValue &&
                      loan.status != 'COMPLETED' &&
                      loan.status != 'CLOSED') ...[
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () => _addAndPayNextHighValueDue(
                        context,
                        ref,
                        loan.id,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppTheme.primaryColor.withValues(alpha: 0.35),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.add_rounded,
                              size: 16,
                              color: AppTheme.primaryColor,
                            ),
                            SizedBox(width: 3),
                            Text(
                              'Next Due',
                              style: TextStyle(
                                color: AppTheme.primaryColor,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),

              // Progress bar
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: loan.dues.isEmpty
                      ? 0
                      : loan.dues.where((d) => d.status == 'PAID').length /
                            loan.dues.length,
                  backgroundColor: Colors.grey.shade200,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    AppTheme.successColor,
                  ),
                  minHeight: 6,
                ),
              ),
              const SizedBox(height: 16),

              ...loan.dues.map((due) {
                final isPaid = due.status == 'PAID';
                final isPartial = due.isPartiallyPaid;
                final isOverdue =
                    due.status == 'OVERDUE' || due.status == 'MISSED' || isPartial;
                final borderColor = isPaid
                    ? AppTheme.successColor.withValues(alpha: 0.3)
                    : isOverdue
                    ? AppTheme.errorColor.withValues(alpha: 0.3)
                    : Colors.grey.shade100;

                // Payment mode label: BANK_TRANSFER → "UPI", CASH → "Cash"
                String? payModeLabel;
                if ((isPaid || isPartial) && due.paymentMethod != null) {
                  payModeLabel = due.paymentMethod == 'CASH' ? 'Cash' : 'UPI';
                }

                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderColor),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.02),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        leading: CircleAvatar(
                          radius: 16,
                          backgroundColor: isPaid
                              ? AppTheme.successColor.withValues(alpha: 0.1)
                              : isOverdue
                              ? AppTheme.errorColor.withValues(alpha: 0.1)
                              : Colors.grey.shade100,
                          child: Text(
                            '${due.dueNumber}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: isPaid
                                  ? AppTheme.successColor
                                  : isOverdue
                                  ? AppTheme.errorColor
                                  : Colors.grey.shade600,
                            ),
                          ),
                        ),
                        title: Text(
                          Formatters.currency(due.amount),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Due ${Formatters.date(due.dueDate)}',
                              style: TextStyle(
                                color: Colors.grey.shade500,
                                fontSize: 12,
                              ),
                            ),
                            if (due.status == 'PAID' && due.paidDate != null)
                              Text(
                                'Paid on ${Formatters.dateTime(due.paidDate!)}',
                                style: const TextStyle(
                                  color: AppTheme.successColor,
                                  fontSize: 11,
                                ),
                              ),
                            if (isPartial)
                              Text(
                                'Paid: ${Formatters.currency(due.paidAmountValue)} • Balance: ${Formatters.currency(due.remainingAmount)}',
                                style: const TextStyle(
                                  color: AppTheme.errorColor,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11.5,
                                ),
                              ),
                          ],
                        ),
                        trailing: StatusBadge(status: due.status),
                        onTap: due.status == 'PAID'
                            ? null
                            : () => _showCollectPaymentSheet(
                                context,
                                ref,
                                loanId,
                                due.id,
                                due.remainingAmount,
                                due.amount,
                                due.paidAmountValue,
                                due.dueNumber,
                              ),
                      ),
                      // ── Paid / partial due: show payment mode (Cash / UPI / Split) ──────────────
                      if ((isPaid || isPartial) &&
                          (due.isSplitPaid || payModeLabel != null))
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: due.isSplitPaid
                                ? [
                                    _buildPayModeBadge(
                                      Icons.payments_outlined,
                                      'Cash ${Formatters.currency(due.cashPaidTotal)}',
                                      Colors.green,
                                    ),
                                    _buildPayModeBadge(
                                      Icons.account_balance_outlined,
                                      'Account ${Formatters.currency(due.accountPaidTotal)}',
                                      Colors.blue,
                                    ),
                                  ]
                                : [
                                    _buildPayModeBadge(
                                      payModeLabel == 'Cash'
                                          ? Icons.payments_outlined
                                          : Icons.account_balance_outlined,
                                      payModeLabel!,
                                      payModeLabel == 'Cash'
                                          ? Colors.green
                                          : Colors.blue,
                                    ),
                                  ],
                          ),
                        ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showReactivateDialog(
    BuildContext context,
    WidgetRef ref,
    dynamic loan,
  ) async {
    final paidCountController = TextEditingController(text: '2');
    bool isSubmitting = false;
    String? error;

    await showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.replay_rounded, color: AppTheme.primaryColor),
              SizedBox(width: 8),
              Text(
                'Reactivate Loan',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Reactivating Loan #${loan.loanNumber ?? ""} will change its status from CLOSED back to ACTIVE.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 14),
              const Text(
                'How many dues were actually paid? *',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: paidCountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Paid Dues Count',
                  hintText: 'e.g. 2',
                  helperText: 'Dues after this number will be reset to PENDING',
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: const TextStyle(
                    color: AppTheme.errorColor,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
              ),
              onPressed: isSubmitting
                  ? null
                  : () async {
                      final count = int.tryParse(
                        paidCountController.text.trim(),
                      );
                      if (count == null || count < 0) {
                        setDialogState(
                          () => error = 'Enter a valid count (0 or more)',
                        );
                        return;
                      }
                      setDialogState(() {
                        isSubmitting = true;
                        error = null;
                      });
                      try {
                        await LoanService().updateLoan(
                          loanId: loan.id,
                          status: 'ACTIVE',
                          paidDuesCount: count,
                        );
                        ref.invalidate(loanDetailProvider(loan.id));
                        ref.invalidate(loanListProvider(loan.customerId));
                        ref.invalidate(customerDetailProvider(loan.customerId));
                        ref.invalidate(adminLoanListProvider);
                        ref.invalidate(customerListProvider);
                        ref.invalidate(closedLoanListProvider);
                        ref.invalidate(closedLoanDetailProvider(loan.id));
                        ref.invalidate(adminSummaryProvider);
                        ref.invalidate(upcomingDuesProvider);
                        ref.invalidate(overdueDuesProvider);
                        ref.invalidate(todaysDuesProvider);
                        ref.invalidate(duesByCustomerProvider);
                        if (context.mounted) {
                          Navigator.pop(dialogCtx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Loan #${loan.loanNumber ?? ""} reactivated to ACTIVE! ($count dues kept PAID, remaining set to PENDING)',
                              ),
                              backgroundColor: AppTheme.successColor,
                            ),
                          );
                        }
                      } catch (e) {
                        setDialogState(() {
                          isSubmitting = false;
                          error = e.toString();
                        });
                      }
                    },
              child: isSubmitting
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Reactivate to Active'),
            ),
          ],
        ),
      ),
    );
  }

  void _showRepayPrincipalDialog(
    BuildContext context,
    WidgetRef ref,
    String loanId,
    num maxAmount,
  ) {
    final controller = TextEditingController();
    String method = 'CASH';
    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Record Principal Repayment',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Outstanding: ${Formatters.currency(maxAmount)}'),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Amount (₹)'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: method,
                items: const [
                  DropdownMenuItem(value: 'CASH', child: Text('Cash')),
                  DropdownMenuItem(
                    value: 'BANK_TRANSFER',
                    child: Text('Bank Transfer'),
                  ),
                ],
                onChanged: (value) =>
                    setDialogState(() => method = value ?? 'CASH'),
                decoration: const InputDecoration(labelText: 'Method'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final amount = num.tryParse(controller.text);
                if (amount == null || amount <= 0) return;
                try {
                  await ref
                      .read(loanServiceProvider)
                      .repayPrincipal(loanId, amount, method);
                  ref.invalidate(loanDetailProvider(loanId));
                  if (context.mounted) Navigator.pop(dialogContext);
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(e.toString()),
                        backgroundColor: AppTheme.errorColor,
                      ),
                    );
                  }
                }
              },
              child: const Text('Confirm'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addAndPayNextHighValueDue(
    BuildContext context,
    WidgetRef ref,
    String loanId,
  ) async {
    try {
      final newDue = await LoanService().addNextHighValueDue(loanId);
      ref.invalidate(loanDetailProvider(loanId));
      ref.invalidate(adminLoanListProvider);
      ref.invalidate(customerListProvider);
      ref.invalidate(adminSummaryProvider);
      ref.invalidate(duesByCustomerProvider);
      if (context.mounted) {
        _showCollectPaymentSheet(
          context,
          ref,
          loanId,
          newDue.id,
          newDue.remainingAmount,
          newDue.amount,
          newDue.paidAmountValue,
          newDue.dueNumber,
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    }
  }

  void _showCollectPaymentSheet(
    BuildContext context,
    WidgetRef ref,
    String loanId,
    String dueId,
    num remainingAmount,
    num totalDueAmount,
    num paidSoFar,
    int dueNumber,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _CollectPaymentSheet(
        loanId: loanId,
        dueId: dueId,
        remainingAmount: remainingAmount,
        totalDueAmount: totalDueAmount,
        paidSoFar: paidSoFar,
        dueNumber: dueNumber,
      ),
    );
  }
}

class _WhiteStatCol extends StatelessWidget {
  const _WhiteStatCol(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white60, fontSize: 11),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 20,
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value, {this.valueColor});
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: valueColor ?? AppTheme.textDark,
            ),
          ),
        ],
      ),
    );
  }
}

Widget _buildPayModeBadge(IconData icon, String label, MaterialColor color) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color.shade50,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: color.shade200),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: color.shade700),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: color.shade700,
          ),
        ),
      ],
    ),
  );
}

class _CollectPaymentSheet extends ConsumerStatefulWidget {
  const _CollectPaymentSheet({
    required this.loanId,
    required this.dueId,
    required this.remainingAmount,
    required this.totalDueAmount,
    required this.paidSoFar,
    required this.dueNumber,
  });

  final String loanId;
  final String dueId;
  final num remainingAmount;
  final num totalDueAmount;
  final num paidSoFar;
  final int dueNumber;

  @override
  ConsumerState<_CollectPaymentSheet> createState() =>
      _CollectPaymentSheetState();
}

class _CollectPaymentSheetState extends ConsumerState<_CollectPaymentSheet> {
  String _method = 'CASH'; // 'CASH', 'BANK_TRANSFER', or 'SPLIT'
  final _refController = TextEditingController();
  late final TextEditingController _amountController;
  late final TextEditingController _cashAmountController;
  late final TextEditingController _accountAmountController;
  bool _isProcessing = false;
  DateTime _paidDate = DateTime.now();

  String _formatPlainNumber(num v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

  @override
  void initState() {
    super.initState();
    final initialText = _formatPlainNumber(widget.remainingAmount);
    _amountController = TextEditingController(text: initialText);
    _cashAmountController = TextEditingController(text: initialText);
    _accountAmountController = TextEditingController(text: '0');
  }

  @override
  void dispose() {
    _refController.dispose();
    _amountController.dispose();
    _cashAmountController.dispose();
    _accountAmountController.dispose();
    super.dispose();
  }

  num get _cashAmt => num.tryParse(_cashAmountController.text.trim()) ?? 0;
  num get _accountAmt => num.tryParse(_accountAmountController.text.trim()) ?? 0;

  num get _effectiveEnteredAmount {
    if (_method == 'SPLIT') return _cashAmt + _accountAmt;
    return num.tryParse(_amountController.text.trim()) ?? 0;
  }

  void _selectMode(String nextMethod) {
    setState(() {
      if (nextMethod == 'SPLIT' && _method != 'SPLIT') {
        final current = num.tryParse(_amountController.text.trim()) ?? widget.remainingAmount;
        if (_cashAmt == 0 && _accountAmt == 0) {
          _cashAmountController.text = _formatPlainNumber(current);
          _accountAmountController.text = '0';
        }
      } else if (nextMethod != 'SPLIT' && _method == 'SPLIT') {
        final combined = _cashAmt + _accountAmt;
        if (combined > 0) {
          _amountController.text = _formatPlainNumber(combined);
        }
      }
      _method = nextMethod;
    });
  }

  Widget _buildModeOption({
    required String value,
    required String label,
    required IconData icon,
    required Color activeColor,
  }) {
    final isSelected = _method == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => _selectMode(value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          decoration: BoxDecoration(
            color: isSelected ? activeColor : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? activeColor : Colors.grey.shade300,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected ? Colors.white : Colors.grey.shade600,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: isSelected ? Colors.white : Colors.grey.shade700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final enteredAmount = _effectiveEnteredAmount;
    final isPartialInput =
        enteredAmount > 0 && enteredAmount < widget.remainingAmount - 0.01;
    final balanceAfterThis =
        (widget.remainingAmount - enteredAmount).clamp(0, double.infinity);

    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Collect Payment — Due #${widget.dueNumber}',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: widget.paidSoFar > 0
                  ? AppTheme.errorColor.withValues(alpha: 0.06)
                  : AppTheme.primaryColor.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                if (widget.paidSoFar > 0) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Total Due', style: TextStyle(fontSize: 12.5, color: Colors.grey)),
                      Text(
                        Formatters.currency(widget.totalDueAmount),
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Already Paid', style: TextStyle(fontSize: 12.5, color: Colors.grey)),
                      Text(
                        Formatters.currency(widget.paidSoFar),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: AppTheme.successColor,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 14),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      widget.paidSoFar > 0 ? 'Remaining Balance' : 'Due Amount',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      Formatters.currency(widget.remainingAmount),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: widget.paidSoFar > 0
                            ? AppTheme.errorColor
                            : AppTheme.primaryColor,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // ── Payment method selector ───────────────────────────────────────
          Row(
            children: [
              _buildModeOption(
                value: 'CASH',
                label: 'Cash',
                icon: Icons.payments_outlined,
                activeColor: Colors.green.shade600,
              ),
              const SizedBox(width: 8),
              _buildModeOption(
                value: 'BANK_TRANSFER',
                label: 'Account / UPI',
                icon: Icons.account_balance_outlined,
                activeColor: Colors.blue.shade600,
              ),
              const SizedBox(width: 8),
              _buildModeOption(
                value: 'SPLIT',
                label: 'Both',
                icon: Icons.call_split_rounded,
                activeColor: AppTheme.primaryColor,
              ),
            ],
          ),
          const SizedBox(height: 14),
          // ── Editable Paying Amount (Single or Split Cash + Account) ───────
          if (_method == 'SPLIT') ...[
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _cashAmountController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 15),
                    decoration: InputDecoration(
                      labelText: 'Cash in Bag (₹)',
                      prefixIcon: Icon(Icons.payments_outlined,
                          size: 18, color: Colors.green.shade700),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _accountAmountController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 15),
                    decoration: InputDecoration(
                      labelText: 'In Account (₹)',
                      prefixIcon: Icon(Icons.account_balance_outlined,
                          size: 18, color: Colors.blue.shade700),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total Paid for Due:',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textDark,
                    ),
                  ),
                  Text(
                    Formatters.currency(enteredAmount),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ],
              ),
            ),
          ] else
            TextField(
              controller: _amountController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              decoration: InputDecoration(
                labelText: _method == 'CASH'
                    ? 'Cash Paying Amount (₹) *'
                    : 'Account / UPI Amount (₹) *',
                prefixIcon: const Icon(Icons.currency_rupee, size: 20),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
              ),
            ),
          if (isPartialInput) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.errorColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppTheme.errorColor.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded,
                      size: 16, color: AppTheme.errorColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Partial payment — Balance ${Formatters.currency(balanceAfterThis)} will stay overdue until fully paid.',
                      style: const TextStyle(
                        color: AppTheme.errorColor,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          // ── Payment date picker ───────────────────────────────────────────
          GestureDetector(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _paidDate,
                firstDate: DateTime(2020),
                lastDate: DateTime.now().add(const Duration(days: 365)),
                helpText: 'Select Paid Date',
              );
              if (picked != null) setState(() => _paidDate = picked);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade400),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 18,
                    color: AppTheme.primaryColor,
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'Paid Date',
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                  const Spacer(),
                  Text(
                    '${_paidDate.day.toString().padLeft(2, '0')}/${_paidDate.month.toString().padLeft(2, '0')}/${_paidDate.year}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_drop_down, color: Colors.grey),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            height: 52,
            decoration: BoxDecoration(
              gradient: AppTheme.accentGradient,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryColor.withValues(alpha: 0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                    onTap: _isProcessing
                    ? null
                    : () async {
                        final num payAmt;
                        final num cashAmt;
                        final num accAmt;
                        if (_method == 'SPLIT') {
                          cashAmt = num.tryParse(_cashAmountController.text.trim()) ?? 0;
                          accAmt = num.tryParse(_accountAmountController.text.trim()) ?? 0;
                          if (cashAmt < 0 || accAmt < 0 || (cashAmt + accAmt) <= 0) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Please enter valid Cash and/or Account amounts'),
                                backgroundColor: AppTheme.errorColor,
                              ),
                            );
                            return;
                          }
                          payAmt = cashAmt + accAmt;
                        } else {
                          final entered = num.tryParse(_amountController.text.trim());
                          if (entered == null || entered <= 0) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Please enter a valid payment amount'),
                                backgroundColor: AppTheme.errorColor,
                              ),
                            );
                            return;
                          }
                          payAmt = entered;
                          cashAmt = _method == 'CASH' ? entered : 0;
                          accAmt = _method == 'BANK_TRANSFER' ? entered : 0;
                        }
                        setState(() => _isProcessing = true);
                        try {
                          final paymentService = PaymentService();
                          if (_method == 'SPLIT') {
                            await paymentService.collectSplitPayment(
                              dueId: widget.dueId,
                              cashAmount: cashAmt,
                              accountAmount: accAmt,
                              upiRefNumber: _refController.text.isNotEmpty
                                  ? _refController.text
                                  : null,
                              paidAt: _paidDate,
                            );
                          } else {
                            final initiated = await paymentService.initiatePayment(
                              dueId: widget.dueId,
                              method: _method,
                              amount: payAmt,
                            );
                            await paymentService.confirmPayment(
                              initiated.payment.id,
                              upiRefNumber: _refController.text.isNotEmpty
                                  ? _refController.text
                                  : null,
                              paidAt: _paidDate,
                            );
                          }
                          ref.invalidate(loanDetailProvider(widget.loanId));
                          ref.invalidate(adminLoanListProvider);
                          ref.invalidate(customerListProvider);
                          ref.invalidate(adminSummaryProvider);
                          ref.invalidate(upcomingDuesProvider);
                          ref.invalidate(overdueDuesProvider);
                          ref.invalidate(todaysDuesProvider);
                          ref.invalidate(duesByCustomerProvider);
                          ref.invalidate(closedLoanListProvider);
                          if (context.mounted) {
                            Navigator.pop(context);
                            final remAfter = widget.remainingAmount - payAmt;
                            final modeSummary = _method == 'SPLIT'
                                ? 'Cash ${Formatters.currency(cashAmt)} + Account ${Formatters.currency(accAmt)}'
                                : '${_method == 'CASH' ? 'Cash' : 'UPI'} • ${Formatters.currency(payAmt)}';
                            final msg = remAfter > 0.01
                                ? 'Partial Payment Recorded! $modeSummary (Bal: ${Formatters.currency(remAfter)})'
                                : 'Payment Confirmed! $modeSummary';
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(msg),
                                backgroundColor: remAfter > 0.01
                                    ? AppTheme.errorColor
                                    : AppTheme.successColor,
                                duration: const Duration(seconds: 4),
                              ),
                            );
                          }
                        } catch (e) {
                          if (mounted) setState(() => _isProcessing = false);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(e.toString()),
                                backgroundColor: AppTheme.errorColor,
                              ),
                            );
                          }
                        }
                      },
                child: Center(
                  child: _isProcessing
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Confirm Payment Received',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}
