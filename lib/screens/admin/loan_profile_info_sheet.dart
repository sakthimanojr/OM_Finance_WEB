import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/customer_model.dart';
import '../../models/loan_model.dart';

String? _pickText(String? primary, String? fallback) {
  final p = primary?.trim();
  if (p != null && p.isNotEmpty) return p;
  final f = fallback?.trim();
  if (f != null && f.isNotEmpty) return f;
  return null;
}

String? _formatAadhaar({String? full, String? last4}) {
  final clean = (full ?? '').replaceAll(RegExp(r'\s+'), '');
  if (clean.length == 12) {
    return '${clean.substring(0, 4)} ${clean.substring(4, 8)} ${clean.substring(8, 12)}';
  }
  if (clean.isNotEmpty) return clean;
  final l4 = last4?.trim();
  if (l4 != null && l4.isNotEmpty) return 'XXXX XXXX $l4';
  return null;
}

Future<void> showLoanProfileInfoSheet(
  BuildContext context, {
  Loan? loan,
  Customer? customer,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      expand: false,
      builder: (_, scrollController) {
        final name = _pickText(loan?.customerName, customer?.name);
        final phone = _pickText(loan?.customerPhone, customer?.phone);
        final fatherName = _pickText(loan?.fatherName, customer?.fatherName);
        final address = _pickText(loan?.address, customer?.address);
        final aadhaar = _formatAadhaar(
          full: _pickText(loan?.aadhaar, customer?.aadhaarFull),
          last4: _pickText(loan?.aadhaarLast4, customer?.aadhaarLast4),
        );
        final pan = _pickText(loan?.pan, customer?.pan);
        final guarantorName =
            _pickText(loan?.guarantorName, customer?.guarantorName);
        final guarantorPhone =
            _pickText(loan?.guarantorPhone, customer?.guarantorPhone);
        final email = _pickText(loan?.customerEmail, customer?.email);
        final occupation = _pickText(loan?.occupation, customer?.occupation);
        final monthlyIncome = loan?.monthlyIncome ?? customer?.monthlyIncome;
        final emergencyContact =
            _pickText(loan?.emergencyContact, customer?.emergencyContact);

        final isHighValue = loan?.type == AppConstants.loanHighValue;
        final isBank = loan != null &&
            loan.disbursementMethod.toUpperCase().contains('BANK');
        final upfrontDeduction = loan != null && !isHighValue
            ? (loan.principal - loan.disbursedAmount).clamp(0, double.infinity)
            : 0;

        return Column(
          children: [
            const SizedBox(height: 12),
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.info_outline_rounded,
                      color: AppTheme.primaryColor,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Complete Profile Details',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textDark,
                          ),
                        ),
                        if (loan?.loanNumber != null || name != null)
                          Text(
                            [
                              if (name != null) name,
                              if (loan?.loanNumber != null)
                                'Loan #${loan!.loanNumber}',
                            ].join(' • '),
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.all(20),
                children: [
                  _SectionCard(
                    title: 'Borrower Details',
                    icon: Icons.person_outline,
                    iconColor: AppTheme.primaryColor,
                    rows: [
                      _InfoEntry('Borrower Full Name', name),
                      _InfoEntry('Mobile Number', phone),
                      _InfoEntry('Father / Husband Name', fatherName),
                      _InfoEntry('Residential Address', address),
                      _InfoEntry('Aadhaar Number', aadhaar),
                      _InfoEntry('PAN Number', pan),
                      _InfoEntry('Guarantor Name', guarantorName),
                      _InfoEntry('Guarantor Phone', guarantorPhone),
                      if (email != null) _InfoEntry('Email', email),
                      if (occupation != null)
                        _InfoEntry('Occupation', occupation),
                      if (monthlyIncome != null)
                        _InfoEntry(
                          'Monthly Income',
                          Formatters.currency(monthlyIncome),
                        ),
                      if (emergencyContact != null)
                        _InfoEntry('Emergency Contact', emergencyContact),
                      _InfoEntry('App Login User ID', phone),
                    ],
                  ),
                  if (loan != null) ...[
                    const SizedBox(height: 16),
                    _SectionCard(
                      title: 'Loan & Disbursal Details',
                      icon: Icons.monetization_on_outlined,
                      iconColor: AppTheme.accentColor,
                      rows: [
                        _InfoEntry(
                          'Loan Number',
                          loan.loanNumber != null
                              ? 'Loan #${loan.loanNumber}'
                              : null,
                        ),
                        _InfoEntry(
                          'Loan Type',
                          loan.type == AppConstants.loanMonthly
                              ? 'Monthly EMI'
                              : loan.type.replaceAll('_', ' '),
                        ),
                        _InfoEntry('Status', loan.status),
                        _InfoEntry(
                          'Principal Amount',
                          Formatters.currency(loan.principal),
                        ),
                        _InfoEntry(
                          isHighValue ? 'Monthly Interest Rate' : 'Interest Rate',
                          '${loan.interestRate}%',
                        ),
                        if (!isHighValue || loan.agreementFee > 0)
                          _InfoEntry(
                            'Agreement Fee',
                            Formatters.currency(loan.agreementFee),
                          ),
                        _InfoEntry(
                          isHighValue
                              ? 'Tenure'
                              : (loan.type == AppConstants.loanWeekly
                                  ? 'Number of Weeks'
                                  : 'Number of Months'),
                          isHighValue
                              ? 'Open-ended (Monthly Interest)'
                              : (loan.termCount != null
                                  ? '${loan.termCount} ${loan.type == AppConstants.loanWeekly ? 'Weeks' : 'Months'}'
                                  : null),
                        ),
                        if (loan.installmentAmount != null)
                          _InfoEntry(
                            isHighValue
                                ? 'Monthly Interest Due'
                                : 'Installment Amount',
                            Formatters.currency(loan.installmentAmount),
                          ),
                        if (!isHighValue)
                          _InfoEntry(
                            'Upfront Deduction (Interest + Fee)',
                            Formatters.currency(upfrontDeduction),
                          ),
                        _InfoEntry(
                          'Disbursed Amount',
                          Formatters.currency(loan.disbursedAmount),
                        ),
                        _InfoEntry(
                          'Giving Money From',
                          isBank
                              ? 'Cash in Account (Bank Transfer / UPI)'
                              : 'Cash in Bag (Hand Cash)',
                        ),
                        _InfoEntry(
                          'Start Date',
                          Formatters.date(loan.startDate),
                        ),
                        _InfoEntry(
                          'End Date',
                          loan.endDate != null
                              ? Formatters.date(loan.endDate)
                              : 'No fixed end date',
                        ),
                        _InfoEntry(
                          'Total Collected',
                          Formatters.currency(loan.totalCollection),
                        ),
                        _InfoEntry(
                          'Outstanding',
                          Formatters.currency(loan.outstandingAmount),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _InfoEntry {
  const _InfoEntry(this.label, this.value);
  final String label;
  final String? value;
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.rows,
  });

  final String title;
  final IconData icon;
  final Color iconColor;
  final List<_InfoEntry> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textDark,
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          ...rows.map((entry) {
            final hasValue = entry.value != null && entry.value!.trim().isNotEmpty;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 5.5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 5,
                    child: Text(
                      entry.label,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 6,
                    child: Text(
                      hasValue ? entry.value! : 'Not provided',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: hasValue ? FontWeight.w600 : FontWeight.w400,
                        color: hasValue
                            ? AppTheme.textDark
                            : Colors.grey.shade400,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
