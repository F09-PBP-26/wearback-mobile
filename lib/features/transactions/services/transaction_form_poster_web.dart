import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:http/http.dart' as http;

@JS('fetch')
external JSPromise<JSObject> _fetch(JSString url, JSObject init);

/// Sends a credentialed form POST with `redirect: 'manual'` on Flutter Web so
/// Django's 302 POST-Redirect-GET responses do not fail CORS redirect checks
/// in `XMLHttpRequest`.
Future<http.Response> postTransactionForm({
  required Uri uri,
  required Map<String, String> headers,
  required Map<String, String> fields,
  required Duration timeout,
}) async {
  final encodedBody = fields.entries
      .map((entry) => '${Uri.encodeQueryComponent(entry.key)}=${Uri.encodeQueryComponent(entry.value)}')
      .join('&');

  final headersObj = JSObject();
  headers.forEach((key, value) {
    final lower = key.toLowerCase();
    if (lower == 'cookie' || lower == 'referer') return;
    headersObj.setProperty(key.toJS, value.toJS);
  });

  final init = JSObject()
    ..setProperty('method'.toJS, 'POST'.toJS)
    ..setProperty('credentials'.toJS, 'include'.toJS)
    ..setProperty('redirect'.toJS, 'manual'.toJS)
    ..setProperty('headers'.toJS, headersObj)
    ..setProperty('body'.toJS, encodedBody.toJS);

  try {
    final jsResponse = await _fetch(uri.toString().toJS, init).toDart.timeout(timeout);
    final type = jsResponse.getProperty<JSString>('type'.toJS).toDart;
    final status = jsResponse.getProperty<JSNumber>('status'.toJS).toDartInt;
    if (type == 'opaqueredirect' || status == 0) {
      return http.Response('', 302);
    }
    final text = await jsResponse.callMethod<JSPromise<JSString>>('text'.toJS).toDart.timeout(timeout);
    return http.Response(text.toDart, status);
  } on TimeoutException {
    rethrow;
  } catch (error) {
    throw http.ClientException(error.toString(), uri);
  }
}
