import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../network/api_client.dart';

/// Compile-time flag enabled only for the lightweight APK build variant:
/// `--dart-define=EXTERNAL_NNUE=true` paired with `-PstockfishEmbedNnue=false`.
const bool kExternalNnue = bool.fromEnvironment(
  'EXTERNAL_NNUE',
  defaultValue: false,
);

/// Describes an official Stockfish 18 NNUE network file.
class NnueAssetSpec {
  const NnueAssetSpec({
    required this.fileName,
    required this.url,
    required this.expectedBytes,
    required this.sha256Hex,
  });

  final String fileName;
  final String url;
  final int expectedBytes;
  final String sha256Hex;
}

class EngineAssetStatus {
  const EngineAssetStatus({
    required this.isEmbedded,
    required this.isReady,
    required this.installedBytes,
    required this.totalRequiredBytes,
    this.bigNetPath,
    this.smallNetPath,
  });

  final bool isEmbedded;
  final bool isReady;
  final int installedBytes;
  final int totalRequiredBytes;
  final String? bigNetPath;
  final String? smallNetPath;

  String get summaryLabel {
    if (isEmbedded) return 'Stockfish 18 bundled offline';
    if (isReady) return 'Offline engine ready';
    final mb = (totalRequiredBytes / (1024 * 1024)).toStringAsFixed(0);
    return 'Download engine data (~$mb MB) for offline analysis';
  }
}

/// Manages optional external Stockfish 18 NNUE weight files for the lightweight APK.
///
/// In the default full-offline APK ([kExternalNnue] == false), Stockfish ships with
/// both networks compiled in and [checkStatus] immediately reports ready.
class EngineAssetManager {
  EngineAssetManager({
    this._client,
    Future<Directory> Function()? supportDirProvider,
  }) : _supportDirProvider = supportDirProvider ?? getApplicationSupportDirectory;

  final http.Client? _client;
  final Future<Directory> Function() _supportDirProvider;

  /// Verified official Stockfish 18 NNUE files matching `evaluate.h`.
  static const NnueAssetSpec bigNet = NnueAssetSpec(
    fileName: 'nn-c288c895ea92.nnue',
    url: 'https://tests.stockfishchess.org/api/nn/nn-c288c895ea92.nnue',
    expectedBytes: 108919594,
    sha256Hex:
        'c288c895ea924429ea9092e3f36b2b3c1f00f2a3a4c759ff7e57e79e3b43e4a7',
  );

  static const NnueAssetSpec smallNet = NnueAssetSpec(
    fileName: 'nn-37f18f62d772.nnue',
    url: 'https://tests.stockfishchess.org/api/nn/nn-37f18f62d772.nnue',
    expectedBytes: 3519630,
    sha256Hex:
        '37f18f62d772f3107e1d6aaca3898c130c3c86f2ab63e6555fbbca20635a899d',
  );

  static const List<NnueAssetSpec> allSpecs = [smallNet, bigNet];

  static int get totalRequiredBytes =>
      allSpecs.fold<int>(0, (sum, s) => sum + s.expectedBytes);

  Future<Directory> _assetDir() async {
    final base = await _supportDirProvider();
    final dir = Directory(p.join(base.path, 'stockfish_nnue'));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<EngineAssetStatus> checkStatus() async {
    if (!kExternalNnue) {
      return const EngineAssetStatus(
        isEmbedded: true,
        isReady: true,
        installedBytes: 0,
        totalRequiredBytes: 0,
      );
    }
    final dir = await _assetDir();
    var bytes = 0;
    var ready = true;
    String? bigPath;
    String? smallPath;

    for (final spec in allSpecs) {
      final f = File(p.join(dir.path, spec.fileName));
      if (f.existsSync()) {
        final len = await f.length();
        if (len == spec.expectedBytes) {
          bytes += len;
          if (spec.fileName == bigNet.fileName) bigPath = f.path;
          if (spec.fileName == smallNet.fileName) smallPath = f.path;
        } else {
          ready = false;
        }
      } else {
        ready = false;
      }
    }

    return EngineAssetStatus(
      isEmbedded: false,
      isReady: ready && bigPath != null && smallPath != null,
      installedBytes: bytes,
      totalRequiredBytes: totalRequiredBytes,
      bigNetPath: bigPath,
      smallNetPath: smallPath,
    );
  }

  /// Verifies SHA-256 integrity of installed external engine files before passing
  /// paths to Stockfish (which calls `exit(1)` if a network fails to load).
  /// Deletes any corrupted file so the user can re-download cleanly.
  Future<EngineAssetStatus> verifyInstalled() async {
    final status = await checkStatus();
    if (status.isEmbedded || !status.isReady) return status;
    final dir = await _assetDir();
    for (final spec in allSpecs) {
      final f = File(p.join(dir.path, spec.fileName));
      if (!f.existsSync() || !await _verifySha256(f, spec.sha256Hex)) {
        if (f.existsSync()) await f.delete();
        return EngineAssetStatus(
          isEmbedded: false,
          isReady: false,
          installedBytes: 0,
          totalRequiredBytes: totalRequiredBytes,
        );
      }
    }
    return status;
  }

  /// Downloads missing/corrupt NNUE files atomically with SHA-256 verification.
  Future<EngineAssetStatus> downloadAll({
    CancelToken? cancelToken,
    void Function(int receivedBytes, int totalBytes, String status)? onProgress,
  }) async {
    if (!kExternalNnue) return checkStatus();
    final dir = await _assetDir();
    final total = totalRequiredBytes;
    final ownedClient = _client == null;
    final client = _client ?? http.Client();
    var completedBytes = 0;

    try {
      for (var i = 0; i < allSpecs.length; i++) {
        final spec = allSpecs[i];
        final partLabel = 'part ${i + 1} of ${allSpecs.length}';
        if (cancelToken?.isCancelled ?? false) {
          throw const AppException('Download cancelled.', code: 'cancelled');
        }
        final target = File(p.join(dir.path, spec.fileName));
        if (target.existsSync() &&
            await target.length() == spec.expectedBytes &&
            await _verifySha256(target, spec.sha256Hex)) {
          completedBytes += spec.expectedBytes;
          onProgress?.call(
            completedBytes,
            total,
            'Engine data $partLabel ready',
          );
          continue;
        }

        final partFile = File(p.join(dir.path, '${spec.fileName}.part'));
        if (partFile.existsSync()) {
          await partFile.delete();
        }
        onProgress?.call(
          completedBytes,
          total,
          'Downloading engine data ($partLabel)…',
        );

        final req = http.Request('GET', Uri.parse(spec.url));
        req.headers['User-Agent'] =
            'ChessDNA/0.2.1 (+https://github.com/VedantVanga06/Chess-DNA)';
        req.headers['Accept-Encoding'] = 'identity';
        final streamed = await client
            .send(req)
            .timeout(const Duration(seconds: 30));

        if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
          throw AppException(
            'Could not download engine data (HTTP ${streamed.statusCode}). Please check your connection and try again.',
            code: 'download_http_${streamed.statusCode}',
          );
        }

        final sink = partFile.openWrite();
        var fileBytes = 0;
        try {
          await for (final chunk in streamed.stream) {
            if (cancelToken?.isCancelled ?? false) {
              await sink.close();
              if (partFile.existsSync()) await partFile.delete();
              throw const AppException(
                'Download cancelled.',
                code: 'cancelled',
              );
            }
            sink.add(chunk);
            fileBytes += chunk.length;
            onProgress?.call(
              completedBytes + fileBytes,
              total,
              'Downloading engine data ($partLabel)…',
            );
          }
          await sink.flush();
          await sink.close();
        } catch (_) {
          await sink.close();
          if (partFile.existsSync()) await partFile.delete();
          rethrow;
        }

        if (fileBytes != spec.expectedBytes) {
          if (partFile.existsSync()) await partFile.delete();
          throw const AppException(
            'Download ended early before finishing. Please try again on a steady connection.',
            code: 'download_size_mismatch',
          );
        }

        onProgress?.call(
          completedBytes + fileBytes,
          total,
          'Verifying download ($partLabel)…',
        );
        final valid = await _verifySha256(partFile, spec.sha256Hex);
        if (!valid) {
          await partFile.delete();
          throw const AppException(
            'Downloaded file did not pass integrity verification. Please retry.',
            code: 'download_checksum_mismatch',
          );
        }

        if (target.existsSync()) await target.delete();
        await partFile.rename(target.path);
        completedBytes += spec.expectedBytes;
      }

      onProgress?.call(total, total, 'Offline engine ready.');
      return await checkStatus();
    } finally {
      if (ownedClient) client.close();
    }
  }

  Future<void> deleteDownloadedAssets() async {
    if (!kExternalNnue) return;
    final dir = await _assetDir();
    if (dir.existsSync()) {
      for (final entity in dir.listSync()) {
        if (entity is File) await entity.delete();
      }
    }
  }

  static Future<bool> _verifySha256(File file, String expectedHex) async {
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString().toLowerCase() == expectedHex.toLowerCase();
  }
}
