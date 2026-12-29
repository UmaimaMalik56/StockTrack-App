
import 'package:flutter/material.dart';
import '../database/database_helper.dart';

class SalesScreen extends StatefulWidget {
  final int userId;

  const SalesScreen({
    super.key,
    required this.userId,
  });

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  static const Color background = Color(0xFFFAF7F2);
  static const Color lavender = Color(0xFFB9A5D5);
  static const Color purple = Color(0xFF9278B8);
  static const Color mint = Color(0xFFA7CDB8);
  static const Color pink = Color(0xFFE8B8C5);
  static const Color textColor = Color(0xFF554968);

  List<Map<String, dynamic>> products = [];
  List<Map<String, dynamic>> sales = [];

  int? selectedProductId;
  final TextEditingController quantityController =
  TextEditingController(text: '1');

  bool isLoading = true;
  bool isSaving = false;

  @override
  void initState() {
    super.initState();
    loadData();
  }

  @override
  void dispose() {
    quantityController.dispose();
    super.dispose();
  }

  Future<void> loadData() async {
    try {
      final db = await DatabaseHelper.instance.database;

      final productResult = await db.query(
        'products',
        where: 'user_id = ?',
        whereArgs: [widget.userId],
        orderBy: 'name COLLATE NOCASE ASC',
      );

      final salesResult = await db.query(
        'sales',
        where: 'user_id = ?',
        whereArgs: [widget.userId],
        orderBy: 'sale_date DESC',
        limit: 50,
      );

      if (!mounted) return;

      setState(() {
        products = productResult;
        sales = salesResult;

        if (selectedProductId != null &&
            !products.any(
                  (p) => p['id'] == selectedProductId,
            )) {
          selectedProductId = null;
        }

        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load sales: $e')),
      );
    }
  }

  Map<String, dynamic>? get selectedProduct {
    for (final product in products) {
      if (product['id'] == selectedProductId) {
        return product;
      }
    }
    return null;
  }

  int get saleQuantity {
    return int.tryParse(quantityController.text.trim()) ?? 0;
  }

  double get estimatedTotal {
    final product = selectedProduct;

    if (product == null) return 0;

    final price =
        (product['selling_price'] as num?)?.toDouble() ?? 0;

    return price * saleQuantity;
  }

  double get totalSales {
    return sales.fold(
      0.0,
          (total, sale) =>
      total + ((sale['total_price'] as num?)?.toDouble() ?? 0),
    );
  }

  Future<void> recordSale() async {
    final product = selectedProduct;
    final quantity = saleQuantity;

    if (product == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a product.'),
        ),
      );
      return;
    }

    if (quantity <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid quantity.'),
        ),
      );
      return;
    }

    if (isSaving) return;

    setState(() => isSaving = true);

    try {
      final db = await DatabaseHelper.instance.database;

      await db.transaction((txn) async {
        final currentProducts = await txn.query(
          'products',
          where: 'id = ? AND user_id = ?',
          whereArgs: [product['id'], widget.userId],
          limit: 1,
        );

        if (currentProducts.isEmpty) {
          throw Exception('Product not found.');
        }

        final currentProduct = currentProducts.first;

        final availableQuantity =
        (currentProduct['quantity'] as num).toInt();

        if (quantity > availableQuantity) {
          throw Exception(
            'Insufficient stock. Available quantity: $availableQuantity',
          );
        }

        final productName =
        currentProduct['name'].toString();

        final unitPrice =
        (currentProduct['selling_price'] as num).toDouble();

        final totalPrice = unitPrice * quantity;

        final previousQuantity = availableQuantity;
        final newQuantity = previousQuantity - quantity;

        await txn.update(
          'products',
          {'quantity': newQuantity},
          where: 'id = ? AND user_id = ?',
          whereArgs: [product['id'], widget.userId],
        );

        final saleDate = DateTime.now().toIso8601String();

        await txn.insert(
          'sales',
          {
            'user_id': widget.userId,
            'product_id': product['id'],
            'product_name': productName,
            'quantity': quantity,
            'unit_price': unitPrice,
            'total_price': totalPrice,
            'sale_date': saleDate,
          },
        );

        await txn.insert(
          'stock_history',
          {
            'user_id': widget.userId,
            'product_id': product['id'],
            'product_name': productName,
            'change_type': 'Sale',
            'quantity_changed': quantity,
            'previous_quantity': previousQuantity,
            'new_quantity': newQuantity,
            'notes': 'Stock reduced due to sale',
            'created_at': saleDate,
          },
        );
      });

      quantityController.text = '1';

      if (!mounted) return;

      setState(() {
        isSaving = false;
        selectedProductId = null;
      });

      await loadData();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Sale recorded successfully!'),
          backgroundColor: purple,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() => isSaving = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
    }
  }

  Widget summaryCard(
      String title,
      String value,
      IconData icon,
      Color color,
      ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: textColor, size: 25),
            const SizedBox(height: 10),
            Text(
              value,
              style: const TextStyle(
                color: textColor,
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              title,
              style: const TextStyle(
                color: textColor,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildSaleForm() {
    final product = selectedProduct;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: lavender.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'New Sale',
            style: TextStyle(
              color: textColor,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),

          DropdownButtonFormField<int>(
            value: selectedProductId,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Select Product',
              filled: true,
              fillColor: background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            items: products.map((product) {
              final id = (product['id'] as num).toInt();
              final quantity =
              (product['quantity'] as num).toInt();

              return DropdownMenuItem<int>(
                value: id,
                child: Text(
                  '${product['name']} (Stock: $quantity)',
                  overflow: TextOverflow.ellipsis,
                ),
              );
            }).toList(),
            onChanged: isSaving
                ? null
                : (value) {
              setState(() {
                selectedProductId = value;
              });
            },
          ),

          const SizedBox(height: 15),

          TextField(
            controller: quantityController,
            keyboardType: TextInputType.number,
            enabled: !isSaving,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Quantity Sold',
              filled: true,
              fillColor: background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),

          if (product != null) ...[
            const SizedBox(height: 15),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: mint.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Available stock: ${product['quantity']}',
                    style: const TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Unit price: ${((product['selling_price'] as num).toDouble()).toStringAsFixed(2)}',
                    style: const TextStyle(color: textColor),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Total: ${estimatedTotal.toStringAsFixed(2)}',
                    style: const TextStyle(
                      color: textColor,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 18),

          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: isSaving ? null : recordSale,
              icon: isSaving
                  ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
                  : const Icon(Icons.check_circle_outline),
              label: Text(
                isSaving ? 'Saving...' : 'Record Sale',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: purple,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildSaleItem(Map<String, dynamic> sale) {
    final amount =
        (sale['total_price'] as num?)?.toDouble() ?? 0;

    final dateText = sale['sale_date']?.toString() ?? '';

    String formattedDate = dateText;

    try {
      final date = DateTime.parse(dateText).toLocal();
      formattedDate =
      '${date.day}/${date.month}/${date.year} '
          '${date.hour.toString().padLeft(2, '0')}:'
          '${date.minute.toString().padLeft(2, '0')}';
    } catch (_) {}

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: pink.withValues(alpha: 0.5),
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
                  sale['product_name']?.toString() ?? 'Product',
                  style: const TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Quantity: ${sale['quantity']}',
                  style: const TextStyle(
                    color: textColor,
                    fontSize: 12,
                  ),
                ),
                Text(
                  formattedDate,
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
              fontSize: 15,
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
          'Record Sales',
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: background,
        foregroundColor: textColor,
        elevation: 0,
      ),
      body: isLoading
          ? Center(
        child: CircularProgressIndicator(color: purple),
      )
          : RefreshIndicator(
        onRefresh: loadData,
        color: purple,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Row(
              children: [
                summaryCard(
                  'Recent Sales',
                  '${sales.length}',
                  Icons.receipt_long_outlined,
                  lavender,
                ),
                const SizedBox(width: 12),
                summaryCard(
                  'Sales Value',
                  totalSales.toStringAsFixed(2),
                  Icons.payments_outlined,
                  mint,
                ),
              ],
            ),

            const SizedBox(height: 23),

            buildSaleForm(),

            const SizedBox(height: 25),

            const Text(
              'Recent Sales History',
              style: TextStyle(
                color: textColor,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 13),

            if (sales.isEmpty)
              Container(
                padding: const EdgeInsets.all(25),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(
                  child: Text(
                    'No sales recorded yet.',
                    style: TextStyle(color: textColor),
                  ),
                ),
              )
            else
              ...sales.map(buildSaleItem),
          ],
        ),
      ),
    );
  }
}