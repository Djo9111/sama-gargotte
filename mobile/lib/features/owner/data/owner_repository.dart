import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../gargotes/models/gargote.dart';
import '../models/my_gargote.dart';

/// Appels du restaurateur sur sa propre gargote (/gargotes/me/...).
class OwnerRepository {
  OwnerRepository({Dio? dio}) : _dio = dio ?? ApiClient.instance.dio;

  final Dio _dio;

  Future<T> _call<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (error) {
      throw ApiException.from(error);
    }
  }

  MyGargote _mine(Response<Map<String, dynamic>> response) =>
      MyGargote.fromJson(response.data!);

  /// La gargote du compte, ou null s'il n'en a pas encore.
  Future<MyGargote?> fetch() async {
    try {
      return _mine(await _dio.get<Map<String, dynamic>>('/gargotes/me'));
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) return null;
      throw ApiException.from(error);
    }
  }

  Future<MyGargote> create(GargoteForm form) => _call(
    () async => _mine(
      await _dio.post<Map<String, dynamic>>('/gargotes', data: form.toJson()),
    ),
  );

  Future<MyGargote> update(Map<String, dynamic> changes) => _call(
    () async => _mine(
      await _dio.patch<Map<String, dynamic>>('/gargotes/me', data: changes),
    ),
  );

  Future<MyGargote> uploadCover(String filePath) => _call(
    () async => _mine(
      await _dio.put<Map<String, dynamic>>(
        '/gargotes/me/photo',
        data: await _photo(filePath),
        options: _multipart,
      ),
    ),
  );

  // -------------------------------------------------------------------------
  // Menu
  // -------------------------------------------------------------------------

  Future<MenuItem> addItem(Map<String, dynamic> data) => _call(
    () async => MenuItem.fromJson(
      (await _dio.post<Map<String, dynamic>>(
        '/gargotes/me/menu',
        data: data,
      )).data!,
    ),
  );

  Future<MenuItem> updateItem(String id, Map<String, dynamic> changes) => _call(
    () async => MenuItem.fromJson(
      (await _dio.patch<Map<String, dynamic>>(
        '/gargotes/me/menu/$id',
        data: changes,
      )).data!,
    ),
  );

  Future<void> deleteItem(String id) =>
      _call(() => _dio.delete<void>('/gargotes/me/menu/$id'));

  Future<MenuItem> uploadItemPhoto(String id, String filePath) => _call(
    () async => MenuItem.fromJson(
      (await _dio.put<Map<String, dynamic>>(
        '/gargotes/me/menu/$id/photo',
        data: await _photo(filePath),
        options: _multipart,
      )).data!,
    ),
  );

  // -------------------------------------------------------------------------
  // Programme et plat du jour
  // -------------------------------------------------------------------------

  Future<void> setWeekly(int weekday, String menuItemId) => _call(
    () => _dio.put<void>(
      '/gargotes/me/weekly-specials/$weekday',
      data: {'menu_item_id': menuItemId},
    ),
  );

  Future<void> clearWeekly(int weekday) =>
      _call(() => _dio.delete<void>('/gargotes/me/weekly-specials/$weekday'));

  /// Sans [menuItemId], garde le plat du jour déjà choisi ou celui du programme.
  Future<TodaySpecial?> setToday({
    String? menuItemId,
    required SpecialStatus status,
  }) => _call(() async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/gargotes/me/special/today',
      data: {'menu_item_id': ?menuItemId, 'status': status.apiValue},
    );
    return TodaySpecial.fromJson(response.data);
  });

  Future<TodaySpecial?> clearToday() => _call(() async {
    final response = await _dio.delete<Object?>('/gargotes/me/special/today');
    return TodaySpecial.fromJson(response.data);
  });

  // -------------------------------------------------------------------------

  static final _multipart = Options(contentType: 'multipart/form-data');

  Future<FormData> _photo(String filePath) async => FormData.fromMap({
    'photo': await MultipartFile.fromFile(filePath, filename: 'photo.jpg'),
  });
}
