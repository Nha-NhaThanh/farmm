double _d(dynamic v) => v == null ? 0 : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0);
int _i(dynamic v) => v is int ? v : int.parse(v.toString());

class Sale {
  final int id;
  final String saleDate;
  final String? buyerName, buyerContact, gradeName, notes;
  final double quantity, unitPrice, totalAmount, amountPaid, outstanding;
  final String unit;
  final String paymentStatus; // paid | partial | unpaid
  final int saleYear;

  const Sale({
    required this.id,
    required this.saleDate,
    this.buyerName,
    this.buyerContact,
    this.gradeName,
    this.notes,
    required this.quantity,
    required this.unit,
    required this.unitPrice,
    required this.totalAmount,
    required this.amountPaid,
    required this.outstanding,
    required this.paymentStatus,
    required this.saleYear,
  });

  factory Sale.fromJson(Map<String, dynamic> j) => Sale(
        id: _i(j['id']),
        saleDate: j['sale_date'] as String,
        buyerName: j['buyer_name'] as String?,
        buyerContact: j['buyer_contact'] as String?,
        gradeName: j['grade_name'] as String?,
        notes: j['notes'] as String?,
        quantity: _d(j['quantity']),
        unit: (j['unit'] ?? '') as String,
        unitPrice: _d(j['unit_price']),
        totalAmount: _d(j['total_amount']),
        amountPaid: _d(j['amount_paid']),
        outstanding: _d(j['outstanding']),
        paymentStatus: (j['payment_status'] ?? 'unpaid') as String,
        saleYear: _i(j['sale_year']),
      );
}

class SalesTotals {
  final int count;
  final double salesAmount, amountPaid, outstanding;
  const SalesTotals(this.count, this.salesAmount, this.amountPaid, this.outstanding);
}

class OtherIncome {
  final int id;
  final String incomeDate;
  final String? description;
  final double amount;
  final int incomeYear;
  const OtherIncome({
    required this.id,
    required this.incomeDate,
    this.description,
    required this.amount,
    required this.incomeYear,
  });

  factory OtherIncome.fromJson(Map<String, dynamic> j) => OtherIncome(
        id: _i(j['id']),
        incomeDate: j['income_date'] as String,
        description: j['description'] as String?,
        amount: _d(j['amount']),
        incomeYear: _i(j['income_year']),
      );
}
