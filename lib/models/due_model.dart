class Due {
  Due({
    required this.id,
    required this.loanId,
    required this.dueNumber,
    required this.dueDate,
    required this.amount,
    required this.status,
    this.paidDate,
    this.paidAmount,
    this.paymentMethod,
    this.payments = const [],
    this.customerName,
    this.customerPhone,
    this.loanType,
  });

  final String id;
  final String loanId;
  final int dueNumber;
  final DateTime dueDate;
  final num amount;
  final String status;
  final DateTime? paidDate;
  final num? paidAmount;
  final String? paymentMethod;
  final List<Map<String, dynamic>> payments;
  final String? customerName;
  final String? customerPhone;
  final String? loanType;

  static num _toNum(dynamic v) => v is num ? v : (v == null ? 0 : (num.tryParse(v.toString()) ?? 0));

  factory Due.fromJson(Map<String, dynamic> json) {
    final loan = json['loan'] is Map ? Map<String, dynamic>.from(json['loan'] as Map) : null;
    final customer = loan?['customer'] is Map ? Map<String, dynamic>.from(loan!['customer'] as Map) : null;
    final rawPayments = json['payments'] is List ? json['payments'] as List<dynamic> : const [];
    final parsedPayments = rawPayments
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    return Due(
      id: json['id']?.toString() ?? '',
      loanId: json['loanId']?.toString() ?? '',
      dueNumber: json['dueNumber'] is int
          ? json['dueNumber'] as int
          : (int.tryParse(json['dueNumber']?.toString() ?? '0') ?? 0),
      dueDate: json['dueDate'] != null
          ? (DateTime.tryParse(json['dueDate'].toString()) ?? DateTime.now())
          : DateTime.now(),
      amount: _toNum(json['amount']),
      status: json['status']?.toString() ?? 'PENDING',
      paidDate: json['paidDate'] != null ? DateTime.tryParse(json['paidDate'].toString()) : null,
      paidAmount: json['paidAmount'] != null ? _toNum(json['paidAmount']) : null,
      paymentMethod: json['paymentMethod']?.toString(),
      payments: parsedPayments,
      customerName: customer?['name']?.toString() ?? json['customerName']?.toString(),
      customerPhone: customer?['phone']?.toString() ?? json['customerPhone']?.toString(),
      loanType: loan?['type']?.toString() ?? json['loanType']?.toString(),
    );
  }

  num get cashPaidTotal {
    if (payments.isEmpty) {
      return paymentMethod == 'CASH' ? paidAmountValue : 0;
    }
    num sum = 0;
    for (final p in payments) {
      final m = (p['method'] ?? '').toString().toUpperCase();
      if (m == 'CASH' || m == 'MANUAL') {
        sum += _toNum(p['amount']);
      }
    }
    return sum;
  }

  num get accountPaidTotal {
    if (payments.isEmpty) {
      return (paymentMethod != null && paymentMethod != 'CASH') ? paidAmountValue : 0;
    }
    num sum = 0;
    for (final p in payments) {
      final m = (p['method'] ?? '').toString().toUpperCase();
      if (m == 'BANK_TRANSFER' || m == 'UPI' || m == 'ONLINE' || m == 'GATEWAY') {
        sum += _toNum(p['amount']);
      }
    }
    return sum;
  }

  bool get isSplitPaid => cashPaidTotal > 0 && accountPaidTotal > 0;

  num get paidAmountValue => paidAmount ?? 0;

  num get remainingAmount {
    if (status == 'PAID') return 0;
    final rem = amount - paidAmountValue;
    return rem > 0 ? rem : 0;
  }

  bool get isPartiallyPaid =>
      status != 'PAID' && paidAmountValue > 0 && remainingAmount > 0;

  int get daysUntilDue => dueDate.difference(DateTime.now()).inDays;
  bool get isOverdue => status != 'PAID' && dueDate.isBefore(DateTime.now());
}
