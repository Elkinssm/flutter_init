import 'package:coach_app/infrastructure/services/api_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final weeklyPlanningApiProvider = Provider<WeeklyPlanningApi>(
  (ref) => WeeklyPlanningApi(ref.read(apiClientProvider)),
);

class WeeklyPlanningApi {
  WeeklyPlanningApi(this.dio);
  final Dio dio;

  Future<int?> playerTeam() async {
    final response = await dio.get<Map<String, dynamic>>(
      '/v1/players',
      queryParameters: {'limit': 1, 'offset': 0},
    );
    final items = response.data?['data'] as List? ?? [];
    // The backend scopes this list to the authenticated player.
    return items.length == 1
        ? (items.first as Map)['current_team_id'] as int?
        : null;
  }

  Future<List<Map<String, dynamic>>> teams() async {
    final response = await dio.get<List<dynamic>>('/v1/coach/teams');
    return (response.data ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<Map<String, dynamic>?> week(
    int teamId,
    String date, {
    required bool player,
  }) async {
    try {
      final response = await dio.get<Map<String, dynamic>>(
        player ? '/v1/player/weekly-planning' : '/v1/teams/$teamId/plannings',
        queryParameters: {'date': date, if (player) 'team_id': teamId},
      );
      return response.data;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404 &&
          e.response?.data is Map &&
          (e.response!.data as Map)['error'] == 'PLANNING_NOT_FOUND') {
        return null;
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> create(
    int teamId,
    Map<String, dynamic> body,
  ) async =>
      (await dio.post<Map<String, dynamic>>(
        '/v1/teams/$teamId/plannings',
        data: body,
      )).data!;
  Future<Map<String, dynamic>> update(
    int id,
    Map<String, dynamic> body,
  ) async =>
      (await dio.put<Map<String, dynamic>>('/v1/plannings/$id', data: body)).data!;
  Future<Map<String, dynamic>> session(
    int id,
    Map<String, dynamic> body, {
    int? sessionId,
  }) async =>
      sessionId == null
          ? (await dio.post<Map<String, dynamic>>(
            '/v1/plannings/$id/sessions',
            data: body,
          )).data!
          : (await dio.put<Map<String, dynamic>>(
            '/v1/plannings/$id/sessions/$sessionId',
            data: body,
          )).data!;
  Future<Map<String, dynamic>> deleteSession(
    int id,
    int sessionId,
    int version,
  ) async =>
      (await dio.delete<Map<String, dynamic>>(
        '/v1/plannings/$id/sessions/$sessionId',
        queryParameters: {'version': version},
      )).data!;
  Future<Map<String, dynamic>> transition(
    int id,
    int version, {
    required bool publish,
  }) async =>
      (await dio.post<Map<String, dynamic>>(
        '/v1/plannings/$id/${publish ? 'publish' : 'draft'}',
        data: {'version': version},
      )).data!;
}
