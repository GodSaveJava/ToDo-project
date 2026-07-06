import '../../core/network/exceptions.dart';
import '../../core/network/http_client.dart';

class DoneSummaryApi {
  DoneSummaryApi({
    required this.http,
    required this.getAccessToken,
    this.refreshAccessToken,
  });

  final HttpClient http;
  final Future<String?> Function() getAccessToken;
  final Future<String?> Function()? refreshAccessToken;

  Future<String?> fetchTodaySummary() async {
    final token = await getAccessToken();
    if (token == null || token.trim().isEmpty) return null;

    Future<Map<String, dynamic>> callOnce(String accessToken) {
      return http.getJson(
        '/v1/coaching/done-summary',
        headers: <String, dynamic>{'Authorization': 'Bearer $accessToken'},
      );
    }

    Map<String, dynamic> json;
    try {
      json = await callOnce(token);
    } on ApiException catch (error) {
      if ((error.statusCode == 401 || error.statusCode == 403) &&
          refreshAccessToken != null) {
        final refreshed = await refreshAccessToken!.call();
        if (refreshed == null || refreshed.trim().isEmpty) return null;
        json = await callOnce(refreshed);
      } else {
        return null;
      }
    } catch (_) {
      return null;
    }

    final summary = json['summary']?.toString().trim();
    if (summary == null || summary.isEmpty) return null;
    return summary;
  }
}
