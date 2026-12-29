
import 'package:flutter/material.dart';
import '../database/database_helper.dart';

class ReportsScreen extends StatefulWidget {
  final int userId;

  const ReportsScreen({
    super.key,
    required this.userId,
  });

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  static const Color background = Color(0xFFFAF7F2);
  static const Color lavender = Color(0xFFB9A5D5);
  static const Color purple = Color(0xFF9278B8);
  static const Color mint = Color(0xFFA7CDB8);
  static const Color pink = Color(0xFFE8B8C5);
  static const Color textColor = Color(0xFF554968);

  String selectedPeriod = 'Today';
  bool isLoading = true;

  double totalRevenue = 0;
  double estimatedProfit = 0;
  int totalItemsSold = 0;
  int transactionCount = 0;

  List<Map<String, dynamic>> lowStockProducts = [];
  List<Map<String, dynamic>> periodSales = [];

  @override
  void initState() {
    super.initState();
    loadReports();
  }

  DateTime get periodStart {
    final now = DateTime.now();

    switch (selectedPeriod) {
      case 'Today':
        return DateTime(now.year, now.month, now.day);

      case 'This Week':
        final today = DateTime(now.year, now.month, now.day);
        return today.subtract(
          Duration(days: today.weekday - 1),
        );

      case 'This Month':
        return DateTime(now.year, now.month, 1);

      default:
        return DateTime(2000);
    }
  }

  bool isSaleInPeriod(String? saleDate) {
    if (saleDate == null) return false;

    try {
      final date = DateTime.parse(saleDate).toLocal();
      return !date.isBefore(periodStart);
    } catch (_) {
      return false;
    }
  }

  Future<void> loadReports() async {
    setState(() {
      isLoading = true;
    });

    try {
      final db = await DatabaseHelper.instance.database;

      final allSales = await db.query(
        'sales',
        where: 'user_id = ?',
        whereArgs: [widget.userId],
        orderBy: 'sale_date DESC',
      );

      final allProducts = await db.query(
        'products',
        where: 'user_id = ?',
        whereArgs: [widget.userId],
        orderBy: 'name COLLATE NOCASE ASC',
      );

      final filteredSales = allSales.where((sale) {
        return selectedPeriod == 'All Time' ||
            isSaleInPeriod(sale['sale_date']?.toString());
      }).toList();

      double revenue = 0;
      double profit = 0;
      int items = 0;

      for (final sale in filteredSales) {
        final quantity =
            (sale['quantity'] as num?)?.toInt() ?? 0;

        final unitPrice =
            (sale['unit_price'] as num?)?.toDouble() ?? 0;

        final totalPrice =
            (sale['total_price'] as num?)?.toDouble() ?? 0;

        revenue += totalPrice;
        items += quantity;

        final productId = sale['product_id'];

        if (productId != null) {
          final matchingProducts = allProducts.where(
                (p) => p['id'] == productId,
          );

          if (matchingProducts.isNotEmpty) {
            final purchasePrice =
                (matchingProducts.first['purchase_price'] as num?)
                    ?.toDouble() ??
                    0;

            profit +=
                (unitPrice - purchasePrice) * quantity;
          }
        }
      }

      final lowStock = allProducts.where((product) {
        final quantity =
            (product['quantity'] as num?)?.toInt() ?? 0;

        final minimum =
            (product['min_stock'] as num?)?.toInt() ?? 0;

        return quantity <= minimum;
      }).toList();

      if (!mounted) return;

      setState(() {
        totalRevenue = revenue;
        estimatedProfit = profit;
        totalItemsSold = items;
        transactionCount = filteredSales.length;
        lowStockProducts = lowStock;
        periodSales = filteredSales;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not load reports: $e'),
        ),
      );
    }
  }

  Widget periodButton(String period) {
    final isSelected = selectedPeriod == period;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            selectedPeriod = period;
          });
          loadReports();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(
            vertical: 11,
            horizontal: 5,
          ),
          decoration: BoxDecoration(
            color: isSelected ? purple : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? purple : lavender,
            ),
          ),
          child: Text(
            period,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected ? Colors.white : textColor,
              fontWeight: FontWeight.bold,
              fontSize: 11,
            ),
          ),
        ),
      ),
    );
  }

  Widget reportCard(
      String title,
      String value,
      IconData icon,
      Color color,
      ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(17),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: textColor, size: 25),
            const SizedBox(height: 12),
            Text(
              value,
              style: const TextStyle(
                color: textColor,
                fontWeight: FontWeight.bold,
                fontSize: 19,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: const TextStyle(
                color: textColor,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildLowStockItem(Map<String, dynamic> product) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: pink.withValues(alpha: 0.5),
            child: const Icon(
              Icons.warning_amber_rounded,
              color: textColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product['name'].toString(),
                  style: const TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Available: ${product['quantity']}'
                      '  |  Minimum: ${product['min_stock']}',
                  style: const TextStyle(
                    color: textColor,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget buildSaleItem(Map<String, dynamic> sale) {
    final amount =
        (sale['total_price'] as num?)?.toDouble() ?? 0;

    String dateText = sale['sale_date']?.toString() ?? '';

    try {
      final date = DateTime.parse(dateText).toLocal();
      dateText =
      '${date.day}/${date.month}/${date.year}';
    } catch (_) {}

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: mint.withValues(alpha: 0.5),
            child: const Icon(
              Icons.receipt_long_outlined,
              color: textColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sale['product_name'].toString(),
                  style: const TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Quantity: ${sale['quantity']}  •  $dateText',
                  style: const TextStyle(
                    color: textColor,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Text(
            amount.toStringAsFixed(2),
            style: const TextStyle(
              color: textColor,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        title: const Text(
          'Business Reports',
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: background,
        foregroundColor: textColor,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: loadReports,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: isLoading
          ? Center(
        child: CircularProgressIndicator(
          color: purple,
        ),
      )
          : RefreshIndicator(
        onRefresh: loadReports,
        color: purple,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            const Text(
              'Select Report Period',
              style: TextStyle(
                color: textColor,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 13),

            Row(
              children: [
                periodButton('Today'),
                const SizedBox(width: 7),
                periodButton('This Week'),
                const SizedBox(width: 7),
                periodButton('This Month'),
                const SizedBox(width: 7),
                periodButton('All Time'),
              ],
            ),

            const SizedBox(height: 23),

            const Text(
              'Sales Overview',
              style: TextStyle(
                color: textColor,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 13),

            Row(
              children: [
                reportCard(
                  'Revenue',
                  totalRevenue.toStringAsFixed(2),
                  Icons.payments_outlined,
                  lavender,
                ),
                const SizedBox(width: 12),
                reportCard(
                  'Profit',
                  estimatedProfit.toStringAsFixed(2),
                  Icons.trending_up,
                  mint,
                ),
              ],
            ),

            const SizedBox(height: 12),

            Row(
              children: [
                reportCard(
                  'Items Sold',
                  '$totalItemsSold',
                  Icons.shopping_bag_outlined,
                  pink,
                ),
                const SizedBox(width: 12),
                reportCard(
                  'Transactions',
                  '$transactionCount',
                  Icons.receipt_long_outlined,
                  lavender,
                ),
              ],
            ),

            const SizedBox(height: 25),

            const Text(
              'Low Stock Products',
              style: TextStyle(
                color: textColor,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            if (lowStockProducts.isEmpty)
              Container(
                padding: const EdgeInsets.all(17),
                decoration: BoxDecoration(
                  color: mint.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Text(
                  'All products have sufficient stock!',
                  style: TextStyle(color: textColor),
                ),
              )
            else
              ...lowStockProducts.map(buildLowStockItem),

            const SizedBox(height: 25),

            const Text(
              'Sales Details',
              style: TextStyle(
                color: textColor,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            if (periodSales.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Text(
                  'No sales found for this period.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: textColor),
                ),
              )
            else
              ...periodSales.map(buildSaleItem),
          ],
        ),
      ),
    );
  }
}