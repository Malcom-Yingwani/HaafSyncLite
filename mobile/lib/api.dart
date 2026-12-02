import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models/asset.dart';

/// Where the backend lives. 10.0.2.2 is how the Android emulator reaches the
/// computer it runs on. Override with --dart-define=API_URL=http://...
const apiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://10.0.2.2:8000',
);

/// The WebSocket address: same host, ws:// instead of http://.
final wsUrl = '${apiUrl.replaceFirst('http', 'ws')}/ws';

const _headers = {'Content-Type': 'application/json'};

/// Give up on a request after this long, so a dead connection fails instead
/// of hanging (this is what lets the app notice it is offline).
const _timeout = Duration(seconds: 10);

/// Thrown on HTTP 409: someone else changed the asset first.
/// [current] is the latest version from the server.
class ConflictException implements Exception {
  ConflictException(this.current);

  final Asset current;
}

/// Thrown on HTTP 404: the asset no longer exists.
class NotFoundException implements Exception {}

/// Turns a response into JSON data, or into the right typed exception.
dynamic _parseResponse(http.Response response) {
  if (response.statusCode == 409) {
    throw ConflictException(
      Asset.fromJson(jsonDecode(response.body) as Map<String, dynamic>),
    );
  }
  if (response.statusCode == 404) {
    throw NotFoundException();
  }
  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw Exception('Request failed (${response.statusCode})');
  }
  return jsonDecode(response.body);
}

Future<List<Asset>> listAssets() async {
  final response =
      await http.get(Uri.parse('$apiUrl/assets')).timeout(_timeout);
  final data = _parseResponse(response) as List<dynamic>;
  return data
      .map((item) => Asset.fromJson(item as Map<String, dynamic>))
      .toList();
}

Future<Asset> createAsset({
  required String name,
  required String location,
  required Status status,
  String? note,
  required String clientId,
}) async {
  final response = await http
      .post(
        Uri.parse('$apiUrl/assets'),
        headers: _headers,
        body: jsonEncode({
          'name': name,
          'location': location,
          'status': status.apiValue,
          'note': note,
          'client_id': clientId,
        }),
      )
      .timeout(_timeout);
  return Asset.fromJson(_parseResponse(response) as Map<String, dynamic>);
}

/// Update an asset. [changes] holds only the fields that changed, and
/// [version] is the version this client last saw.
Future<Asset> updateAsset(
  String id,
  Map<String, dynamic> changes,
  int version,
  String clientId,
) async {
  final response = await http
      .patch(
        Uri.parse('$apiUrl/assets/$id'),
        headers: _headers,
        body: jsonEncode({
          ...changes,
          'version': version,
          'client_id': clientId,
        }),
      )
      .timeout(_timeout);
  return Asset.fromJson(_parseResponse(response) as Map<String, dynamic>);
}

Future<Asset> deleteAsset(String id, int version) async {
  final uri = Uri.parse('$apiUrl/assets/$id')
      .replace(queryParameters: {'version': '$version'});
  final response = await http.delete(uri).timeout(_timeout);
  return Asset.fromJson(_parseResponse(response) as Map<String, dynamic>);
}
