import 'package:http/http.dart' as http;
import 'package:wearback_mobile/features/transactions/services/transaction_form_poster_stub.dart'
    if (dart.library.js_interop) 'package:wearback_mobile/features/transactions/services/transaction_form_poster_web.dart'
    as platform;

Future<http.Response> postTransactionForm({
  required Uri uri,
  required Map<String, String> headers,
  required Map<String, String> fields,
  required Duration timeout,
}) => platform.postTransactionForm(uri: uri, headers: headers, fields: fields, timeout: timeout);
