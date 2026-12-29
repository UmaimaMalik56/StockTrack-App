import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../services/auth_service.dart';

class SettingsScreen extends StatefulWidget {
  final int userId;
  final VoidCallback onLogout;

  const SettingsScreen({
    super.key,
    required this.userId,
    required this.onLogout,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const Color background = Color(0xFFFAF7F2);
  static const Color purple = Color(0xFF9278B8);
  static const Color lavender = Color(0xFFB9A5D5);
  static const Color mint = Color(0xFFA7CDB8);
  static const Color pink = Color(0xFFE8B8C5);
  static const Color textColor = Color(0xFF554968);

  final AuthService authService = AuthService();

  Map<String, dynamic>? user;
  String databasePath = '';
  int productCount = 0;

  bool isLoading = true;
  int selectedTheme = 0;

  @override
  void initState() {
    super.initState();
    loadSettings();
  }

  Future<void> loadSettings() async {
    try {
      final db = await DatabaseHelper.instance.database;

      final users = await db.query(
        'users',
        where: 'id = ?',
        whereArgs: [widget.userId],
        limit: 1,
      );

      final products = await db.rawQuery(
        'SELECT COUNT(*) AS total FROM products WHERE user_id = ?',
        [widget.userId],
      );

      final path = await DatabaseHelper.instance.getDatabasePath();

      if (!mounted) return;

      setState(() {
        user = users.isNotEmpty ? users.first : null;
        productCount =
            (products.first['total'] as num?)?.toInt() ?? 0;
        databasePath = path;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load settings: $e')),
      );
    }
  }

  Future<void> changePasswordDialog() async {
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();

    final formKey = GlobalKey<FormState>();

    bool obscureCurrent = true;
    bool obscureNew = true;
    bool obscureConfirm = true;

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: background,
              title: const Text(
                'Change Password',
                style: TextStyle(color: textColor),
              ),
              content: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: currentController,
                        obscureText: obscureCurrent,
                        decoration: InputDecoration(
                          labelText: 'Current password',
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscureCurrent
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                            ),
                            onPressed: () {
                              setDialogState(() {
                                obscureCurrent = !obscureCurrent;
                              });
                            },
                          ),
                        ),
                        validator: (value) =>
                        value == null || value.isEmpty
                            ? 'Enter your current password'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: newController,
                        obscureText: obscureNew,
                        decoration: InputDecoration(
                          labelText: 'New password',
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscureNew
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                            ),
                            onPressed: () {
                              setDialogState(() {
                                obscureNew = !obscureNew;
                              });
                            },
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.length < 8) {
                            return 'Use at least 8 characters';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: confirmController,
                        obscureText: obscureConfirm,
                        decoration: InputDecoration(
                          labelText: 'Confirm new password',
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscureConfirm
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                            ),
                            onPressed: () {
                              setDialogState(() {
                                obscureConfirm = !obscureConfirm;
                              });
                            },
                          ),
                        ),
                        validator: (value) =>
                        value != newController.text
                            ? 'Passwords do not match'
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: lavender,
                    foregroundColor: textColor,
                  ),
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;

                    try {
                      await authService.changePassword(
                        userId: widget.userId,
                        currentPassword: currentController.text,
                        newPassword: newController.text,
                      );

                      if (!dialogContext.mounted) return;

                      Navigator.pop(dialogContext);

                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Password changed successfully!'),
                        ),
                      );
                    } catch (e) {
                      if (!dialogContext.mounted) return;

                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        SnackBar(
                          content: Text(
                            e.toString().replaceFirst('Exception: ', ''),
                          ),
                        ),
                      );
                    }
                  },
                  child: const Text('Update Password'),
                ),
              ],
            );
          },
        );
      },
    );

    // Let the dialog finish closing before disposing its controllers.
    await Future.delayed(const Duration(milliseconds: 400));
    currentController.dispose();
    newController.dispose();
    confirmController.dispose();
  }

  Widget settingTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    VoidCallback? onTap,
  }) {
    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.3),
          child: Icon(icon, color: textColor),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: textColor,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(subtitle),
        trailing: const Icon(
          Icons.arrow_forward_ios,
          size: 15,
          color: purple,
        ),
        onTap: onTap,
      ),
    );
  }

  void showDatabaseInfo() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: background,
        title: const Text(
          'Database Information',
          style: TextStyle(color: textColor),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Database name: stocktrack.db'),
            const SizedBox(height: 10),
            Text('Products: $productCount'),
            const SizedBox(height: 10),
            const Text('Database type: SQLite'),
            const SizedBox(height: 10),
            const Text('Database location:'),
            const SizedBox(height: 5),
            SelectableText(
              databasePath,
              style: const TextStyle(fontSize: 11),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void showThemeDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: background,
          title: const Text(
            'Choose a Theme',
            style: TextStyle(color: textColor),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              themeOption(
                'Lavender Dream',
                lavender,
                0,
                setDialogState,
              ),
              themeOption(
                'Mint Fresh',
                mint,
                1,
                setDialogState,
              ),
              themeOption(
                'Blush Pink',
                pink,
                2,
                setDialogState,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  Widget themeOption(
      String name,
      Color color,
      int index,
      StateSetter setDialogState,
      ) {
    return RadioListTile<int>(
      value: index,
      groupValue: selectedTheme,
      activeColor: purple,
      title: Text(name),
      secondary: CircleAvatar(
        backgroundColor: color,
        radius: 13,
      ),
      onChanged: (value) {
        if (value == null) return;

        setDialogState(() {
          selectedTheme = value;
        });

        setState(() {
          selectedTheme = value;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = user?['name']?.toString() ?? 'User';
    final email = user?['email']?.toString() ?? '';

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        elevation: 0,
        iconTheme: const IconThemeData(color: textColor),
        title: const Text(
          'Settings',
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: isLoading
          ? const Center(
        child: CircularProgressIndicator(color: purple),
      )
          : ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  Color(0xFFE8DDF3),
                  Color(0xFFE1F0E7),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                const CircleAvatar(
                  radius: 38,
                  backgroundColor: Colors.white,
                  child: Icon(
                    Icons.person,
                    size: 42,
                    color: purple,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  email,
                  style: const TextStyle(color: textColor),
                ),
                const SizedBox(height: 8),
                const Text(
                  'StockTrack Account',
                  style: TextStyle(
                    color: textColor,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 25),

          const Text(
            'Account',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 17,
              color: textColor,
            ),
          ),

          const SizedBox(height: 10),

          settingTile(
            icon: Icons.person_outline,
            title: 'My Profile',
            subtitle: 'View your account information',
            color: lavender,
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  backgroundColor: background,
                  title: const Text('My Profile'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Name: $name'),
                      const SizedBox(height: 10),
                      Text('Email: $email'),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              );
            },
          ),

          settingTile(
            icon: Icons.lock_outline,
            title: 'Change Password',
            subtitle: 'Update your account password',
            color: mint,
            onTap: changePasswordDialog,
          ),

          const SizedBox(height: 22),

          const Text(
            'Appearance',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 17,
              color: textColor,
            ),
          ),

          const SizedBox(height: 10),

          settingTile(
            icon: Icons.palette_outlined,
            title: 'App Theme',
            subtitle: 'Choose your preferred pastel color',
            color: pink,
            onTap: showThemeDialog,
          ),

          const SizedBox(height: 22),

          const Text(
            'Application',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 17,
              color: textColor,
            ),
          ),

          const SizedBox(height: 10),

          settingTile(
            icon: Icons.storage_outlined,
            title: 'Database Information',
            subtitle: 'View SQLite database details',
            color: lavender,
            onTap: showDatabaseInfo,
          ),

          settingTile(
            icon: Icons.info_outline,
            title: 'About StockTrack',
            subtitle: 'Inventory management application',
            color: mint,
            onTap: () {
              showAboutDialog(
                context: context,
                applicationName: 'StockTrack',
                applicationVersion: '1.0.0',
                applicationLegalese:
                'Inventory and Sales Management App',
              );
            },
          ),

          const SizedBox(height: 25),

          ElevatedButton.icon(
            onPressed: widget.onLogout,
            icon: const Icon(Icons.logout),
            label: const Text('Logout'),
            style: ElevatedButton.styleFrom(
              backgroundColor: pink,
              foregroundColor: textColor,
              minimumSize: const Size(double.infinity, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
          ),

          const SizedBox(height: 20),
        ],
      ),
    );
  }
}