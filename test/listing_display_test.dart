import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wearback_mobile/features/listings/widgets/listing_display.dart';

void main() {
  group('normalizeListingImageUrl', () {
    test('returns empty string for empty or whitespace input', () {
      expect(normalizeListingImageUrl(''), '');
      expect(normalizeListingImageUrl('   '), '');
    });

    test('rewrites Google Drive file view links to direct googleusercontent URL', () {
      expect(
        normalizeListingImageUrl('https://drive.google.com/file/d/1AbCdEfGhIjKlMnOpQrStUvWxYz/view?usp=sharing'),
        'https://lh3.googleusercontent.com/d/1AbCdEfGhIjKlMnOpQrStUvWxYz',
      );
    });

    test('rewrites Google Drive uc, open, and thumbnail links using id query param', () {
      expect(
        normalizeListingImageUrl('https://drive.google.com/uc?export=view&id=FILE_123'),
        'https://lh3.googleusercontent.com/d/FILE_123',
      );
      expect(
        normalizeListingImageUrl('https://drive.google.com/open?id=FILE_456'),
        'https://lh3.googleusercontent.com/d/FILE_456',
      );
      expect(
        normalizeListingImageUrl('https://drive.google.com/thumbnail?id=FILE_789&sz=w1000'),
        'https://lh3.googleusercontent.com/d/FILE_789',
      );
      expect(
        normalizeListingImageUrl('https://drive.usercontent.google.com/download?id=FILE_000&export=view'),
        'https://lh3.googleusercontent.com/d/FILE_000',
      );
    });

    test('leaves non-Drive URLs untouched', () {
      expect(
        normalizeListingImageUrl('  https://example.com/images/jacket.jpg  '),
        'https://example.com/images/jacket.jpg',
      );
      expect(
        normalizeListingImageUrl('https://lh3.googleusercontent.com/d/ALREADY_DIRECT'),
        'https://lh3.googleusercontent.com/d/ALREADY_DIRECT',
      );
    });
  });

  test('web/index.html omits Referer on cross-origin image requests to avoid lh3 HTTP 429', () {
    final indexHtml = File('web/index.html').readAsStringSync();
    expect(
      RegExp(r'''<meta\s+name=["']referrer["']\s+content=["'](same-origin|no-referrer)["']\s*/?>''')
          .hasMatch(indexHtml),
      isTrue,
      reason: 'Google Drive lh3.googleusercontent.com returns HTTP 429 when browsers send a cross-origin Referer.',
    );
  });
}
