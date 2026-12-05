import 'dart:convert';
import 'dart:io';

Future<({int statusCode, String body})?> githubHttpRequest({
  required String method,
  required Uri uri,
  required Map<String, String> headers,
  Object? jsonBody,
}) async {
  final client = HttpClient();
  try {
    final request = await client.openUrl(method, uri);
    headers.forEach((key, value) {
      request.headers.set(key, value);
    });
    request.headers.set(HttpHeaders.userAgentHeader, 'ForgeCommand-App');
    if (jsonBody != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(jsonBody));
    }
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    return (statusCode: response.statusCode, body: body);
  } finally {
    client.close(force: false);
  }
}
