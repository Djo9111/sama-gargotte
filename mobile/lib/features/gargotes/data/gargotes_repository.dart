import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../models/gargote.dart';

class GargotesRepository {
  GargotesRepository({Dio? dio}) : _dio = dio ?? ApiClient.instance.dio;

  final Dio _dio;

  Future<T> _call<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (error) {
      throw ApiException.from(error);
    }
  }

  Future<List<GargoteSummary>> nearby({
    required double latitude,
    required double longitude,
    required int radiusM,
  }) {
    return _call(() async {
      final response = await _dio.get<List<dynamic>>(
        '/gargotes/nearby',
        queryParameters: {
          'lat': latitude,
          'lng': longitude,
          'radius_m': radiusM,
        },
      );
      return [
        for (final item in response.data!)
          GargoteSummary.fromJson(item as Map<String, dynamic>),
      ];
    });
  }

  Future<GargoteDetail> detail(String id) {
    return _call(() async {
      final response = await _dio.get<Map<String, dynamic>>('/gargotes/$id');
      return GargoteDetail.fromJson(response.data!);
    });
  }

  Future<ReviewPage> reviews(String gargoteId) {
    return _call(() async {
      final response = await _dio.get<Map<String, dynamic>>(
        '/gargotes/$gargoteId/ratings',
      );
      return ReviewPage.fromJson(response.data!);
    });
  }

  /// Note du compte connecté, ou null s'il n'a pas encore noté.
  Future<MyRating?> myRating(String gargoteId) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/gargotes/$gargoteId/rating',
      );
      return MyRating.fromJson(response.data!);
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) return null;
      throw ApiException.from(error);
    }
  }

  Future<MyRating> rate(
    String gargoteId, {
    required int stars,
    String? comment,
  }) {
    return _call(() async {
      final response = await _dio.put<Map<String, dynamic>>(
        '/gargotes/$gargoteId/rating',
        data: {'stars': stars, 'comment': comment},
      );
      return MyRating.fromJson(response.data!);
    });
  }

  Future<void> deleteRating(String gargoteId) {
    return _call(() => _dio.delete<void>('/gargotes/$gargoteId/rating'));
  }
}
