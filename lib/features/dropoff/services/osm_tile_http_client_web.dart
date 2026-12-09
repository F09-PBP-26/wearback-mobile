import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

@JS('fetch')
external JSPromise<JSObject> _fetch(JSString url, JSObject init);

/// Sends tile requests with `referrerPolicy: 'origin'` on Flutter Web so
/// OpenStreetMap receives a valid `Referer` even though `web/index.html` sets
/// `same-origin` to avoid Google Drive image 429s.
class _OsmWebTileClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final init = JSObject()
      ..setProperty('method'.toJS, request.method.toJS)
      ..setProperty('referrerPolicy'.toJS, 'origin'.toJS);

    if (request.headers.isNotEmpty) {
      final headersObj = JSObject();
      request.headers.forEach((key, value) {
        final lower = key.toLowerCase();
        if (lower == 'user-agent' || lower == 'referer') return;
        headersObj.setProperty(key.toJS, value.toJS);
      });
      init.setProperty('headers'.toJS, headersObj);
    }

    try {
      final jsResponse = await _fetch(request.url.toString().toJS, init).toDart;
      final status = jsResponse.getProperty<JSNumber>('status'.toJS).toDartInt;
      final arrayBuffer = await jsResponse.callMethod<JSPromise<JSArrayBuffer>>('arrayBuffer'.toJS).toDart;
      final bytes = arrayBuffer.toDart.asUint8List();

      final responseHeaders = <String, String>{};
      final jsHeaders = jsResponse.getProperty<JSObject>('headers'.toJS);
      jsHeaders.callMethod<JSAny?>(
        'forEach'.toJS,
        ((JSString value, JSString key) {
          responseHeaders[key.toDart.toLowerCase()] = value.toDart;
        }).toJS,
      );

      return http.StreamedResponse(
        Stream<Uint8List>.value(bytes),
        status,
        contentLength: bytes.length,
        request: request,
        headers: responseHeaders,
      );
    } catch (error) {
      throw http.ClientException(error.toString(), request.url);
    }
  }
}

http.Client createOsmTileHttpClient() => _OsmWebTileClient();
