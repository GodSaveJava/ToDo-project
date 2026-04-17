import 'dart:io';

import 'package:dio/dio.dart';

import '../../core/env/env_config.dart';

class AsrApi {
  AsrApi({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  String get _baseUrl => EnvConfig.backendBaseUrl;

  Future<AsrTranscribeResponse> transcribe({
    required String accessToken,
    required File file,
    required String engineType,
    required String format,
  }) async {
    final form = FormData.fromMap(<String, dynamic>{
      'engineType': engineType,
      'format': format,
      'file': await MultipartFile.fromFile(
        file.path,
        filename: file.uri.pathSegments.isNotEmpty
            ? file.uri.pathSegments.last
            : 'audio.$format',
      ),
    });

    final res = await _dio.post<Map<String, dynamic>>(
      '$_baseUrl/v1/asr/transcribe',
      data: form,
      options: Options(
        headers: <String, dynamic>{
          'Authorization': 'Bearer $accessToken',
        },
      ),
    );

    return AsrTranscribeResponse.fromJson(res.data ?? const <String, dynamic>{});
  }
}

class AsrTranscribeResponse {
  const AsrTranscribeResponse({
    required this.text,
    this.requestId,
  });

  final String text;
  final String? requestId;

  factory AsrTranscribeResponse.fromJson(Map<String, dynamic> json) {
    return AsrTranscribeResponse(
      text: (json['text'] ?? '').toString(),
      requestId: json['requestId']?.toString(),
    );
  }
}
