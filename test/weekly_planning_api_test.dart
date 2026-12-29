import 'dart:convert';

import 'package:coach_app/infrastructure/services/weekly_planning_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.reply);
  final ResponseBody Function(RequestOptions) reply;
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async => reply(options);
}

ResponseBody _response(int status, Object data) => ResponseBody.fromString(
  jsonEncode(data),
  status,
  headers: {
    Headers.contentTypeHeader: ['application/json'],
  },
);

void main() {
  test('consulta del jugador usa equipo y fecha en /api/v1', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://example.com/api'));
    dio.httpClientAdapter = _Adapter((request) {
      expect(request.uri.path, '/api/v1/player/weekly-planning');
      expect(request.queryParameters, {'team_id': 8, 'date': '2026-12-28'});
      return _response(200, {'id': 15});
    });
    expect(
      (await WeeklyPlanningApi(dio).week(8, '2026-12-28', player: true))?['id'],
      15,
    );
  });
  test('solo PLANNING_NOT_FOUND se interpreta como semana vacía', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://example.com/api'));
    dio.httpClientAdapter = _Adapter(
      (_) => _response(404, {'error': 'PLANNING_NOT_FOUND'}),
    );
    expect(
      await WeeklyPlanningApi(dio).week(8, '2026-12-28', player: false),
      isNull,
    );
    dio.httpClientAdapter = _Adapter(
      (_) => _response(404, {'error': 'TEAM_NOT_FOUND'}),
    );
    await expectLater(
      WeeklyPlanningApi(dio).week(8, '2026-12-28', player: false),
      throwsA(isA<DioException>()),
    );
  });
  test('eliminar envía la versión como parámetro', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://example.com/api'));
    dio.httpClientAdapter = _Adapter((request) {
      expect(request.method, 'DELETE');
      expect(request.uri.path, '/api/v1/plannings/15/sessions/101');
      expect(request.queryParameters['version'], 2);
      return _response(200, {'version': 3});
    });
    expect(
      (await WeeklyPlanningApi(dio).deleteSession(15, 101, 2))['version'],
      3,
    );
  });
}
