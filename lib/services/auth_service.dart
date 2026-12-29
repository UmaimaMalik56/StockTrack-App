import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../database/database_helper.dart';

class AuthService {
  static const int _iterations = 120000;
  static const int _keyLength = 32;

  static List<int> _pbkdf2(String password, List<int> salt) {
    final hmac = Hmac(sha256, utf8.encode(password));

    final block = Uint8List(salt.length + 4);
    block.setRange(0, salt.length, salt);
    block[block.length - 1] = 1;

    var u = hmac.convert(block).bytes;
    final result = List<int>.from(u);

    for (int i = 1; i < _iterations; i++) {
      u = hmac.convert(u).bytes;

      for (int j = 0; j < _keyLength; j++) {
        result[j] ^= u[j];
      }
    }

    return result;
  }

  static String _createPasswordHash(String password) {
    final random = Random.secure();

    final salt = List<int>.generate(
      16,
          (_) => random.nextInt(256),
    );

    final hash = _pbkdf2(password, salt);

    return 'pbkdf2_sha256\$$_iterations\$'
        '${base64UrlEncode(salt)}\$'
        '${base64UrlEncode(hash)}';
  }

  static bool _verifyPassword(String password, String storedHash) {
    try {
      final parts = storedHash.split('\$');

      if (parts.length != 4 || parts[0] != 'pbkdf2_sha256') {
        return false;
      }

      final iterations = int.parse(parts[1]);

      if (iterations != _iterations) return false;

      final salt = base64Url.decode(parts[2]);
      final originalHash = base64Url.decode(parts[3]);

      final newHash = _pbkdf2(password, salt);

      if (newHash.length != originalHash.length) return false;

      var difference = 0;

      for (int i = 0; i < newHash.length; i++) {
        difference |= newHash[i] ^ originalHash[i];
      }

      return difference == 0;
    } catch (_) {
      return false;
    }
  }

  // Password hashing is slow on purpose, so run it off the UI thread.
  static Future<String> _hashInBackground(String password) =>
      Isolate.run(() => _createPasswordHash(password));

  static Future<bool> _verifyInBackground(String password, String hash) =>
      Isolate.run(() => _verifyPassword(password, hash));

  Future<int> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final normalizedEmail = email.trim().toLowerCase();

    final existing = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [normalizedEmail],
    );

    if (existing.isNotEmpty) {
      throw Exception('Email is already registered.');
    }

    final passwordHash = await _hashInBackground(password);

    return db.insert('users', {
      'name': name.trim(),
      'email': normalizedEmail,
      'password_hash': passwordHash,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<int?> login({
    required String email,
    required String password,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final users = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [email.trim().toLowerCase()],
      limit: 1,
    );

    if (users.isEmpty) return null;

    final user = users.first;
    final storedHash = user['password_hash'] as String;

    if (!await _verifyInBackground(password, storedHash)) {
      return null;
    }

    return user['id'] as int;
  }

  Future<void> changePassword({
    required int userId,
    required String currentPassword,
    required String newPassword,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final users = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );

    if (users.isEmpty) {
      throw Exception('User account not found.');
    }

    final storedHash = users.first['password_hash'] as String;

    if (!await _verifyInBackground(currentPassword, storedHash)) {
      throw Exception('Current password is incorrect.');
    }

    final newHash = await _hashInBackground(newPassword);

    await db.update(
      'users',
      {'password_hash': newHash},
      where: 'id = ?',
      whereArgs: [userId],
    );
  }
}