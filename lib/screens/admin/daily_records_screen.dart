import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/custom_buttons.dart';
import '../../services/daily_record_service.dart';

class DailyRecordsScreen extends StatefulWidget {
  const DailyRecordsScreen({super.key});

  @override
  State<DailyRecordsScreen> createState() => _DailyRecordsScreenState();
}

class _DailyRecordsScreenState extends State<DailyRecordsScreen> {
  final DailyRecordService _service = DailyRecordService();

  DateTime _selectedDate = DateTime.now();
  bool _isLoading = false;
  bool _isSaving = false;
  String? _error;
  Map<String, dynamic>? _record;

  // UI state
  bool _billIncomeExpanded = false;
  bool _otherIncomeExpanded = false;
  bool _expensesExpanded = false;

  // Minimum browsable date — no history before Dec 1 2026
  static final DateTime _minDate = DateTime(2026, 12, 1);

  // Editable controllers
  final _openingBalanceBagCtrl = TextEditingController();
  final _openingBalanceBankCtrl = TextEditingController();
  final List<_LedgerEntryItem> _otherIncomeItems = [];
  final List<_LedgerEntryItem> _expenseItems = [];
  final _notesCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadRecord();
  }

  void _disposeEntryList(List<_LedgerEntryItem> items) {
    for (final item in items) {
      item.dispose();
    }
    items.clear();
  }

  @override
  void dispose() {
    _openingBalanceBagCtrl.dispose();
    _openingBalanceBankCtrl.dispose();
    _disposeEntryList(_otherIncomeItems);
    _disposeEntryList(_expenseItems);
    _notesCtrl.dispose();
    super.dispose();
  }

  String _dateKey(DateTime d) {
    final y = d.year;
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  Future<void> _loadRecord() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await _service.getRecord(_dateKey(_selectedDate));
      _populateControllers(data);
      setState(() {
        _record = data;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  void _populateControllers(Map<String, dynamic> data) {
    double bagOpening = (data['openingBalanceBag'] as num? ?? 0).toDouble();
    double bankOpening = (data['openingBalanceBank'] as num? ?? 0).toDouble();
    if (bagOpening == 0 && bankOpening == 0 && (data['openingBalance'] as num? ?? 0) > 0) {
      bagOpening = (data['openingBalance'] as num).toDouble();
    }

    // For today's record, if still 0 and no previous day closing,
    // pre-fill the one-time known opening balances (Nov 30 2026 starting balance).
    // The user can always override these values before saving.
    final prevClosing = (data['previousDayClosing'] as num? ?? 0).toDouble();
    final isToday = _isToday(_selectedDate);
    final isSaved = data['isSaved'] as bool? ?? false;
    if (isToday && !isSaved && bagOpening == 0 && bankOpening == 0 && prevClosing == 0) {
      bagOpening = 44460;
      bankOpening = 84850;
    }

    _openingBalanceBagCtrl.text = bagOpening.toStringAsFixed(2);
    _openingBalanceBankCtrl.text = bankOpening.toStringAsFixed(2);

    _disposeEntryList(_otherIncomeItems);
    final rawIncomes = data['otherIncomeDetails'] as List<dynamic>?;
    if (rawIncomes != null && rawIncomes.isNotEmpty) {
      for (final raw in rawIncomes) {
        if (raw is Map) {
          _otherIncomeItems.add(_LedgerEntryItem(
            label: (raw['label'] ?? '').toString(),
            amount: (raw['amount'] as num? ?? 0).toDouble(),
            channel: _normalizeChannel(raw['channel']?.toString()),
          ));
        }
      }
    } else {
      final inc1Label = data['otherIncome1Label'] as String? ?? '';
      final inc1Amt = (data['otherIncome1Amount'] as num? ?? 0).toDouble();
      final inc2Label = data['otherIncome2Label'] as String? ?? '';
      final inc2Amt = (data['otherIncome2Amount'] as num? ?? 0).toDouble();
      if (inc1Amt > 0 || inc1Label.isNotEmpty) {
        _otherIncomeItems.add(_LedgerEntryItem(
          label: inc1Label,
          amount: inc1Amt,
          channel: 'BAG',
        ));
      }
      if (inc2Amt > 0 || inc2Label.isNotEmpty) {
        _otherIncomeItems.add(_LedgerEntryItem(
          label: inc2Label,
          amount: inc2Amt,
          channel: 'ACCOUNT',
        ));
      }
    }
    if (_otherIncomeItems.isEmpty) {
      _otherIncomeItems.add(_LedgerEntryItem(channel: 'BAG'));
    }

    _disposeEntryList(_expenseItems);
    final rawExpenses = data['expensesDetails'] as List<dynamic>?;
    if (rawExpenses != null && rawExpenses.isNotEmpty) {
      for (final raw in rawExpenses) {
        if (raw is Map) {
          _expenseItems.add(_LedgerEntryItem(
            label: (raw['label'] ?? '').toString(),
            amount: (raw['amount'] as num? ?? 0).toDouble(),
            channel: _normalizeChannel(raw['channel']?.toString()),
          ));
        }
      }
    } else {
      final bagExpenses =
          (data['expensesBag'] as num? ?? data['expenses'] as num? ?? 0).toDouble();
      final bankExpenses = (data['expensesBank'] as num? ?? 0).toDouble();
      if (bagExpenses > 0) {
        _expenseItems.add(_LedgerEntryItem(
          label: 'Cash Expense',
          amount: bagExpenses,
          channel: 'BAG',
        ));
      }
      if (bankExpenses > 0) {
        _expenseItems.add(_LedgerEntryItem(
          label: 'Account Expense',
          amount: bankExpenses,
          channel: 'ACCOUNT',
        ));
      }
    }
    if (_expenseItems.isEmpty) {
      _expenseItems.add(_LedgerEntryItem(channel: 'BAG'));
    }

    _notesCtrl.text = data['notes'] as String? ?? '';
  }

  static String _normalizeChannel(String? ch) {
    final s = (ch ?? '').toUpperCase();
    return (s == 'ACCOUNT' || s == 'BANK' || s == 'BANK_TRANSFER') ? 'ACCOUNT' : 'BAG';
  }

  ({double bag, double bank}) _sumByChannel(List<_LedgerEntryItem> items) {
    double bag = 0;
    double bank = 0;
    for (final item in items) {
      if (item.channel == 'ACCOUNT') {
        bank += item.amount;
      } else {
        bag += item.amount;
      }
    }
    return (bag: bag, bank: bank);
  }

  /// Computes the live closing balance breakdown from current form inputs + auto-computed fields
  Map<String, double> _computeBalances() {
    final openingBag = double.tryParse(_openingBalanceBagCtrl.text) ?? 0;
    final openingBank = double.tryParse(_openingBalanceBankCtrl.text) ?? 0;

    final billIncomeBag =
        (_record?['autoBillIncomeBag'] as num? ?? _record?['autoBillIncome'] as num? ?? 0).toDouble();
    final billIncomeBank =
        (_record?['autoBillIncomeBank'] as num? ?? 0).toDouble();

    final loanIncomeBag =
        (_record?['loansGivenIncomeBag'] as num? ?? _record?['loansGivenIncome'] as num? ?? 0).toDouble();
    final loanIncomeBank =
        (_record?['loansGivenIncomeBank'] as num? ?? 0).toDouble();

    final loanPrincipalBag =
        (_record?['loansGivenPrincipalBag'] as num? ?? _record?['loansGivenPrincipal'] as num? ?? 0).toDouble();
    final loanPrincipalBank =
        (_record?['loansGivenPrincipalBank'] as num? ?? 0).toDouble();

    final otherIncomeSums = _sumByChannel(_otherIncomeItems);
    final otherIncomeBag = otherIncomeSums.bag;
    final otherIncomeBank = otherIncomeSums.bank;

    final expenseSums = _sumByChannel(_expenseItems);
    final expensesBag = expenseSums.bag;
    final expensesBank = expenseSums.bank;

    final closingBag = openingBag + billIncomeBag + loanIncomeBag + otherIncomeBag - loanPrincipalBag - expensesBag;
    final closingBank = openingBank + billIncomeBank + loanIncomeBank + otherIncomeBank - loanPrincipalBank - expensesBank;
    final totalClosing = closingBag + closingBank;

    return {
      'openingBag': openingBag,
      'openingBank': openingBank,
      'totalOpening': openingBag + openingBank,
      'billIncomeBag': billIncomeBag,
      'billIncomeBank': billIncomeBank,
      'totalBillIncome': billIncomeBag + billIncomeBank,
      'loanIncomeBag': loanIncomeBag,
      'loanIncomeBank': loanIncomeBank,
      'totalLoanIncome': loanIncomeBag + loanIncomeBank,
      'loanPrincipalBag': loanPrincipalBag,
      'loanPrincipalBank': loanPrincipalBank,
      'totalLoanPrincipal': loanPrincipalBag + loanPrincipalBank,
      'expensesBag': expensesBag,
      'expensesBank': expensesBank,
      'totalExpenses': expensesBag + expensesBank,
      'otherIncome1': otherIncomeBag,
      'otherIncome2': otherIncomeBank,
      'otherIncomeTotal': otherIncomeBag + otherIncomeBank,
      'closingBag': closingBag,
      'closingBank': closingBank,
      'totalClosing': totalClosing,
    };
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      final record = _record;
      final openingBag = double.tryParse(_openingBalanceBagCtrl.text) ?? 0;
      final openingBank = double.tryParse(_openingBalanceBankCtrl.text) ?? 0;

      final cleanOtherIncomes = _otherIncomeItems
          .map((e) => e.toJson())
          .where((e) => (e['amount'] as double) > 0 || (e['label'] as String).isNotEmpty)
          .toList();
      final otherSums = _sumByChannel(_otherIncomeItems);
      final bagIncomeLabels = _otherIncomeItems
          .where((e) => e.channel != 'ACCOUNT' && e.labelCtrl.text.trim().isNotEmpty)
          .map((e) => e.labelCtrl.text.trim())
          .join(', ');
      final bankIncomeLabels = _otherIncomeItems
          .where((e) => e.channel == 'ACCOUNT' && e.labelCtrl.text.trim().isNotEmpty)
          .map((e) => e.labelCtrl.text.trim())
          .join(', ');

      final cleanExpenses = _expenseItems
          .map((e) => e.toJson())
          .where((e) => (e['amount'] as double) > 0 || (e['label'] as String).isNotEmpty)
          .toList();
      final expenseSums = _sumByChannel(_expenseItems);

      await _service.saveRecord({
        'date': _dateKey(_selectedDate),
        'openingBalanceBag': openingBag,
        'openingBalanceBank': openingBank,
        'openingBalance': openingBag + openingBank,
        'billIncomeBag': record?['autoBillIncomeBag'] ?? 0,
        'billIncomeBank': record?['autoBillIncomeBank'] ?? 0,
        'billIncome': record?['autoBillIncome'] ?? 0,
        'otherIncome1Label': bagIncomeLabels,
        'otherIncome1Amount': otherSums.bag,
        'otherIncome2Label': bankIncomeLabels,
        'otherIncome2Amount': otherSums.bank,
        'otherIncomeDetails': cleanOtherIncomes,
        'expensesBag': expenseSums.bag,
        'expensesBank': expenseSums.bank,
        'expenses': expenseSums.bag + expenseSums.bank,
        'expensesDetails': cleanExpenses,
        'loansGivenCount': record?['loansGivenCount'] ?? 0,
        'loansGivenPrincipalBag': record?['loansGivenPrincipalBag'] ?? 0,
        'loansGivenPrincipalBank': record?['loansGivenPrincipalBank'] ?? 0,
        'loansGivenPrincipal': record?['loansGivenPrincipal'] ?? 0,
        'loansGivenIncomeBag': record?['loansGivenIncomeBag'] ?? 0,
        'loansGivenIncomeBank': record?['loansGivenIncomeBank'] ?? 0,
        'loansGivenIncome': record?['loansGivenIncome'] ?? 0,
        'loansGivenNetDisbursedBag': record?['loansGivenNetDisbursedBag'] ?? 0,
        'loansGivenNetDisbursedBank': record?['loansGivenNetDisbursedBank'] ?? 0,
        'loansGivenNetDisbursed': record?['loansGivenNetDisbursed'] ?? 0,
        'notes': _notesCtrl.text.trim(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Daily record saved successfully'),
            backgroundColor: AppTheme.successColor,
          ),
        );
        _loadRecord();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Save failed: $e'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: _minDate,
      lastDate: DateTime.now().add(const Duration(days: 1)),
      helpText: 'Select date to view records',
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
      _loadRecord();
    }
  }

  void _changeDay(int delta) {
    final newDate = _selectedDate.add(Duration(days: delta));
    if (newDate.isAfter(DateTime.now().add(const Duration(days: 1)))) return;
    // Don't go before the minimum allowed date
    if (newDate.isBefore(_minDate)) return;
    setState(() => _selectedDate = newDate);
    _loadRecord();
  }

  // ─── UI ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final balances = _computeBalances();

    return Scaffold(
      backgroundColor: AppTheme.surfaceLight,
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxScrolled) => [
          SliverAppBar(
            expandedHeight: 220,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.parallax,
              background: Container(
                decoration: const BoxDecoration(
                  gradient: AppTheme.primaryGradient,
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 40),
                        // Title
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.book_outlined,
                                  color: Colors.white, size: 22),
                            ),
                            const SizedBox(width: 12),
                            const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Daily Daybook',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    )),
                                Text('Cash in Bag & Bank Account',
                                    style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12)),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        // Date Navigation
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _navBtn(
                                  Icons.chevron_left,
                                  _selectedDate.isAtSameMomentAs(_minDate) ||
                                          _selectedDate.isBefore(_minDate)
                                      ? null
                                      : () => _changeDay(-1)),
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: _pickDate,
                                child: Column(
                                  children: [
                                    Text(
                                      _formatDateDisplay(_selectedDate),
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14),
                                    ),
                                    Text(
                                      _isToday(_selectedDate)
                                          ? 'TODAY'
                                          : _isYesterday(_selectedDate)
                                              ? 'YESTERDAY'
                                              : 'TAP TO CHANGE',
                                      style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 10,
                                          letterSpacing: 1),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              _navBtn(Icons.chevron_right,
                                  _isToday(_selectedDate)
                                      ? null
                                      : () => _changeDay(1)),
                              const SizedBox(width: 12),
                              if (!_isToday(_selectedDate))
                                GestureDetector(
                                  onTap: () {
                                    setState(() =>
                                        _selectedDate = DateTime.now());
                                    _loadRecord();
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.25),
                                      borderRadius:
                                          BorderRadius.circular(8),
                                    ),
                                    child: const Text('TODAY',
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700)),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? _buildError()
                : _buildBody(balances),
      ),
    );
  }

  Widget _navBtn(IconData icon, VoidCallback? onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: onTap == null
              ? Colors.transparent
              : Colors.white.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon,
            color: onTap == null ? Colors.white30 : Colors.white, size: 18),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded,
                size: 48, color: AppTheme.errorColor.withValues(alpha: 0.6)),
            const SizedBox(height: 12),
            const Text('Error loading record', style: TextStyle(
                color: AppTheme.errorColor, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(_error ?? '', style: const TextStyle(color: AppTheme.textMuted, fontSize: 12)),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _loadRecord, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(Map<String, double> balances) {
    final record = _record ?? {};
    final isSaved = record['isSaved'] as bool? ?? false;
    final prevClosing = (record['previousDayClosing'] as num? ?? 0).toDouble();
    final prevClosingBag = (record['previousDayClosingBag'] as num? ?? 0).toDouble();
    final prevClosingBank = (record['previousDayClosingBank'] as num? ?? 0).toDouble();

    final billPaymentsCount = (record['paymentsCount'] as num? ?? 0).toInt();
    final paymentsList =
        (record['paymentsList'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();

    final loansGivenCount = (record['loansGivenCount'] as num? ?? 0).toInt();
    final loansGivenNetDisbursed =
        (record['loansGivenNetDisbursed'] as num? ?? 0).toDouble();
    final loansGivenList =
        (record['loansGivenList'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Save status badge
        _buildSaveStatusBadge(isSaved, record['updatedAt']),
        const SizedBox(height: 12),

        // ─── Closing Balance Card (with Bag & Bank breakdown) ───────────────
        _buildClosingBalanceCard(balances),
        const SizedBox(height: 16),

        // ─── Opening Balance ─────────────────────────────────────────────
        _buildSectionHeader(Icons.account_balance_wallet_outlined,
            'Opening Balance', Colors.indigo),
        const SizedBox(height: 8),
        _buildInputCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Previous Day Closing: Total ${Formatters.currency(prevClosing)} (Bag: ${Formatters.currency(prevClosingBag)} • Account: ${Formatters.currency(prevClosingBank)})',
                      style: const TextStyle(
                          color: AppTheme.textMuted, fontSize: 11.5),
                    ),
                  ),
                  if ((record['hasPreviousDay'] as bool? ?? false) &&
                      (((balances['openingBag'] ?? 0) - prevClosingBag).abs() > 0.01 ||
                          ((balances['openingBank'] ?? 0) - prevClosingBank).abs() > 0.01))
                    TextButton.icon(
                      onPressed: () {
                        setState(() {
                          _openingBalanceBagCtrl.text = prevClosingBag.toStringAsFixed(2);
                          _openingBalanceBankCtrl.text = prevClosingBank.toStringAsFixed(2);
                        });
                      },
                      icon: const Icon(Icons.sync_rounded, size: 14),
                      label: const Text('Use Yesterday', style: TextStyle(fontSize: 11)),
                      style: TextButton.styleFrom(
                        minimumSize: Size.zero,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _buildTextField(
                      controller: _openingBalanceBagCtrl,
                      label: 'Cash in Bag (₹)',
                      icon: Icons.wallet_outlined,
                      isNumeric: true,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildTextField(
                      controller: _openingBalanceBankCtrl,
                      label: 'Cash in Account (₹)',
                      icon: Icons.account_balance_outlined,
                      isNumeric: true,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Total Opening: ${Formatters.currency(balances['totalOpening'] ?? 0)}',
                  style: const TextStyle(
                    color: AppTheme.textDark,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // ─── Incomes ─────────────────────────────────────────────────────
        _buildSectionHeader(Icons.trending_up_rounded, 'Incomes (+)', AppTheme.successColor),
        const SizedBox(height: 8),

        // Bill Income - Auto computed
        _buildInputCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppTheme.successColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.payments_outlined,
                        color: AppTheme.successColor, size: 16),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Today\'s Bill Income',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: AppTheme.textDark)),
                        Text('Money from hand → Bag, Bank transfer → Account',
                            style: TextStyle(
                                color: AppTheme.textMuted, fontSize: 11)),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        Formatters.currency(balances['totalBillIncome'] ?? 0),
                        style: const TextStyle(
                            color: AppTheme.successColor,
                            fontWeight: FontWeight.w800,
                            fontSize: 16),
                      ),
                      Text(
                        'Bag: ${Formatters.currency(balances['billIncomeBag'] ?? 0)} • Account: ${Formatters.currency(balances['billIncomeBank'] ?? 0)}',
                        style: const TextStyle(
                            color: AppTheme.textMuted, fontSize: 10.5),
                      ),
                    ],
                  ),
                ],
              ),
              if (paymentsList.isNotEmpty) ...[
                const SizedBox(height: 10),
                InkWell(
                  onTap: () => setState(() => _billIncomeExpanded = !_billIncomeExpanded),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppTheme.successColor.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Text('Payment Details',
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                                color: AppTheme.textMuted)),
                        const SizedBox(width: 6),
                        Text(
                          '$billPaymentsCount payments',
                          style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
                        ),
                        const Spacer(),
                        Icon(
                          _billIncomeExpanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          color: AppTheme.textMuted,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ),
                if (_billIncomeExpanded) ...[
                  const SizedBox(height: 8),
                  ...paymentsList.map((p) => _buildPaymentItem(p)),
                ],
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Other Incomes (collapsible like Bill Income, with + button to add multiple)
        _buildChannelEntrySection(
          title: 'Other Incomes',
          subtitle: 'Select Cash in Bag or Account where money came',
          detailsTitle: 'Income Details',
          icon: Icons.add_circle_outline,
          accentColor: AppTheme.successColor,
          items: _otherIncomeItems,
          bagTotal: balances['otherIncome1'] ?? 0,
          bankTotal: balances['otherIncome2'] ?? 0,
          isExpense: false,
          isExpanded: _otherIncomeExpanded,
          onToggleExpand: () =>
              setState(() => _otherIncomeExpanded = !_otherIncomeExpanded),
          onAddPressed: () {
            setState(() {
              final hasOnlyBlankRow = _otherIncomeItems.length == 1 &&
                  _otherIncomeItems.first.amount == 0 &&
                  _otherIncomeItems.first.labelCtrl.text.trim().isEmpty;
              if (_otherIncomeExpanded || !hasOnlyBlankRow) {
                _otherIncomeItems.add(_LedgerEntryItem(channel: 'BAG'));
              }
              _otherIncomeExpanded = true;
            });
          },
          sourceLabel: 'Came into:',
          descriptionHint: 'Income source (e.g. dhanush vv)',
        ),
        const SizedBox(height: 16),

        // ─── Outflows ─────────────────────────────────────────────────────
        _buildSectionHeader(Icons.trending_down_rounded, 'Outflows (-)', AppTheme.errorColor),
        const SizedBox(height: 8),

        // Loans Given
        _buildInputCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.handshake_outlined,
                        color: AppTheme.primaryColor, size: 16),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Loans Given Today',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: AppTheme.textDark)),
                        Text('Upfront interest is credited into the same source',
                            style: TextStyle(
                                color: AppTheme.textMuted, fontSize: 11)),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '- ${Formatters.currency(balances['totalLoanPrincipal'] ?? 0)}',
                        style: const TextStyle(
                            color: AppTheme.errorColor,
                            fontWeight: FontWeight.w800,
                            fontSize: 15),
                      ),
                      Text(
                        '+ ${Formatters.currency(balances['totalLoanIncome'] ?? 0)} upfront',
                        style: const TextStyle(
                            color: AppTheme.successColor, fontSize: 11),
                      ),
                    ],
                  ),
                ],
              ),
              if (loansGivenCount > 0) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _loanSummaryChip(
                        '$loansGivenCount loan${loansGivenCount != 1 ? 's' : ''}',
                        Colors.blue),
                    _loanSummaryChip(
                        'Bag: -${Formatters.currency(balances['loanPrincipalBag'] ?? 0)} (+${Formatters.currency(balances['loanIncomeBag'] ?? 0)})',
                        Colors.teal),
                    _loanSummaryChip(
                        'Account: -${Formatters.currency(balances['loanPrincipalBank'] ?? 0)} (+${Formatters.currency(balances['loanIncomeBank'] ?? 0)})',
                        Colors.indigo),
                  ],
                ),
                const SizedBox(height: 10),
                const Divider(),
                const Text('Loan Details & Disbursal Sources',
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        color: AppTheme.textMuted)),
                const SizedBox(height: 6),
                ...loansGivenList.map((l) => _buildLoanGivenItem(l)),
              ] else
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'No loans disbursed today',
                    style: TextStyle(
                        color: AppTheme.textMuted.withValues(alpha: 0.7),
                        fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Day-to-day Expenses (collapsible like Bill Income, with + button to add multiple)
        _buildChannelEntrySection(
          title: 'Day-to-Day Expenses',
          subtitle: 'Select Cash in Bag or Account from which money was spent',
          detailsTitle: 'Expense Details',
          icon: Icons.receipt_long_outlined,
          accentColor: AppTheme.errorColor,
          items: _expenseItems,
          bagTotal: balances['expensesBag'] ?? 0,
          bankTotal: balances['expensesBank'] ?? 0,
          isExpense: true,
          isExpanded: _expensesExpanded,
          onToggleExpand: () =>
              setState(() => _expensesExpanded = !_expensesExpanded),
          onAddPressed: () {
            setState(() {
              final hasOnlyBlankRow = _expenseItems.length == 1 &&
                  _expenseItems.first.amount == 0 &&
                  _expenseItems.first.labelCtrl.text.trim().isEmpty;
              if (_expensesExpanded || !hasOnlyBlankRow) {
                _expenseItems.add(_LedgerEntryItem(channel: 'BAG'));
              }
              _expensesExpanded = true;
            });
          },
          sourceLabel: 'Spent from:',
          descriptionHint: 'Expense reason (e.g. Petrol, Tea)',
        ),
        const SizedBox(height: 16),

        // ─── Summary Breakdown (Bag & Account Table) ──────────────────────
        _buildSummaryCard(balances),
        const SizedBox(height: 16),

        // Notes
        _buildInputCard(
          child: _buildTextField(
            controller: _notesCtrl,
            label: 'Notes / Remarks (Optional)',
            icon: Icons.note_outlined,
            maxLines: 3,
          ),
        ),
        const SizedBox(height: 20),

        // Save Button
        AnimatedGradientButton(
          onPressed: _isSaving ? null : _save,
          isLoading: _isSaving,
          gradient: AppTheme.primaryGradient,
          child: const Text(
            'Save Daily Record',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 40),
      ],
    );
  }

  Widget _buildSaveStatusBadge(bool isSaved, dynamic updatedAt) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: isSaved
                ? AppTheme.successColor.withValues(alpha: 0.12)
                : AppTheme.warningColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isSaved ? Icons.check_circle_rounded : Icons.edit_note_rounded,
                size: 12,
                color: isSaved ? AppTheme.successColor : AppTheme.warningColor,
              ),
              const SizedBox(width: 4),
              Text(
                isSaved ? 'Saved Record' : 'Draft — Not Saved',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isSaved ? AppTheme.successColor : AppTheme.warningColor,
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        if (isSaved && updatedAt != null)
          Text(
            'Saved at ${_formatTime(updatedAt.toString())}',
            style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
          ),
      ],
    );
  }

  Widget _buildClosingBalanceCard(Map<String, double> balances) {
    final closingTotal = balances['totalClosing'] ?? 0;
    final closingBag = balances['closingBag'] ?? 0;
    final closingBank = balances['closingBank'] ?? 0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: closingTotal >= 0
              ? [const Color(0xFF1B5E20), const Color(0xFF2E7D32)]
              : [const Color(0xFFB71C1C), const Color(0xFFC62828)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: (closingTotal >= 0 ? AppTheme.successColor : AppTheme.errorColor).withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.account_balance_rounded, color: Colors.white70, size: 16),
              const SizedBox(width: 6),
              const Text('Total Cash In-Hand', style: TextStyle(color: Colors.white70, fontSize: 12)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _formatDateDisplay(_selectedDate),
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            Formatters.currency(closingTotal),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          const Divider(color: Colors.white24, height: 1),
          const SizedBox(height: 12),
          // Dual classification pills
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.wallet_outlined, color: Colors.white70, size: 14),
                          SizedBox(width: 4),
                          Text('Cash in Bag', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        Formatters.currency(closingBag),
                        style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      const Text('Hand Cash', style: TextStyle(color: Colors.white54, fontSize: 9.5)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.account_balance_outlined, color: Colors.white70, size: 14),
                          SizedBox(width: 4),
                          Text('Cash in Account', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        Formatters.currency(closingBank),
                        style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      const Text('Bank / Online', style: TextStyle(color: Colors.white54, fontSize: 9.5)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(Map<String, double> b) {
    final openingBag = b['openingBag'] ?? 0;
    final openingBank = b['openingBank'] ?? 0;
    final totalOpening = b['totalOpening'] ?? 0;

    final billIncomeBag = b['billIncomeBag'] ?? 0;
    final billIncomeBank = b['billIncomeBank'] ?? 0;
    final totalBillIncome = b['totalBillIncome'] ?? 0;

    final loanIncomeBag = b['loanIncomeBag'] ?? 0;
    final loanIncomeBank = b['loanIncomeBank'] ?? 0;
    final totalLoanIncome = b['totalLoanIncome'] ?? 0;

    final otherIncome1 = b['otherIncome1'] ?? 0;
    final otherIncome2 = b['otherIncome2'] ?? 0;

    final loanPrincipalBag = b['loanPrincipalBag'] ?? 0;
    final loanPrincipalBank = b['loanPrincipalBank'] ?? 0;
    final totalLoanPrincipal = b['totalLoanPrincipal'] ?? 0;

    final expensesBag = b['expensesBag'] ?? 0;
    final expensesBank = b['expensesBank'] ?? 0;
    final totalExpenses = b['totalExpenses'] ?? 0;

    final totalIncome = totalBillIncome + totalLoanIncome + otherIncome1 + otherIncome2;
    final totalOutflow = totalLoanPrincipal + totalExpenses;

    final closingBag = b['closingBag'] ?? 0;
    final closingBank = b['closingBank'] ?? 0;
    final totalClosing = b['totalClosing'] ?? 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.buttonBlack,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Cash Flow Summary',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white12,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text('Bag & Account Classified', style: TextStyle(color: Colors.white60, fontSize: 9.5)),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Opening
          _summaryRowWithBreakdown(
            label: 'Opening Balance',
            total: totalOpening,
            bag: openingBag,
            bank: openingBank,
            color: Colors.white,
          ),

          // Bill Income
          _summaryRowWithBreakdown(
            label: '+ Bill Income',
            total: totalBillIncome,
            bag: billIncomeBag,
            bank: billIncomeBank,
            color: AppTheme.successColor,
          ),

          // Loan Upfront Income
          _summaryRowWithBreakdown(
            label: '+ Loan Upfront Income',
            total: totalLoanIncome,
            bag: loanIncomeBag,
            bank: loanIncomeBank,
            color: AppTheme.successColor,
          ),

          // Other Incomes
          _summaryRowWithBreakdown(
            label: '+ Other Incomes',
            total: otherIncome1 + otherIncome2,
            bag: otherIncome1,
            bank: otherIncome2,
            color: AppTheme.successColor,
          ),

          // Loans Given Principal
          _summaryRowWithBreakdown(
            label: '− Loans Given (Principal)',
            total: totalLoanPrincipal,
            bag: loanPrincipalBag,
            bank: loanPrincipalBank,
            color: AppTheme.errorColor,
            isNegative: true,
          ),

          // Expenses
          _summaryRowWithBreakdown(
            label: '− Day Expenses',
            total: totalExpenses,
            bag: expensesBag,
            bank: expensesBank,
            color: AppTheme.errorColor,
            isNegative: true,
          ),

          const Divider(color: Colors.white24, height: 16),
          _summaryRow('Total Day Inflows', totalIncome, AppTheme.successColor, isTotal: false),
          _summaryRow('Total Day Outflows', totalOutflow, AppTheme.errorColor, isTotal: false, isNegative: true),
          const Divider(color: Colors.white24, height: 16),

          // Final Total
          _summaryRow(
            '= Total In-Hand',
            totalClosing,
            totalClosing >= 0 ? AppTheme.accentLime : AppTheme.errorColor,
            isTotal: true,
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(Icons.wallet, size: 13, color: AppTheme.accentLime),
                      const SizedBox(width: 4),
                      Text('Bag: ${Formatters.currency(closingBag)}',
                          style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      const Icon(Icons.account_balance, size: 13, color: Colors.lightBlueAccent),
                      const SizedBox(width: 4),
                      Text('Account: ${Formatters.currency(closingBank)}',
                          style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRowWithBreakdown({
    required String label,
    required double total,
    required double bag,
    required double bank,
    required Color color,
    bool isNegative = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500),
              ),
              Text(
                isNegative ? '- ${Formatters.currency(total)}' : Formatters.currency(total),
                style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8, top: 2),
            child: Row(
              children: [
                Text(
                  '👜 Bag: ${isNegative && bag > 0 ? "-" : ""}${Formatters.currency(bag)}',
                  style: const TextStyle(color: Colors.white60, fontSize: 10.5, fontWeight: FontWeight.w500),
                ),
                const SizedBox(width: 14),
                Text(
                  '🏦 Account: ${isNegative && bank > 0 ? "-" : ""}${Formatters.currency(bank)}',
                  style: const TextStyle(color: Colors.white60, fontSize: 10.5, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, double amount, Color color,
      {bool isTotal = false, bool isNegative = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                color: isTotal ? Colors.white : Colors.white60,
                fontSize: isTotal ? 13 : 12,
                fontWeight: isTotal ? FontWeight.w700 : FontWeight.w400,
              )),
          Text(
            isNegative
                ? '- ${Formatters.currency(amount)}'
                : Formatters.currency(amount),
            style: TextStyle(
              color: color,
              fontSize: isTotal ? 15 : 12,
              fontWeight: isTotal ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentItem(Map<String, dynamic> p) {
    final channel = p['channel'] as String? ?? (p['method'] == 'BANK_TRANSFER' || p['method'] == 'UPI' ? 'ACCOUNT' : 'BAG');
    final isBank = channel == 'ACCOUNT';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(
            isBank ? Icons.account_balance : Icons.wallet,
            color: isBank ? Colors.lightBlue : AppTheme.successColor,
            size: 13,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '${p['customerName']} · ${p['loanNumber']} · Due #${p['dueNumber']} (${isBank ? "Account" : "Bag"})',
              style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            Formatters.currency(p['amount']),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: isBank ? Colors.lightBlue.shade700 : AppTheme.successColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoanGivenItem(Map<String, dynamic> l) {
    final isBank = (l['disbursementChannel'] == 'ACCOUNT') || (l['disbursementMethod'] != null && l['disbursementMethod'] == 'BANK');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppTheme.surfaceLight,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.person_outline, size: 13, color: AppTheme.textMuted),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    '${l['customerName']} (${l['customerPhone']})',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: AppTheme.textDark),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: isBank ? Colors.indigo.withValues(alpha: 0.12) : AppTheme.primaryColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    isBank ? '🏦 Bank Disbursal' : '👜 Cash in Bag',
                    style: TextStyle(
                        fontSize: 10,
                        color: isBank ? Colors.indigo : AppTheme.primaryColor,
                        fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                _miniChip('Loan: ${l['loanNumber']}', Colors.blueGrey),
                _miniChip(
                    'Principal: ${Formatters.currency(l['principal'])}',
                    AppTheme.errorColor),
                _miniChip(
                    'Upfront Income: ${Formatters.currency(l['upfrontIncome'])}',
                    AppTheme.successColor),
                _miniChip(
                    'Net: ${Formatters.currency(l['disbursedAmount'])}',
                    isBank ? Colors.indigo : Colors.teal),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 10, color: color, fontWeight: FontWeight.w600)),
    );
  }

  Widget _loanSummaryChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 11, color: color, fontWeight: FontWeight.w600)),
    );
  }

  Widget _buildSectionHeader(IconData icon, String title, Color color) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Text(title,
            style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: color,
                letterSpacing: 0.5)),
      ],
    );
  }

  Widget _buildInputCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildChannelEntrySection({
    required String title,
    required String subtitle,
    required String detailsTitle,
    required IconData icon,
    required Color accentColor,
    required List<_LedgerEntryItem> items,
    required double bagTotal,
    required double bankTotal,
    required bool isExpense,
    required bool isExpanded,
    required VoidCallback onToggleExpand,
    required VoidCallback onAddPressed,
    required String sourceLabel,
    required String descriptionHint,
  }) {
    final total = bagTotal + bankTotal;
    final prefix = isExpense ? '- ' : '+ ';
    final activeCount = items
        .where((i) => i.amount > 0 || i.labelCtrl.text.trim().isNotEmpty)
        .length;

    return _buildInputCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: accentColor, size: 16),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: AppTheme.textDark,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(color: AppTheme.textMuted, fontSize: 10.5),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$prefix${Formatters.currency(total)}',
                    style: TextStyle(
                      color: accentColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    'Bag: $prefix${Formatters.currency(bagTotal)} • Account: $prefix${Formatters.currency(bankTotal)}',
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: onAddPressed,
                borderRadius: BorderRadius.circular(20),
                child: Tooltip(
                  message: isExpense ? 'Add expense entry' : 'Add income entry',
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                      border: Border.all(color: accentColor.withValues(alpha: 0.35)),
                    ),
                    child: Icon(Icons.add_rounded, size: 18, color: accentColor),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: onToggleExpand,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Text(
                    detailsTitle,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$activeCount entr${activeCount == 1 ? 'y' : 'ies'}',
                    style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
                  ),
                  const Spacer(),
                  Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: AppTheme.textMuted,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded) ...[
            const SizedBox(height: 10),
            ...List.generate(items.length, (idx) {
              final item = items[idx];
              final isBank = item.channel == 'ACCOUNT';
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceLight,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: _buildTextField(
                            controller: item.labelCtrl,
                            label: descriptionHint,
                            icon: Icons.label_outline,
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildTextField(
                            controller: item.amountCtrl,
                            label: 'Amount (₹)',
                            hintText: '0.00',
                            icon: Icons.currency_rupee,
                            isNumeric: true,
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        if (items.length > 1)
                          IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18, color: Colors.grey),
                            tooltip: 'Remove',
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.only(left: 6),
                            onPressed: () {
                              setState(() {
                                final removed = items.removeAt(idx);
                                removed.dispose();
                              });
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(
                          sourceLabel,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textMuted,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _channelChoiceChip(
                          label: 'Cash in Bag',
                          icon: Icons.wallet_outlined,
                          selected: !isBank,
                          color: Colors.teal,
                          onTap: () => setState(() => item.channel = 'BAG'),
                        ),
                        const SizedBox(width: 6),
                        _channelChoiceChip(
                          label: 'Account',
                          icon: Icons.account_balance_outlined,
                          selected: isBank,
                          color: Colors.indigo,
                          onTap: () => setState(() => item.channel = 'ACCOUNT'),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => items.add(_LedgerEntryItem(channel: 'BAG'))),
                icon: Icon(Icons.add_circle_outline, size: 16, color: accentColor),
                label: Text(
                  isExpense ? 'Add Another Expense' : 'Add Another Income',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: accentColor),
                ),
                style: TextButton.styleFrom(
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _channelChoiceChip({
    required String label,
    required IconData icon,
    required bool selected,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.14) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? color : Colors.grey.shade300,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: selected ? color : AppTheme.textMuted),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? color : AppTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? hintText,
    bool isNumeric = false,
    int maxLines = 1,
    void Function(String)? onChanged,
  }) {
    return TextField(
      controller: controller,
      keyboardType: isNumeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      maxLines: maxLines,
      onChanged: onChanged,
      style: const TextStyle(fontSize: 13, color: AppTheme.textDark),
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        hintStyle: TextStyle(fontSize: 12, color: Colors.grey.shade400),
        labelStyle: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
        prefixIcon: Icon(icon, size: 16, color: AppTheme.textMuted),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(
              color: AppTheme.primaryColor.withValues(alpha: 0.2)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(
              color: AppTheme.primaryColor.withValues(alpha: 0.15)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppTheme.primaryColor),
        ),
      ),
    );
  }

  // ─── Helpers ──────────────────────────────────────────────────────────────

  bool _isToday(DateTime d) {
    final now = DateTime.now();
    return d.year == now.year && d.month == now.month && d.day == now.day;
  }

  bool _isYesterday(DateTime d) {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    return d.year == yesterday.year &&
        d.month == yesterday.month &&
        d.day == yesterday.day;
  }

  String _formatDateDisplay(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final wd = weekdays[d.weekday - 1];
    return '$wd, ${d.day} ${months[d.month - 1]} ${d.year}';
  }

  String _formatTime(String isoStr) {
    try {
      final dt = DateTime.parse(isoStr).toLocal();
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return '$h:$m';
    } catch (_) {
      return '';
    }
  }
}

class _LedgerEntryItem {
  _LedgerEntryItem({
    String label = '',
    double amount = 0,
    this.channel = 'BAG',
  })  : labelCtrl = TextEditingController(text: label),
        amountCtrl = TextEditingController(
          text: amount > 0 ? amount.toStringAsFixed(2) : '',
        );

  final TextEditingController labelCtrl;
  final TextEditingController amountCtrl;
  String channel; // 'BAG' or 'ACCOUNT'

  double get amount => double.tryParse(amountCtrl.text.trim()) ?? 0;

  Map<String, dynamic> toJson() => {
        'label': labelCtrl.text.trim(),
        'amount': amount,
        'channel': channel,
      };

  void dispose() {
    labelCtrl.dispose();
    amountCtrl.dispose();
  }
}
