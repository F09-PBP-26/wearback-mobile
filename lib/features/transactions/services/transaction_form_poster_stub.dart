import 'package:http/http.dart' as http;

Future<http.Response> postTransactionForm({
  required Uri uri,
  required Map<String, String> headers,
  required Map<String, String> fields,
  required Duration timeout,
}) {
  throw UnsupportedError('Use http.Client directly on non-web platforms.');
}
