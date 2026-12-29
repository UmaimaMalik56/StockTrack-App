import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';

class ProductScreen extends StatefulWidget {
  final int userId;

  const ProductScreen({
    super.key,
    required this.userId,
  });

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  static const Color cream = Color(0xFFFAF7F2);
  static const Color lavender = Color(0xFFB9A5D5);
  static const Color purple = Color(0xFF80649F);
  static const Color darkPurple = Color(0xFF554968);
  static const Color mint = Color(0xFFA7CDB8);
  static const Color pink = Color(0xFFE8B8C5);

  List<Map<String, dynamic>> products = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    loadProducts();
  }

  Future<void> loadProducts() async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.query(
      'products',
      where: 'user_id = ?',
      whereArgs: [widget.userId],
      orderBy: 'created_at DESC',
    );

    if (!mounted) return;

    setState(() {
      products = result;
      loading = false;
    });
  }

  Future<void> deleteProduct(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Product?'),
        content: const Text(
          'Are you sure you want to delete this product?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    final db = await DatabaseHelper.instance.database;

    await db.delete(
      'products',
      where: 'id = ? AND user_id = ?',
      whereArgs: [id, widget.userId],
    );

    await loadProducts();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Product deleted successfully!')),
    );
  }

  Future<void> showProductForm({
    Map<String, dynamic>? product,
  }) async {
    final isEditing = product != null;

    final nameController =
    TextEditingController(text: product?['name'] ?? '');
    final descriptionController =
    TextEditingController(text: product?['description'] ?? '');
    final categoryController =
    TextEditingController(text: product?['category'] ?? '');
    final purchaseController = TextEditingController(
      text: product?['purchase_price']?.toString() ?? '',
    );
    final sellingController = TextEditingController(
      text: product?['selling_price']?.toString() ?? '',
    );
    final quantityController = TextEditingController(
      text: product?['quantity']?.toString() ?? '',
    );
    final minStockController = TextEditingController(
      text: product?['min_stock']?.toString() ?? '5',
    );

    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: cream,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            isEditing ? 'Edit Product' : 'Add New Product',
            style: const TextStyle(
              color: darkPurple,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _field(nameController, 'Product Name'),
                    _field(descriptionController, 'Description',
                        required: false),
                    _field(categoryController, 'Category'),
                    _field(
                      purchaseController,
                      'Purchase Price (Rs.)',
                      number: true,
                    ),
                    _field(
                      sellingController,
                      'Selling Price (Rs.)',
                      number: true,
                    ),
                    _field(
                      quantityController,
                      'Quantity',
                      number: true,
                      integer: true,
                    ),
                    _field(
                      minStockController,
                      'Minimum Stock Alert',
                      number: true,
                      integer: true,
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text(
                'Cancel',
                style: TextStyle(color: darkPurple),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: purple,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;

                final purchase = double.parse(purchaseController.text);
                final selling = double.parse(sellingController.text);
                final quantity = int.parse(quantityController.text);
                final minStock = int.parse(minStockController.text);

                final data = {
                  'name': nameController.text.trim(),
                  'description': descriptionController.text.trim(),
                  'category': categoryController.text.trim(),
                  'purchase_price': purchase,
                  'selling_price': selling,
                  'quantity': quantity,
                  'min_stock': minStock,
                };

                final db = await DatabaseHelper.instance.database;

                if (isEditing) {
                  await db.update(
                    'products',
                    data,
                    where: 'id = ? AND user_id = ?',
                    whereArgs: [product['id'], widget.userId],
                  );
                } else {
                  data['user_id'] = widget.userId;
                  data['created_at'] = DateTime.now().toIso8601String();

                  await db.insert(
                    'products',
                    data,
                    conflictAlgorithm: ConflictAlgorithm.abort,
                  );
                }

                if (!dialogContext.mounted) return;

                Navigator.pop(dialogContext);
                await loadProducts();

                if (!mounted) return;

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isEditing
                          ? 'Product updated successfully!'
                          : 'Product added successfully!',
                    ),
                  ),
                );
              },
              child: Text(isEditing ? 'Update' : 'Save Product'),
            ),
          ],
        );
      },
    );

    // Let the dialog finish closing before disposing its controllers.
    await Future.delayed(const Duration(milliseconds: 400));
    nameController.dispose();
    descriptionController.dispose();
    categoryController.dispose();
    purchaseController.dispose();
    sellingController.dispose();
    quantityController.dispose();
    minStockController.dispose();
  }

  Widget _field(
      TextEditingController controller,
      String label, {
        bool number = false,
        bool integer = false,
        bool required = true,
      }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
        validator: (value) {
          if (required && (value == null || value.trim().isEmpty)) {
            return 'Please enter $label';
          }

          if (number && value != null && value.isNotEmpty) {
            if (integer) {
              final parsed = int.tryParse(value);
              if (parsed == null || parsed < 0) {
                return 'Enter a valid whole number (0 or more)';
              }
            } else {
              final parsed = double.tryParse(value);
              if (parsed == null || !parsed.isFinite || parsed < 0) {
                return 'Enter a valid amount (0 or more)';
              }
            }
          }

          return null;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lowStockCount = products.where((p) {
      return (p['quantity'] as int) <= (p['min_stock'] as int);
    }).length;

    return Scaffold(
      backgroundColor: cream,
      appBar: AppBar(
        backgroundColor: cream,
        foregroundColor: darkPurple,
        elevation: 0,
        title: const Text(
          'Manage Products',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showProductForm(),
        backgroundColor: purple,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add Product'),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: loadProducts,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [purple, darkPurple],
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.inventory_2_rounded,
                    color: Colors.white,
                    size: 45,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Your Inventory',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          '${products.length} Products',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 25,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                Expanded(
                  child: _smallCard(
                    'Total Units',
                    products.fold<int>(
                      0,
                          (sum, p) => sum + (p['quantity'] as int),
                    ).toString(),
                    mint,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _smallCard(
                    'Low Stock',
                    lowStockCount.toString(),
                    pink,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 25),
            const Text(
              'Product List',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
                color: darkPurple,
              ),
            ),
            const SizedBox(height: 12),
            if (products.isEmpty)
              Container(
                padding: const EdgeInsets.all(30),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Column(
                  children: [
                    Icon(
                      Icons.inventory_2_outlined,
                      size: 55,
                      color: lavender,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'No products yet!',
                      style: TextStyle(
                        color: darkPurple,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    SizedBox(height: 5),
                    Text(
                      'Tap Add Product to create your first product.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ...products.map((product) {
              final isLow = (product['quantity'] as int) <=
                  (product['min_stock'] as int);

              return Card(
                color: Colors.white,
                elevation: 1,
                margin: const EdgeInsets.only(bottom: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor:
                            lavender.withValues(alpha: 0.3),
                            child: const Icon(
                              Icons.inventory_2_outlined,
                              color: purple,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                              CrossAxisAlignment.start,
                              children: [
                                Text(
                                  product['name'],
                                  style: const TextStyle(
                                    color: darkPurple,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 17,
                                  ),
                                ),
                                Text(
                                  product['category'],
                                  style: const TextStyle(
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => showProductForm(
                              product: product,
                            ),
                            icon: const Icon(
                              Icons.edit_outlined,
                              color: purple,
                            ),
                          ),
                          IconButton(
                            onPressed: () => deleteProduct(
                              product['id'] as int,
                            ),
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.redAccent,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 22),
                      Wrap(
                        spacing: 18,
                        runSpacing: 10,
                        children: [
                          _info(
                            'Purchase',
                            'Rs. ${product['purchase_price']}',
                          ),
                          _info(
                            'Selling',
                            'Rs. ${product['selling_price']}',
                          ),
                          _info(
                            'Quantity',
                            '${product['quantity']}',
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isLow
                                ? pink.withValues(alpha: 0.35)
                                : mint.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            isLow ? 'Low Stock' : 'In Stock',
                            style: const TextStyle(
                              color: darkPurple,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 75),
          ],
        ),
      ),
    );
  }

  Widget _smallCard(String title, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: darkPurple,
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 5),
          Text(title, style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 8),
          Container(
            height: 4,
            width: 45,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ],
      ),
    );
  }

  Widget _info(String title, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(color: Colors.grey, fontSize: 12)),
        Text(
          value,
          style: const TextStyle(
            color: darkPurple,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}