import 'package:flutter/material.dart';
import '../database/database_helper.dart';

class StockScreen extends StatefulWidget {
  final int userId;

  const StockScreen({
    super.key,
    required this.userId,
  });

  @override
  State<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends State<StockScreen> {
  final Color background = const Color(0xFFFAF7F2);
  final Color lavender = const Color(0xFFB9A5D5);
  final Color purple = const Color(0xFF9278B8);
  final Color mint = const Color(0xFFA7CDB8);
  final Color pink = const Color(0xFFE8B8C5);
  final Color textColor = const Color(0xFF554968);

  List<Map<String, dynamic>> products = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadProducts();
  }

  Future<void> loadProducts() async {
    try {
      final db = await DatabaseHelper.instance.database;

      final result = await db.query(
        'products',
        where: 'user_id = ?',
        whereArgs: [widget.userId],
        orderBy: 'name COLLATE NOCASE ASC',
      );

      if (!mounted) return;

      setState(() {
        products = result;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load stock: $e')),
      );
    }
  }

  int get totalUnits {
    return products.fold(
      0,
          (total, product) =>
      total + ((product['quantity'] as num?)?.toInt() ?? 0),
    );
  }

  int get lowStockCount {
    return products.where((product) {
      final quantity =
          (product['quantity'] as num?)?.toInt() ?? 0;
      final minimum =
          (product['min_stock'] as num?)?.toInt() ?? 0;

      return quantity <= minimum;
    }).length;
  }

  Future<void> adjustStock(
      Map<String, dynamic> product,
      bool addStock,
      ) async {
    final quantityController = TextEditingController();
    final notesController = TextEditingController();

    final amount = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            addStock ? 'Add Stock' : 'Reduce Stock',
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                product['name']?.toString() ?? 'Product',
                style: TextStyle(color: textColor),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: quantityController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Quantity',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Notes (optional)',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                'Cancel',
                style: TextStyle(color: textColor),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: purple,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                final value =
                int.tryParse(quantityController.text.trim());

                if (value == null || value <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Enter a valid quantity.'),
                    ),
                  );
                  return;
                }

                Navigator.pop(dialogContext, value);
              },
              child: const Text('Confirm'),
            ),
          ],
        );
      },
    );

    // Let the dialog finish closing before disposing its controllers.
    await Future.delayed(const Duration(milliseconds: 400));

    if (amount == null) {
      quantityController.dispose();
      notesController.dispose();
      return;
    }

    final notes = notesController.text.trim();

    quantityController.dispose();
    notesController.dispose();

    try {
      final db = await DatabaseHelper.instance.database;

      await db.transaction((txn) async {
        final currentProducts = await txn.query(
          'products',
          columns: ['quantity', 'name'],
          where: 'id = ? AND user_id = ?',
          whereArgs: [product['id'], widget.userId],
          limit: 1,
        );

        if (currentProducts.isEmpty) {
          throw Exception('Product not found.');
        }

        final previousQuantity =
        (currentProducts.first['quantity'] as num).toInt();

        final productName =
        currentProducts.first['name'].toString();

        final newQuantity = addStock
            ? previousQuantity + amount
            : previousQuantity - amount;

        if (newQuantity < 0) {
          throw Exception('Not enough stock to reduce.');
        }

        await txn.update(
          'products',
          {'quantity': newQuantity},
          where: 'id = ? AND user_id = ?',
          whereArgs: [product['id'], widget.userId],
        );

        await txn.insert(
          'stock_history',
          {
            'user_id': widget.userId,
            'product_id': product['id'],
            'product_name': productName,
            'change_type': addStock ? 'Stock Added' : 'Stock Reduced',
            'quantity_changed': amount,
            'previous_quantity': previousQuantity,
            'new_quantity': newQuantity,
            'notes': notes,
            'created_at': DateTime.now().toIso8601String(),
          },
        );
      });

      await loadProducts();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            addStock
                ? 'Stock added successfully!'
                : 'Stock reduced successfully!',
          ),
          backgroundColor: purple,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Stock update failed: $e')),
      );
    }
  }

  Future<void> showHistory(Map<String, dynamic> product) async {
    try {
      final db = await DatabaseHelper.instance.database;

      final history = await db.query(
        'stock_history',
        where: 'user_id = ? AND product_id = ?',
        whereArgs: [widget.userId, product['id']],
        orderBy: 'created_at DESC',
      );

      if (!mounted) return;

      showModalBottomSheet(
        context: context,
        backgroundColor: background,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(24),
          ),
        ),
        builder: (context) {
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.of(context).size.height * 0.65,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      '${product['name']} History',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Expanded(
                    child: history.isEmpty
                        ? Center(
                      child: Text(
                        'No stock history yet.',
                        style: TextStyle(color: textColor),
                      ),
                    )
                        : ListView.builder(
                      itemCount: history.length,
                      itemBuilder: (context, index) {
                        final item = history[index];
                        final isAdded =
                            item['change_type'] == 'Stock Added';

                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                            isAdded ? mint : pink,
                            child: Icon(
                              isAdded
                                  ? Icons.add
                                  : Icons.remove,
                              color: textColor,
                            ),
                          ),
                          title: Text(
                            item['change_type'].toString(),
                            style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            'Previous: ${item['previous_quantity']}'
                                '  •  New: ${item['new_quantity']}\n'
                                '${item['notes'] ?? ''}\n'
                                '${item['created_at'] ?? ''}',
                            style: TextStyle(color: textColor),
                          ),
                          trailing: Text(
                            '${isAdded ? '+' : '-'}${item['quantity_changed']}',
                            style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load history: $e')),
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
          color: color.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: textColor, size: 26),
            const SizedBox(height: 12),
            Text(
              value,
              style: TextStyle(
                color: textColor,
                fontSize: 23,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              title,
              style: TextStyle(color: textColor, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget productCard(Map<String, dynamic> product) {
    final quantity =
        (product['quantity'] as num?)?.toInt() ?? 0;
    final minimum =
        (product['min_stock'] as num?)?.toInt() ?? 0;
    final isLow = quantity <= minimum;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: lavender.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  product['name']?.toString() ?? 'Unnamed Product',
                  style: TextStyle(
                    color: textColor,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: isLow
                      ? pink.withValues(alpha: 0.5)
                      : mint.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isLow ? 'Low Stock' : 'In Stock',
                  style: TextStyle(
                    color: textColor,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Available quantity: $quantity',
            style: TextStyle(
              color: textColor,
              fontSize: 14,
            ),
          ),
          Text(
            'Minimum stock level: $minimum',
            style: TextStyle(
              color: textColor.withValues(alpha: 0.7),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: () => adjustStock(product, true),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: mint,
                  foregroundColor: textColor,
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => adjustStock(product, false),
                icon: const Icon(Icons.remove, size: 18),
                label: const Text('Reduce'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: pink,
                  foregroundColor: textColor,
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => showHistory(product),
                icon: const Icon(Icons.history, size: 18),
                label: const Text('History'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: purple,
                ),
              ),
            ],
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
        backgroundColor: background,
        foregroundColor: textColor,
        elevation: 0,
        title: const Text(
          'Manage Stock',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: isLoading
          ? Center(
        child: CircularProgressIndicator(color: purple),
      )
          : RefreshIndicator(
        onRefresh: loadProducts,
        color: purple,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Row(
              children: [
                summaryCard(
                  'Total Units',
                  '$totalUnits',
                  Icons.inventory_2_outlined,
                  lavender,
                ),
                const SizedBox(width: 12),
                summaryCard(
                  'Low Stock Items',
                  '$lowStockCount',
                  Icons.warning_amber_rounded,
                  pink,
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              'Your Inventory',
              style: TextStyle(
                color: textColor,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 14),
            if (products.isEmpty)
              Container(
                padding: const EdgeInsets.all(25),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.inventory_2_outlined,
                      size: 45,
                      color: purple,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No products found.',
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Add products first to manage their stock.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: textColor),
                    ),
                  ],
                ),
              )
            else
              ...products.map(productCard),
          ],
        ),
      ),
    );
  }
}