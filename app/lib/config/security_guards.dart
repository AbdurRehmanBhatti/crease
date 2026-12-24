import 'dart:typed_data';

/// Shared client-side input validation and security helpers.
class CreaseSecurity {
  CreaseSecurity._();

  /// Maximum allowed avatar / team logo payload size (2 MiB).
  static const int maxAvatarBytes = 2 * 1024 * 1024;

  static final RegExp _uuidRegex = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  static final RegExp _supabaseAvatarUrlRegex = RegExp(
    r'^https://ajwqkcblakfojsbyqjqt\.supabase\.co/storage/v1/object/public/avatars/[0-9a-fA-F-]+/[A-Za-z0-9._-]+(\?v=[0-9]+)?$',
  );

  static final RegExp _googleAvatarUrlRegex = RegExp(
    r'^https://lh[3-6]\.googleusercontent\.com/[^\s"<>]+$',
  );

  /// Returns `true` only for canonical hyphenated UUID strings.
  static bool isValidUuid(String? value) {
    if (value == null) return false;
    return _uuidRegex.hasMatch(value.trim());
  }

  /// Inspects leading magic bytes and returns a safe raster image MIME type
  /// (`image/jpeg`, `image/png`, or `image/webp`), or `null` for any other
  /// payload (including SVG, HTML, scripts, or truncated headers).
  static String? detectImageMimeType(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return 'image/jpeg';
    }
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    return null;
  }

  /// Validates an avatar/logo upload payload against size cap and magic bytes.
  /// Returns the verified MIME type or throws an [ArgumentError].
  static String validateAvatarUpload(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw ArgumentError('Image file is empty.');
    }
    if (bytes.length > maxAvatarBytes) {
      throw ArgumentError('Image must be 2 MB or smaller.');
    }
    final mime = detectImageMimeType(bytes);
    if (mime == null) {
      throw ArgumentError('Only JPG, PNG, and WebP images are supported.');
    }
    return mime;
  }

  /// Validates an image URL against Crease's trusted HTTPS host allowlist.
  /// Returns `null` for untrusted hosts, cleartext HTTP, or malformed URLs.
  static String? sanitizeImageUrl(
    String? raw, {
    bool allowGoogleProfilePhotos = false,
  }) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty || trimmed.length > 1024) {
      return null;
    }
    if (_supabaseAvatarUrlRegex.hasMatch(trimmed)) {
      return trimmed;
    }
    if (allowGoogleProfilePhotos && _googleAvatarUrlRegex.hasMatch(trimmed)) {
      return trimmed;
    }
    return null;
  }
}

/// Typed exception for structured JSONB RPC error responses (`ok: false`).
class CreaseRpcException implements Exception {
  const CreaseRpcException(
    this.code, {
    this.retryAfterSeconds,
  });

  /// Machine-readable code returned by Postgres RPCs:
  /// `rate_limited`, `invalid_code`, `auth_required`, `already_claimed`,
  /// `player_not_found`, `invalid_name`, or `unknown`.
  final String code;
  final int? retryAfterSeconds;

  String get userMessage {
    switch (code) {
      case 'rate_limited':
        final secs = retryAfterSeconds ?? 60;
        final mins = (secs / 60).ceil().clamp(1, 60);
        return 'Too many invalid attempts. Please try again in $mins ${mins == 1 ? 'minute' : 'minutes'}.';
      case 'invalid_code':
        return 'Code not found or expired. Double-check the 6 digits.';
      case 'auth_required':
        return 'Please sign in to continue.';
      case 'already_claimed':
        return 'That player spot is already claimed by another account.';
      case 'player_not_found':
        return 'Player not found in this team.';
      case 'invalid_name':
        return 'Enter a valid player name (up to 80 characters).';
      default:
        return 'Could not complete request right now. Please try again.';
    }
  }

  @override
  String toString() => 'CreaseRpcException($code)';
}
