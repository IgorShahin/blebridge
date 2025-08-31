import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class StorageService {
  final _storage = const FlutterSecureStorage();
  static const _keyAuth = 'xiaomi_auth_key_hex';

  Future<void> saveAuthKeyHex(String hex) async {
    await _storage.write(key: _keyAuth, value: hex.trim());
  }

  Future<String?> readAuthKeyHex() => _storage.read(key: _keyAuth);

  Future<void> clearAuthKey() => _storage.delete(key: _keyAuth);
}
