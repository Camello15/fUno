import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../logic/models.dart';

/// Error ya traducido a un mensaje que se puede mostrar.
class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Único lugar que conoce HTTP y el formato JSON del backend.
class ApiClient {
  ApiClient({required this.baseUrl, http.Client? client})
    : _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;

  static const _timeout = Duration(seconds: 15);

  Future<List<LapResult>> sendBatch(List<Lap> laps) async {
    final body = await _request(
      () => _client.post(
        Uri.parse('$baseUrl/sync/batch'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({
          'laps': [
            for (final lap in laps)
              {
                'id': lap.id,
                'driver_id': lap.driverId,
                'track_id': lap.trackId,
                'lap_ms': lap.lapMs,
                'recorded_at': lap.recordedAt.toUtc().toIso8601String(),
              },
          ],
        }),
      ),
      (json) => [
        for (final item in json['results'] as List)
          LapResult(
            id: item['id'] as String,
            status: item['status'] as String,
            reason: item['reason'] as String?,
          ),
      ],
    );
    return body;
  }

  Future<LeaderboardUpdate> leaderboard(
    String trackId, {
    String? updatedAfter,
  }) => _request(
    () => _client.get(
      Uri.parse('$baseUrl/leaderboard').replace(
        queryParameters: {'track_id': trackId, 'updated_after': ?updatedAfter},
      ),
    ),
    (json) => LeaderboardUpdate(
      changed: json['changed'] as bool,
      serverTime: json['server_time'] as String,
      entries: [
        for (final item in json['entries'] as List)
          LeaderboardEntry(
            position: item['position'] as int,
            driverId: item['driver_id'] as String,
            bestLapMs: item['best_lap_ms'] as int,
            points: item['points'] as int,
          ),
      ],
    ),
  );

  Future<T> _request<T>(
    Future<http.Response> Function() send,
    T Function(Map<String, dynamic> json) parse,
  ) async {
    final http.Response response;
    try {
      response = await send().timeout(_timeout);
    } on Exception {
      // Sin red, servidor apagado o tiempo agotado: para el usuario es lo mismo.
      throw const ApiException('No se pudo conectar con el servidor.');
    }
    if (response.statusCode != 200) {
      throw ApiException('El servidor respondió ${response.statusCode}.');
    }
    try {
      return parse(jsonDecode(utf8.decode(response.bodyBytes)));
    } catch (_) {
      throw const ApiException('El servidor envió una respuesta inesperada.');
    }
  }
}
