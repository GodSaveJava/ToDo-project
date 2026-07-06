import '../../core/network/exceptions.dart';
import '../../core/network/http_client.dart';
import 'models/settings.dart';

class CoachingProfileApi {
  CoachingProfileApi({
    required this.http,
    required this.getAccessToken,
    this.refreshAccessToken,
  });

  final HttpClient http;
  final Future<String?> Function() getAccessToken;
  final Future<String?> Function()? refreshAccessToken;

  Future<AppSettings?> loadProfile(AppSettings fallback) async {
    final token = await getAccessToken();
    if (token == null || token.trim().isEmpty) return null;

    Future<Map<String, dynamic>> callOnce(String accessToken) {
      return http.getJson(
        '/v1/coaching/profile',
        headers: <String, dynamic>{'Authorization': 'Bearer $accessToken'},
      );
    }

    final json = await _callWithRefresh(token, callOnce);
    if (json == null) return null;
    final profile = json['profile'];
    if (profile is! Map) return null;

    final toneRaw = profile['tone']?.toString().trim() ?? '';
    final intensityRaw = profile['coachingIntensity']?.toString().trim() ?? '';
    final nudgeFrequencyRaw = (profile['nudgeFrequency'] as num?)?.toInt();
    final tone = _mapTone(toneRaw) ?? fallback.tone;
    final intensity = _mapIntensity(intensityRaw) ?? fallback.coachingIntensity;
    return fallback.copyWith(
      tone: tone,
      coachingIntensity: intensity,
      nudgeFrequency: (nudgeFrequencyRaw ?? fallback.nudgeFrequency).clamp(
        1,
        5,
      ),
    );
  }

  Future<bool> saveProfile(AppSettings settings) async {
    final token = await getAccessToken();
    if (token == null || token.trim().isEmpty) return false;

    Future<Map<String, dynamic>> callOnce(String accessToken) {
      return http.putJson(
        '/v1/coaching/profile',
        body: <String, dynamic>{
          'tone': settings.tone.name,
          'coachingIntensity': settings.coachingIntensity.name,
          'nudgeFrequency': settings.nudgeFrequency,
        },
        headers: <String, dynamic>{'Authorization': 'Bearer $accessToken'},
      );
    }

    final json = await _callWithRefresh(token, callOnce);
    return json != null;
  }

  Future<Map<String, dynamic>?> _callWithRefresh(
    String token,
    Future<Map<String, dynamic>> Function(String accessToken) callOnce,
  ) async {
    try {
      return await callOnce(token);
    } on ApiException catch (error) {
      if ((error.statusCode == 401 || error.statusCode == 403) &&
          refreshAccessToken != null) {
        final refreshed = await refreshAccessToken!.call();
        if (refreshed == null || refreshed.trim().isEmpty) return null;
        return callOnce(refreshed);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  AiTone? _mapTone(String value) {
    switch (value) {
      case 'warm':
        return AiTone.warm;
      case 'humorous':
        return AiTone.humorous;
      case 'calm':
        return AiTone.calm;
      default:
        return null;
    }
  }

  CoachingIntensity? _mapIntensity(String value) {
    switch (value) {
      case 'gentle':
        return CoachingIntensity.gentle;
      case 'balanced':
        return CoachingIntensity.balanced;
      case 'focused':
        return CoachingIntensity.focused;
      default:
        return null;
    }
  }
}
