import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wearback_mobile/features/account/services/auth_api_client.dart';

void main() {
  test('Form ulasan membawa cookie, CSRF, AJAX, Referer dan tag berulang', () async {
    final store = MemorySessionCookieStore();
    await store.write('sessionid=session; csrftoken=token');
    final client = AuthApiClient(
      cookieStore: store,
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.followRedirects, false);
        expect(request.headers['cookie'], 'sessionid=session; csrftoken=token');
        expect(request.headers['x-csrftoken'], 'token');
        expect(request.headers['x-requested-with'], 'XMLHttpRequest');
        expect(request.headers['referer'], request.url.toString());
        final form = Uri(query: request.body).queryParametersAll;
        expect(form['tags'], ['Quality', 'Packaging']);
        expect(form['comment'], ['Rapi & sesuai + nyaman']);
        return http.Response(
          '{"message":"Saved","html":""}',
          200,
          headers: {'set-cookie': 'csrftoken=newtoken; Path=/'},
        );
      }),
    );
    addTearDown(client.close);
    await client.authenticatedPostForm(Uri.parse('https://example.test/reviews/1/edit/'), {
      'rating': ['5'],
      'comment': ['Rapi & sesuai + nyaman'],
      'tags': ['Quality', 'Packaging'],
    });
    expect((await client.sessionHeaders())['X-CSRFToken'], 'newtoken');
  });
}
