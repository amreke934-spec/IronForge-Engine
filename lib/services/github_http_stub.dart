import 'dart:convert';

Future<({int statusCode, String body})?> githubHttpRequest({
  required String method,
  required Uri uri,
  required Map<String, String> headers,
  Object? jsonBody,
}) async {
  // Fallback when running without dart:io (e.g. unit-test stubs or non-IO platforms).
  final _ = jsonBody != null ? jsonEncode(jsonBody) : null;
  return null;
}
