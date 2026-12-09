class ApiConfig {
  ApiConfig._();

  static const defaultBaseUrl = 'https://hudzaifah51-wearback.pws.cs.ui.ac.id';

  static const baseUrl = String.fromEnvironment('WEARBACK_API_BASE_URL', defaultValue: defaultBaseUrl);

  /// Resolves an absolute API [path] (e.g. `/api/v1/listings/`) against [origin].
  ///
  /// Rejects non-HTTP(S) schemes or empty hosts at call time so malformed
  /// `WEARBACK_API_BASE_URL` overrides fail loudly instead of silently misrouting.
  static Uri resolveEndpoint(String path, {String origin = baseUrl}) {
    final normalizedOrigin = origin.trim();
    final parsed = Uri.tryParse(normalizedOrigin);
    if (parsed == null || (parsed.scheme != 'http' && parsed.scheme != 'https') || parsed.host.isEmpty) {
      throw FormatException('Invalid WEARBACK_API_BASE_URL: "$origin"');
    }
    if (!path.startsWith('/')) {
      throw ArgumentError.value(path, 'path', 'API endpoint path must start with "/"');
    }
    return parsed.resolve(path);
  }

  static Uri get listingsEndpoint => resolveEndpoint('/api/v1/listings/');
  static Uri get auctionsEndpoint => resolveEndpoint('/api/auctions/');
  static Uri get cartEndpoint => resolveEndpoint('/api/v1/cart/');
  static Uri get dropoffEndpoint => resolveEndpoint('/api/v1/dropoff/');
  static Uri get transactionsHistoryEndpoint => resolveEndpoint('/api/v1/transactions/history/');
  static Uri transactionDropoffEndpoint(int transactionId) => resolveEndpoint('/dropoff/$transactionId/');
  static Uri transactionPayEndpoint(int transactionId) => resolveEndpoint('/transactions/$transactionId/pay/');

  /// Note: Django reviews endpoint currently uses `/api/reviews/` (not `/api/v1/reviews/`).
  static Uri get reviewsEndpoint => resolveEndpoint('/api/reviews/');
  static Uri get reviewActionsEndpoint => resolveEndpoint('/reviews/');
  static Uri get reviewOrdersEndpoint => resolveEndpoint('/api/v1/transactions/history/');

  static Uri get registerEndpoint => resolveEndpoint('/api/auth/register/');
  static Uri get loginEndpoint => resolveEndpoint('/api/auth/login/');
  static Uri get logoutEndpoint => resolveEndpoint('/api/auth/logout/');
  static Uri get profileEndpoint => resolveEndpoint('/api/auth/profile/');
}
