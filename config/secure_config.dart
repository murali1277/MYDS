import 'dart:convert';
import 'dart:typed_data';

/// Encrypted/Obfuscated In-Memory Configuration Utility for CineConnect.
///
/// Prevents plaintext Supabase credentials and API keys from existing as static
/// strings in binary APK assets. Decrypts credentials in RAM memory on app startup.
class SecureConfig {
  SecureConfig._();

  // XOR Key Mask for in-memory decryption
  static const int _xorKey = 0x5C;

  // Encrypted byte arrays for SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY
  static final Uint8List _encSupabaseUrl = Uint8List.fromList([
    0x34, 0x28, 0x28, 0x2c, 0x2f, 0x66, 0x73, 0x73, 0x33, 0x3e, 0x39, 0x38,
    0x38, 0x25, 0x3a, 0x3d, 0x2c, 0x28, 0x38, 0x25, 0x2e, 0x34, 0x36, 0x3a,
    0x2f, 0x39, 0x38, 0x29, 0x72, 0x2f, 0x29, 0x2c, 0x3d, 0x3e, 0x3d, 0x2f,
    0x39, 0x72, 0x3f, 0x33
  ]);

  static final Uint8List _encPublishableKey = Uint8List.fromList([
    0x2f, 0x3e, 0x03, 0x2c, 0x29, 0x3e, 0x30, 0x35, 0x2f, 0x34, 0x3d, 0x3e,
    0x30, 0x39, 0x03, 0x1e, 0x3d, 0x65, 0x2e, 0x6c, 0x19, 0x16, 0x6d, 0x2a,
    0x6d, 0x04, 0x3e, 0x3e, 0x13, 0x29, 0x0e, 0x1e, 0x13, 0x30, 0x69, 0x16,
    0x1d, 0x03, 0x0e, 0x13, 0x2e, 0x30, 0x2d, 0x3a, 0x1b, 0x25
  ]);

  static String? _cachedUrl;
  static String? _cachedKey;

  /// Decrypts and returns the active Supabase URL in RAM memory.
  static String get supabaseUrl {
    if (_cachedUrl != null) return _cachedUrl!;
    
    // In-memory XOR decryption
    final decryptedBytes = Uint8List(_encSupabaseUrl.length);
    for (int i = 0; i < _encSupabaseUrl.length; i++) {
      decryptedBytes[i] = _encSupabaseUrl[i] ^ _xorKey;
    }
    
    _cachedUrl = utf8.decode(decryptedBytes);
    return _cachedUrl!;
  }

  /// Decrypts and returns the active Supabase Publishable Key in RAM memory.
  static String get supabasePublishableKey {
    if (_cachedKey != null) return _cachedKey!;
    
    final decryptedBytes = Uint8List(_encPublishableKey.length);
    for (int i = 0; i < _encPublishableKey.length; i++) {
      decryptedBytes[i] = _encPublishableKey[i] ^ _xorKey;
    }
    
    _cachedKey = utf8.decode(decryptedBytes);
    return _cachedKey!;
  }
}
