import 'package:flutter_test/flutter_test.dart';
import 'package:wearback_mobile/core/config/api_config.dart';

void main() {
  group('ApiConfig', () {
    test('resolves default listings and reviews endpoints', () {
      expect(ApiConfig.listingsEndpoint.toString(), 'https://hudzaifah51-wearback.pws.cs.ui.ac.id/api/v1/listings/');
      expect(ApiConfig.reviewsEndpoint.toString(), 'https://hudzaifah51-wearback.pws.cs.ui.ac.id/api/reviews/');
      expect(ApiConfig.registerEndpoint.toString(), 'https://hudzaifah51-wearback.pws.cs.ui.ac.id/api/auth/register/');
      expect(ApiConfig.loginEndpoint.toString(), 'https://hudzaifah51-wearback.pws.cs.ui.ac.id/api/auth/login/');
      expect(ApiConfig.logoutEndpoint.toString(), 'https://hudzaifah51-wearback.pws.cs.ui.ac.id/api/auth/logout/');
      expect(ApiConfig.profileEndpoint.toString(), 'https://hudzaifah51-wearback.pws.cs.ui.ac.id/api/auth/profile/');
      expect(ApiConfig.dropoffEndpoint.toString(), 'https://hudzaifah51-wearback.pws.cs.ui.ac.id/api/v1/dropoff/');
    });

    test('normalizes custom base URLs with or without trailing paths', () {
      expect(
        ApiConfig.resolveEndpoint('/api/v1/listings/', origin: 'https://staging.example.com/').toString(),
        'https://staging.example.com/api/v1/listings/',
      );
      expect(
        ApiConfig.resolveEndpoint('/api/v1/listings/', origin: 'http://10.0.2.2:8000/api/v1/').toString(),
        'http://10.0.2.2:8000/api/v1/listings/',
      );
    });

    test('rejects invalid base URLs and relative paths', () {
      expect(() => ApiConfig.resolveEndpoint('/api/v1/listings/', origin: 'not-a-url'), throwsFormatException);
      expect(() => ApiConfig.resolveEndpoint('/api/v1/listings/', origin: 'ftp://example.com'), throwsFormatException);
      expect(() => ApiConfig.resolveEndpoint('api/v1/listings/'), throwsArgumentError);
    });
  });
}
