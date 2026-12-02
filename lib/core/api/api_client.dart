import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import '../config.dart';
import '../storage/session_storage.dart';

/// An error from the Vduo API (`{ error: { code, message, details } }`) or the network.
class ApiException implements Exception {
  ApiException({required this.code, required this.message, this.status, this.details});

  final String code;
  final String message;
  final int? status;
  final Object? details;

  bool get isNetwork => code == 'NETWORK_ERROR';

  /// Field names the server rejected (e.g. 409 CONFLICT on sign-up lists `fields`).
  List<String> get fields {
    final d = details;
    if (d is Map && d['fields'] is List) return (d['fields'] as List).cast<String>();
    if (d is List) {
      return d.whereType<Map>().map((e) => '${(e['path'] ?? '')}').where((p) => p.isNotEmpty).toList();
    }
    return const [];
  }

  static ApiException from(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['error'] is Map) {
        final e = data['error'] as Map;
        return ApiException(
          code: '${e['code'] ?? 'ERROR'}',
          message: '${e['message'] ?? 'Something went wrong'}',
          status: error.response?.statusCode,
          details: e['details'],
        );
      }
      if (error.response == null) {
        return ApiException(code: 'NETWORK_ERROR', message: 'No connection. Check your internet and try again.');
      }
      return ApiException(code: 'HTTP_${error.response?.statusCode}', message: 'Something went wrong', status: error.response?.statusCode);
    }
    return ApiException(code: 'UNKNOWN', message: '$error');
  }

  @override
  String toString() => 'ApiException($code, $message)';
}

/// HTTP client for the player API. Adds the access token, refreshes it once on 401,
/// and calls [onSessionExpired] when the refresh token no longer works.
class ApiClient {
  ApiClient(this._storage, {required this.onSessionExpired}) {
    _dio = Dio(BaseOptions(
      baseUrl: AppConfig.apiUrl,
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 30),
      contentType: 'application/json',
    ));
    _dio.interceptors.add(QueuedInterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await _storage.accessToken();
        if (token != null && options.extra['auth'] != false) options.headers['Authorization'] = 'Bearer $token';
        handler.next(options);
      },
      onError: (error, handler) async {
        final request = error.requestOptions;
        final unauthorized = error.response?.statusCode == 401;
        if (!unauthorized || request.extra['auth'] == false || request.extra['retried'] == true) {
          return handler.next(error);
        }
        // Another request already refreshed the session while this one was in flight: just retry.
        final sent = (request.headers['Authorization'] as String?)?.replaceFirst('Bearer ', '');
        final current = await _storage.accessToken();
        final result = (current != null && sent != null && current != sent) ? _Refresh.done : await _refresh();
        if (result != _Refresh.done) {
          // Only a refresh token the server rejected ends the session; offline or a server
          // error (e.g. while the API restarts) just fails this request.
          if (result == _Refresh.rejected) await onSessionExpired();
          return handler.next(error);
        }
        // A multipart body can't be sent twice: the caller retries with a fresh form.
        if (request.data is FormData) return handler.next(error);
        request.extra['retried'] = true;
        request.headers['Authorization'] = 'Bearer ${await _storage.accessToken()}';
        try {
          handler.resolve(await _dio.fetch(request));
        } on DioException catch (e) {
          handler.next(e);
        }
      },
    ));
  }

  final SessionStorage _storage;
  final Future<void> Function() onSessionExpired;
  late final Dio _dio;

  Future<_Refresh> _refresh() async {
    final refreshToken = await _storage.refreshToken();
    if (refreshToken == null) return _Refresh.rejected;
    try {
      final res = await Dio(BaseOptions(baseUrl: AppConfig.apiUrl)).post('/v1/auth/refresh', data: {'refreshToken': refreshToken});
      final data = res.data['data'] as Map;
      await _storage.saveTokens(access: data['accessToken'] as String, refresh: data['refreshToken'] as String);
      return _Refresh.done;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      return status == 400 || status == 401 || status == 403 ? _Refresh.rejected : _Refresh.unavailable;
    } catch (_) {
      return _Refresh.unavailable;
    }
  }

  /// Calls the API and returns the `data` field. Throws [ApiException].
  Future<T> request<T>(
    String method,
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    bool auth = true,
  }) async {
    // Reads are retried on a dropped connection (flaky mobile networks); writes are not, so
    // nothing is ever sent twice.
    final attempts = method == 'GET' ? 3 : 1;
    for (var attempt = 1; ; attempt++) {
      try {
        final res = await _dio.request<dynamic>(
          path,
          data: body,
          queryParameters: query,
          options: Options(method: method, headers: headers, extra: {'auth': auth}),
        );
        return (res.data as Map)['data'] as T;
      } catch (e) {
        final error = ApiException.from(e);
        if (!error.isNetwork || attempt >= attempts) throw error;
        await Future<void>.delayed(Duration(milliseconds: 400 * attempt));
      }
    }
  }

  Future<T> get<T>(String path, {Map<String, dynamic>? query}) => request<T>('GET', path, query: query);
  Future<T> post<T>(String path, {Object? body, Map<String, String>? headers, bool auth = true}) =>
      request<T>('POST', path, body: body, headers: headers, auth: auth);
  Future<T> delete<T>(String path, {Object? body}) => request<T>('DELETE', path, body: body);

  /// Multipart upload (video + fields) with progress 0..1. [buildForm] is called again if the
  /// session token expired mid-way (a sent multipart body can't be replayed).
  Future<T> upload<T>(
    String path,
    Future<FormData> Function() buildForm, {
    Map<String, String>? headers,
    void Function(double progress)? onProgress,
    CancelToken? cancelToken,
  }) async {
    // Refresh first if the access token is about to expire: the server answers 401 before reading
    // the video, and an upload can take a while.
    await _refreshIfExpiring();
    try {
      return await _sendUpload<T>(path, await buildForm(), headers, onProgress, cancelToken);
    } on DioException catch (e) {
      if (e.response?.statusCode != 401) throw ApiException.from(e);
      // The interceptor has refreshed the session by now (or ended it); try once more.
      if (await _storage.accessToken() == null) throw ApiException.from(e);
      try {
        return await _sendUpload<T>(path, await buildForm(), headers, onProgress, cancelToken);
      } catch (e2) {
        throw ApiException.from(e2);
      }
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<T> _sendUpload<T>(String path, FormData form, Map<String, String>? headers, void Function(double)? onProgress, CancelToken? cancelToken) async {
    final token = await _storage.accessToken();
    {
      final res = await _dio.post<dynamic>(
        path,
        data: form,
        cancelToken: cancelToken,
        options: Options(
          headers: {...?headers, if (token != null) 'Authorization': 'Bearer $token'},
          contentType: 'multipart/form-data',
          sendTimeout: const Duration(minutes: 10),
          // The server hands the video to Bunny before answering.
          receiveTimeout: const Duration(minutes: 3),
        ),
        onSendProgress: (sent, total) {
          if (total > 0) onProgress?.call(sent / total);
        },
      );
      return (res.data as Map)['data'] as T;
    }
  }

  /// Refreshes the session when the access token expires within a minute.
  Future<void> _refreshIfExpiring() async {
    final token = await _storage.accessToken();
    if (token == null) return;
    try {
      final payload = token.split('.')[1];
      final json = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(payload)))) as Map;
      final exp = (json['exp'] as num?)?.toInt();
      if (exp == null) return;
      final left = DateTime.fromMillisecondsSinceEpoch(exp * 1000).difference(DateTime.now());
      if (left > const Duration(seconds: 60)) return;
    } catch (_) {
      return;
    }
    final result = await _refresh();
    if (result == _Refresh.rejected) await onSessionExpired();
  }
}

/// Outcome of a token refresh: new tokens, token refused by the server, or server unreachable.
enum _Refresh { done, rejected, unavailable }
