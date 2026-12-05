class ApiConfig {
  ApiConfig._();

  static const baseUrl = String.fromEnvironment(
    'WEARBACK_API_BASE_URL',
    defaultValue: 'https://hudzaifah51-wearback.pws.cs.ui.ac.id',
  );

  static Uri get listingsEndpoint =>
      Uri.parse(baseUrl).resolve('/api/v1/listings/');
}
