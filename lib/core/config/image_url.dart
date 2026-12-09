String normalizeImageUrl(String rawUrl) {
  final trimmed = rawUrl.trim();
  if (trimmed.isEmpty) return '';

  final uri = Uri.tryParse(trimmed);
  if (uri == null) return trimmed;

  final host = uri.host.toLowerCase();
  if (host == 'drive.google.com' || host == 'drive.usercontent.google.com') {
    final queryId = uri.queryParameters['id']?.trim();
    if (queryId != null && queryId.isNotEmpty) {
      return 'https://lh3.googleusercontent.com/d/$queryId';
    }

    final segments = uri.pathSegments;
    final dIndex = segments.indexOf('d');
    if (dIndex != -1 && dIndex + 1 < segments.length) {
      final pathId = segments[dIndex + 1].trim();
      if (pathId.isNotEmpty) {
        return 'https://lh3.googleusercontent.com/d/$pathId';
      }
    }
  }

  return trimmed;
}
