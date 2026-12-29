import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Structured user-facing exception for network, parsing, and engine failures.
class AppException implements Exception {
  const AppException(this.message, {this.code, this.cause});
  final String message;
  final String? code;
  final Object? cause;

  @override
  String toString() => message;
}

/// Lightweight cooperative cancellation token for imports and engine runs.
class CancelToken {
  bool _cancelled = false;
  bool get isCancelled => _cancelled;
  void cancel() => _cancelled = true;
}

/// Respectful HTTP client with descriptive User-Agent, timeouts, and backoff.
class ApiClient {
  ApiClient({
    http.Client? client,
    this.userAgent =
        'ChessDNA/1.0 (+https://github.com/VedantVanga06/Chess-DNA)',
    this.defaultTimeout = const Duration(seconds: 20),
    this.maxRetries = 2,
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String userAgent;
  final Duration defaultTimeout;
  final int maxRetries;

  Future<http.Response> get(
    Uri uri, {
    String accept = 'application/json',
    CancelToken? cancelToken,
    Duration? timeout,
  }) async {
    var attempt = 0;
    while (true) {
      if (cancelToken?.isCancelled ?? false) {
        throw const AppException('Request cancelled.', code: 'cancelled');
      }
      attempt += 1;
      try {
        final response = await _client
            .get(uri, headers: {'Accept': accept, 'User-Agent': userAgent})
            .timeout(timeout ?? defaultTimeout);

        if (response.statusCode == 429 || response.statusCode >= 500) {
          if (attempt <= maxRetries) {
            final delayMs = 700 * (1 << (attempt - 1));
            await Future<void>.delayed(Duration(milliseconds: delayMs));
            continue;
          }
          if (response.statusCode == 429) {
            throw const AppException(
              'Rate limit reached. Please wait a moment before retrying.',
              code: 'rate_limit',
            );
          }
          throw AppException(
            'The chess server returned HTTP ${response.statusCode}. Try again later.',
            code: 'http_${response.statusCode}',
          );
        }
        if (response.statusCode == 404) {
          throw const AppException(
            'Player or resource not found. Check the username spelling.',
            code: 'not_found',
          );
        }
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw AppException(
            'Unexpected response (HTTP ${response.statusCode}).',
            code: 'http_${response.statusCode}',
          );
        }
        return response;
      } on TimeoutException catch (e) {
        if (attempt <= maxRetries) continue;
        throw AppException(
          'Connection timed out. Check your internet connection or use offline imports.',
          code: 'timeout',
          cause: e,
        );
      } on SocketException catch (e) {
        throw AppException(
          'You appear to be offline. Imported games and offline packs remain available.',
          code: 'offline',
          cause: e,
        );
      } on AppException {
        rethrow;
      } catch (e) {
        throw AppException(
          'Network request failed. Please try again later.',
          code: 'network_error',
          cause: e,
        );
      }
    }
  }

  Future<String> getStreamedText(
    Uri uri, {
    String accept = 'application/x-ndjson',
    CancelToken? cancelToken,
    Duration? timeout,
    void Function(int bytesReceived)? onProgress,
  }) async {
    if (cancelToken?.isCancelled ?? false) {
      throw const AppException('Request cancelled.', code: 'cancelled');
    }
    try {
      final request = http.Request('GET', uri)
        ..headers['Accept'] = accept
        ..headers['User-Agent'] = userAgent;
      final streamed = await _client
          .send(request)
          .timeout(timeout ?? const Duration(seconds: 45));
      if (streamed.statusCode == 404) {
        throw const AppException(
          'Player not found on Lichess. Check the username spelling.',
          code: 'not_found',
        );
      }
      if (streamed.statusCode == 429) {
        throw const AppException(
          'Lichess rate limit reached. Wait a minute and try again.',
          code: 'rate_limit',
        );
      }
      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        throw AppException(
          'Lichess returned HTTP ${streamed.statusCode}.',
          code: 'http_${streamed.statusCode}',
        );
      }

      final bytes = <int>[];
      await for (final chunk in streamed.stream.timeout(
        const Duration(seconds: 45),
      )) {
        if (cancelToken?.isCancelled ?? false) {
          throw const AppException('Import cancelled.', code: 'cancelled');
        }
        bytes.addAll(chunk);
        onProgress?.call(bytes.length);
        if (bytes.length > 25 * 1024 * 1024) {
          throw const AppException(
            'Response exceeded the 25 MB safety limit. Narrow the date range or game count.',
            code: 'too_large',
          );
        }
      }
      return String.fromCharCodes(bytes);
    } on AppException {
      rethrow;
    } on SocketException catch (e) {
      throw AppException(
        'Offline right now. Cached games, puzzles, and lessons remain ready.',
        code: 'offline',
        cause: e,
      );
    } on TimeoutException catch (e) {
      throw AppException(
        'Stream timed out before completing. Try fewer games or a shorter range.',
        code: 'timeout',
        cause: e,
      );
    } catch (e) {
      throw AppException(
        'Could not download games from Lichess. Please retry shortly.',
        code: 'network_error',
        cause: e,
      );
    }
  }

  void close() => _client.close();
}
