import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:mornye/services/audio_metadata_mapper.dart';
import 'package:mornye/services/ffmpeg_models.dart';
import 'package:mornye/services/ffmpeg_probe.dart';
import 'package:mornye/services/ffmpeg_support.dart';
import 'package:mornye/utils/logger.dart';

final _log = AppLogger('FFmpeg');

/// Encoding and track splitting depend on inspection, tagging and output
/// publication directly, without routing through the compatibility facade.
abstract final class FFmpegConversion {
  // FFmpeg's balanced FLAC preset keeps PCM unchanged with less encoder work.
  static const _flacCompressionLevel = '5';

  static Future<String?> convertM4aToFlac(
    String inputPath, {
    String? sourceCodec,
    @visibleForTesting Future<FFmpegResult> Function(List<String>)? execute,
  }) async {
    final plan = await FFmpegOutput.plan(
      inputPath,
      '.flac',
      deleteOriginal: true,
    );
    try {
      final run = execute ?? FFmpegExecution.arguments;
      final codec = sourceCodec ?? await FFmpegProbe.audioCodec(inputPath);
      if (codec?.trim().toLowerCase() == 'flac') {
        final remux = await run([
          '-v',
          'error',
          '-xerror',
          '-i',
          inputPath,
          '-c:a',
          'copy',
          '-f',
          'flac',
          plan.workingPath,
          '-y',
        ]);
        final output = File(plan.workingPath);
        if (remux.success &&
            await output.exists() &&
            await output.length() > 42 &&
            await FFmpegProbe.isNativeFlacFile(plan.workingPath)) {
          final validation = await run([
            '-v',
            'error',
            '-xerror',
            '-err_detect',
            'crccheck+explode',
            '-i',
            plan.workingPath,
            '-map',
            '0:a:0',
            '-f',
            'null',
            '-',
          ]);
          if (validation.success) {
            return await FFmpegOutput.finalize(
              plan: plan,
              inputPath: inputPath,
              deleteOriginal: true,
            );
          }
        }
        _log.w('FLAC remux validation failed; retrying with the encoder');
      }
      final result = await run([
        '-v',
        'error',
        '-xerror',
        '-i',
        inputPath,
        '-c:a',
        'flac',
        '-compression_level',
        '8',
        plan.workingPath,
        '-y',
      ]);
      if (result.success) {
        return await FFmpegOutput.finalize(
          plan: plan,
          inputPath: inputPath,
          deleteOriginal: true,
        );
      }
      _log.e('M4A to FLAC conversion failed: ${result.output}');
    } catch (e) {
      _log.e('M4A to FLAC conversion failed: $e');
    }
    await FFmpegOutput.cleanup(plan.workingPath);
    return null;
  }

  static Future<String> ensureNativeFlacExtension(String inputPath) async {
    if (inputPath.toLowerCase().endsWith('.flac')) return inputPath;
    final plan = await FFmpegOutput.plan(
      inputPath,
      '.flac',
      deleteOriginal: true,
    );
    try {
      await File(inputPath).rename(plan.finalPath);
      FFmpegProbe.invalidate(inputPath);
      FFmpegProbe.invalidate(plan.finalPath);
      return plan.finalPath;
    } catch (_) {
      await FFmpegOutput.cleanup(plan.workingPath);
      rethrow;
    }
  }

  static Future<List<String>?> splitCueToTracks({
    required String audioPath,
    required String outputDir,
    required List<CueSplitTrackInfo> tracks,
    required Map<String, String> albumMetadata,
    String? coverPath,
    void Function(int current, int total)? onProgress,
    @visibleForTesting Future<FFmpegResult> Function(List<String>)? execute,
  }) async {
    if (tracks.isEmpty) {
      _log.e('No tracks to split');
      return null;
    }
    final outputPaths = <String>[];
    final inputExt = audioPath.toLowerCase().split('.').last;
    final outputExt = const {'flac', 'wav', 'ape', 'wv'}.contains(inputExt)
        ? 'flac'
        : inputExt;
    for (var i = 0; i < tracks.length; i++) {
      final track = tracks[i];
      onProgress?.call(i + 1, tracks.length);
      final title = track.title
          .replaceAll(RegExp(r'[<>:"/\\|?*]'), '_')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      final outputName =
          '${track.number.toString().padLeft(2, '0')} - $title.$outputExt';
      final arguments = <String>[
        '-v',
        'error',
        '-hide_banner',
        '-i',
        audioPath,
        '-ss',
        _formatSeconds(track.startSec),
      ];
      if (track.endSec > 0) {
        arguments.addAll(['-to', _formatSeconds(track.endSec)]);
      }
      arguments.addAll(
        outputExt == 'flac'
            ? ['-c:a', 'flac', '-compression_level', _flacCompressionLevel]
            : ['-c:a', 'copy'],
      );
      final metadata = <String, String>{
        'TITLE': track.title,
        'ARTIST': track.artist.isNotEmpty
            ? track.artist
            : (albumMetadata['artist'] ?? ''),
        'ALBUM': albumMetadata['album'] ?? '',
        'ALBUMARTIST': albumMetadata['artist'] ?? '',
        'TRACKNUMBER': track.number.toString(),
        'GENRE': albumMetadata['genre'] ?? '',
        'DATE': albumMetadata['date'] ?? '',
        'ISRC': track.isrc,
        'COMPOSER': track.composer,
      }..removeWhere((_, value) => value.isEmpty);
      AudioMetadataMapper.appendMappedMetadataArguments(arguments, metadata);
      String? outputPath;
      try {
        outputPath = await FFmpegOutput.reserve(
          '$outputDir${Platform.pathSeparator}$outputName',
        );
        arguments.addAll([outputPath, '-y']);
        _log.d('CUE split track ${track.number}');
        final result = await (execute ?? FFmpegExecution.arguments)(arguments);
        if (!result.success) {
          _log.e(
            'CUE split failed for track ${track.number}: ${result.output}',
          );
          continue;
        }
        final finalized = await FFmpegOutput.finalize(
          plan: FFmpegOutputPlan(
            workingPath: outputPath,
            finalPath: outputPath,
          ),
          inputPath: audioPath,
          deleteOriginal: false,
        );
        if (finalized == null) continue;
        outputPaths.add(finalized);
        outputPath = null;
        _log.i(
          'CUE split: track ${track.number} -> ${finalized.split(Platform.pathSeparator).last}',
        );
      } catch (error) {
        _log.e('CUE split failed for track ${track.number}: $error');
      } finally {
        if (outputPath != null) await FFmpegOutput.cleanup(outputPath);
      }
    }
    if (outputPaths.isEmpty) {
      _log.e('CUE split: no tracks were successfully extracted');
      return null;
    }
    _log.i('CUE split complete: ${outputPaths.length}/${tracks.length} tracks');
    return outputPaths;
  }

  static String _formatSeconds(double seconds) {
    if (seconds < 0) return '0';
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds - hours * 3600 - minutes * 60;
    return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${secs.toStringAsFixed(3).padLeft(6, '0')}';
  }
}
