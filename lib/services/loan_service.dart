import 'package:dio/dio.dart';
import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../models/loan_model.dart';

class LoanService {
  final Dio _dio = ApiClient.instance.client;

  Future<String> fetchNextLoanNumber() async {
    try {
      final response = await _dio.get('${ApiConstants.loans}/next-number');
      return response.data['data']['loanNumber'] as String;
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<int> fetchNextBillNumber() async {
    try {
      final response = await _dio.get('${ApiConstants.loans}/next-bill-number');
      final raw = response.data['data']?['billNumber'];
      if (raw is int) return raw;
      if (raw is num) return raw.toInt();
      return int.tryParse(raw?.toString() ?? '') ?? 651;
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> updateDueBillNumber(String dueId, int? billNumber) async {
    try {
      await _dio.patch(
        '${ApiConstants.loans}/due/$dueId/bill-number',
        data: {'billNumber': billNumber},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<List<Loan>> listLoans({String? customerId, String? status, String? type, int page = 1}) async {
    try {
      final response = await _dio.get(
        ApiConstants.loans,
        queryParameters: {
          if (customerId != null) 'customerId': customerId,
          if (status != null) 'status': status,
          if (type != null) 'type': type,
          'page': page,
          'limit': 200,
        },
      );
      final list = response.data['data'] as List<dynamic>;
      return list.map((e) => Loan.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<Loan> getLoan(String id) async {
    try {
      final response = await _dio.get('${ApiConstants.loans}/$id');
      return Loan.fromJson(response.data['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<Loan> createLoan({
    String? customerId,
    Map<String, dynamic>? customer,
    String? loanNumber,
    required String type,
    required num principal,
    required num interestRate,
    num agreementFee = 0,
    int? termCount,
    required DateTime startDate,
    String disbursementMethod = 'CASH',
  }) async {
    try {
      final response = await _dio.post(
        ApiConstants.loans,
        data: {
          if (customerId != null && customerId.isNotEmpty) 'customerId': customerId,
          if (customer != null) 'customer': customer,
          if (loanNumber != null && loanNumber.isNotEmpty) 'loanNumber': loanNumber,
          'type': type,
          'principal': principal,
          'interestRate': interestRate,
          'agreementFee': agreementFee,
          if (termCount != null) 'termCount': termCount,
          'startDate': startDate.toIso8601String(),
          'disbursementMethod': disbursementMethod,
        },
      );
      return Loan.fromJson(response.data['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> closeLoan(String id, {String? remarks}) async {
    try {
      await _dio.patch('${ApiConstants.loans}/$id/close', data: {if (remarks != null) 'remarks': remarks});
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> repayPrincipal(String loanId, num amount, String paymentMethod) async {
    try {
      await _dio.post(
        '${ApiConstants.loans}/$loanId/repay-principal',
        data: {'amount': amount, 'paymentMethod': paymentMethod},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<Loan> updateLoan({
    required String loanId,
    num? principal,
    num? interestRate,
    num? agreementFee,
    int? termCount,
    DateTime? startDate,
    String? loanNumber,
    String? customerName,
    String? customerPhone,
    String? type,
    String? disbursementMethod,
    String? status,
    int? paidDuesCount,
  }) async {
    try {
      final response = await _dio.patch(
        '${ApiConstants.loans}/$loanId',
        data: {
          if (principal != null) 'principal': principal,
          if (interestRate != null) 'interestRate': interestRate,
          if (agreementFee != null) 'agreementFee': agreementFee,
          if (termCount != null) 'termCount': termCount,
          if (startDate != null) 'startDate': startDate.toIso8601String(),
          if (loanNumber != null) 'loanNumber': loanNumber,
          if (customerName != null) 'customerName': customerName,
          if (customerPhone != null) 'customerPhone': customerPhone,
          if (type != null) 'type': type,
          if (disbursementMethod != null) 'disbursementMethod': disbursementMethod,
          if (status != null) 'status': status,
          if (paidDuesCount != null) 'paidDuesCount': paidDuesCount,
        },
      );
      return Loan.fromJson(response.data['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> deleteLoan(String loanId) async {
    try {
      await _dio.delete('${ApiConstants.loans}/$loanId');
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<Map<String, dynamic>> batchCloseLoans({
    required List<String> loanIds,
    String paymentMethod = 'BANK_TRANSFER',
    DateTime? paidAt,
    int? billNumber,
    String? remarks,
  }) async {
    try {
      final response = await _dio.post(
        '${ApiConstants.loans}/batch-close',
        data: {
          'loanIds': loanIds,
          'paymentMethod': paymentMethod,
          if (paidAt != null) 'paidAt': paidAt.toIso8601String(),
          if (billNumber != null) 'billNumber': billNumber,
          if (remarks != null) 'remarks': remarks,
        },
      );
      return response.data['data'] as Map<String, dynamic>;
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }
}

