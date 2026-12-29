
import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import 'product_screen.dart';
import 'stock_screen.dart';
import 'sales_screen.dart';
import 'reports_screen.dart';
import 'settings_screen.dart';

class DashboardScreen extends StatefulWidget {
  final VoidCallback onLogout;
  final int userId;

  const DashboardScreen({
    super.key,
    required this.onLogout,
    required this.userId,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const Color background = Color(0xFFFAF7F2);
  static const Color lavender = Color(0xFFB9A5D5);
  static const Color purple = Color(0xFF9278B8);
  static const Color mint = Color(0xFFA7CDB8);
  static const Color pink = Color(0xFFE8B8C5);
  static const Color textColor = Color(0xFF554968);

  bool isLoading = true;

  int totalProducts = 0;
  int totalUnits = 0;
  int lowStockCount = 0;
  int totalTransactions = 0;

  double totalRevenue = 0;
  double estimatedProfit = 0;

  List<Map<String, dynamic>> recentSales = [];
  List<double> weeklySales = List.filled(7, 0);

  @override
  void initState() {
    super.initState();
    loadDashboard();
  }

  Future<void> loadDashboard() async {
    try {
      final db = await DatabaseHelper.instance.database;

      final products = await db.query(
        'products',
        where: 'user_id = ?',
        whereArgs: [widget.userId],
      );

      int units = 0;
      int lowStock = 0;

      for (final product in products) {
        final quantity =
            (product['quantity'] as num?)?.toInt() ?? 0;
        final minimum =
            (product['min_stock'] as num?)?.toInt() ?? 0;

        units += quantity;

        if (quantity <= minimum) {
          lowStock++;
        }
      }

      final sales = await db.query(
        'sales',
        where: 'user_id = ?',
        whereArgs: [widget.userId],
        orderBy: 'sale_date DESC',
      );

      double revenue = 0;

      for (final sale in sales) {
        revenue +=
            (sale['total_price'] as num?)?.toDouble() ?? 0;
      }

      final profitResult = await db.rawQuery('''
        SELECT SUM(
          (s.unit_price - p.purchase_price) * s.quantity
        ) AS profit
        FROM sales s
        INNER JOIN products p ON s.product_id = p.id
        WHERE s.user_id = ?
      ''', [widget.userId]);

      final profit =
          (profitResult.first['profit'] as num?)?.toDouble() ?? 0;

      final now = DateTime.now();

      final startDate = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(const Duration(days: 6));

      final dailyTotals = List<double>.filled(7, 0);

      for (final sale in sales) {
        final dateValue = sale['sale_date'];

        if (dateValue == null) continue;

        final saleDate = DateTime.tryParse(dateValue.toString());

        if (saleDate == null) continue;

        final day = DateTime(
          saleDate.year,
          saleDate.month,
          saleDate.day,
        );

        final difference = day.difference(startDate).inDays;

        if (difference >= 0 && difference < 7) {
          dailyTotals[difference] +=
              (sale['total_price'] as num?)?.toDouble() ?? 0;
        }
      }

      if (!mounted) return;

      setState(() {
        totalProducts = products.length;
        totalUnits = units;
        lowStockCount = lowStock;
        totalRevenue = revenue;
        estimatedProfit = profit;
        totalTransactions = sales.length;
        recentSales = sales.take(5).toList();
        weeklySales = dailyTotals;
        isLoading = false;
      });
    } catch (e) {
      debugPrint('Dashboard loading error: $e');

      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not load dashboard: $e'),
        ),
      );
    }
  }

  String money(double value) {
    return 'Rs. ${value.toStringAsFixed(2)}';
  }

  Future<void> openScreen(Widget screen) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );

    if (mounted) {
      await loadDashboard();
    }
  }

  Widget summaryCard(
      String title,
      String value,
      IconData icon,
      Color color,
      ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: color.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.25),
            child: Icon(icon, color: textColor),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  // Colorful two-column Quick Actions cards.
  Widget actionCard(
      String title,
      String subtitle,
      IconData icon,
      Color color,
      VoidCallback onTap,
      ) {
    return Card(
      color: Colors.white,
      elevation: 1,
      shadowColor: color.withValues(alpha: 0.2),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: color.withValues(alpha: 0.65),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: color.withValues(alpha: 0.35),
                child: Icon(
                  icon,
                  color: textColor,
                  size: 23,
                ),
              ),
              const SizedBox(height: 9),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget weeklyChart() {
    final maxValue = weeklySales.fold<double>(
      0,
          (previous, value) =>
      value > previous ? value : previous,
    );

    final today = DateTime.now();

    final startDate = DateTime(
      today.year,
      today.month,
      today.day,
    ).subtract(const Duration(days: 6));

    const labels = [
      'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Sales Overview',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Sales revenue over the last 7 days',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 155,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(7, (index) {
                final value = weeklySales[index];

                final barHeight = maxValue == 0
                    ? 5.0
                    : (value / maxValue * 105)
                    .clamp(5.0, 105.0);

                final date = startDate.add(
                  Duration(days: index),
                );

                return Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        value >= 1000
                            ? '${(value / 1000).toStringAsFixed(1)}k'
                            : value.toStringAsFixed(0),
                        style: const TextStyle(
                          fontSize: 9,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Container(
                        height: barHeight,
                        width: 22,
                        decoration: BoxDecoration(
                          color: index == 6 ? pink : lavender,
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        labels[date.weekday - 1],
                        style: const TextStyle(
                          fontSize: 10,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget recentSalesSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Recent Sales',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 12),
          if (recentSales.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'No sales recorded yet.',
                style: TextStyle(color: Colors.grey),
              ),
            )
          else
            ...recentSales.map((sale) {
              final name =
                  sale['product_name']?.toString() ?? 'Product';

              final quantity =
                  (sale['quantity'] as num?)?.toInt() ?? 0;

              final amount =
                  (sale['total_price'] as num?)?.toDouble() ?? 0;

              final date =
                  sale['sale_date']?.toString() ?? '';

              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFF3EAF8),
                  child: Icon(
                    Icons.shopping_bag_outlined,
                    color: purple,
                  ),
                ),
                title: Text(
                  name,
                  style: const TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  '$quantity units • ${date.length >= 10 ? date.substring(0, 10) : date}',
                ),
                trailing: Text(
                  money(amount),
                  style: const TextStyle(
                    color: purple,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              );
            }),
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
        elevation: 0,
        title: const Text(
          'StockTrack',
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            onPressed: loadDashboard,
            icon: const Icon(Icons.refresh, color: purple),
            tooltip: 'Refresh dashboard',
          ),
          IconButton(
            onPressed: widget.onLogout,
            icon: const Icon(Icons.logout, color: purple),
            tooltip: 'Logout',
          ),
        ],
      ),
      body: isLoading
          ? const Center(
        child: CircularProgressIndicator(color: purple),
      )
          : RefreshIndicator(
        color: purple,
        onRefresh: loadDashboard,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Welcome section
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFFE8DDF3),
                    Color(0xFFE1F0E7),
                  ],
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Welcome Back!',
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Manage your inventory and keep track of your business.',
                    style: TextStyle(
                      color: textColor,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            // Quick Actions moved near the top
            const Text(
              'Quick Actions',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),

            const SizedBox(height: 5),

            const Text(
              'Choose what you want to manage',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey,
              ),
            ),

            const SizedBox(height: 12),

            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.35,
              children: [
                actionCard(
                  'Add Products',
                  'Add, edit and delete products',
                  Icons.inventory_2_outlined,
                  lavender,
                      () => openScreen(
                    ProductScreen(userId: widget.userId),
                  ),
                ),
                actionCard(
                  'Manage Stock',
                  'Add or reduce inventory',
                  Icons.warehouse_outlined,
                  mint,
                      () => openScreen(
                    StockScreen(userId: widget.userId),
                  ),
                ),
                actionCard(
                  'Record Sales',
                  'Create a sales transaction',
                  Icons.point_of_sale,
                  pink,
                      () => openScreen(
                    SalesScreen(userId: widget.userId),
                  ),
                ),
                actionCard(
                  'View Reports',
                  'Check business performance',
                  Icons.bar_chart,
                  const Color(0xFFD8C8EB),
                      () => openScreen(
                    ReportsScreen(userId: widget.userId),
                  ),
                ),
                actionCard(
                  'Settings',
                  'Profile and app preferences',
                  Icons.settings_outlined,
                  const Color(0xFFF1DCE5),
                      () => openScreen(
                    SettingsScreen(
                      userId: widget.userId,
                      onLogout: widget.onLogout,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Business overview
            const Text(
              'Business Overview',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),

            const SizedBox(height: 12),

            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.25,
              children: [
                summaryCard(
                  'Total Products',
                  '$totalProducts',
                  Icons.inventory_2_outlined,
                  lavender,
                ),
                summaryCard(
                  'Stock Units',
                  '$totalUnits',
                  Icons.warehouse_outlined,
                  mint,
                ),
                summaryCard(
                  'Sales Revenue',
                  money(totalRevenue),
                  Icons.currency_exchange,
                  pink,
                ),
                summaryCard(
                  'Estimated Profit',
                  money(estimatedProfit),
                  Icons.trending_up,
                  const Color(0xFFD8C8EB),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Low stock alert
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: lowStockCount > 0
                    ? const Color(0xFFFFF0F0)
                    : const Color(0xFFEAF5ED),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(
                    lowStockCount > 0
                        ? Icons.warning_amber_rounded
                        : Icons.check_circle_outline,
                    color: lowStockCount > 0
                        ? Colors.redAccent
                        : Colors.green,
                    size: 30,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        Text(
                          lowStockCount > 0
                              ? 'Low Stock Alert'
                              : 'Stock Looking Good',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: textColor,
                          ),
                        ),
                        Text(
                          lowStockCount > 0
                              ? '$lowStockCount products need attention.'
                              : 'No products are below their minimum stock level.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: textColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            weeklyChart(),

            const SizedBox(height: 22),

            recentSalesSection(),

            const SizedBox(height: 20),

            Center(
              child: Text(
                '$totalTransactions total sales transactions',
                style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 12,
                ),
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
