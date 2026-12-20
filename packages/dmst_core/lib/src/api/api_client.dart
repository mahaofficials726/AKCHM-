import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../auth/token_store.dart';
import 'api_exception.dart';
import 'downloaded_file.dart';
import 'paging.dart';

/// HTTP client for the DMST backend.
///
/// * Paths are relative to `baseUrl + apiPrefix` (`/api/v1` by default), e.g.
///   `api.get('/admin/registrations')`. Absolute `http(s)://` URLs pass
///   through unchanged.
/// * The access token from [tokenStore] is sent as a bearer token.
/// * On a 401 the client refreshes the session once (single-flight: parallel
///   401s share one refresh call), then retries the request. When the refresh
///   fails the tokens are cleared and [onSessionExpired] is called.
/// * Every failure is thrown as an [ApiException].
class ApiClient {
  /// Creates a client.
  ///
  /// [refreshPath] is the refresh endpoint relative to the API prefix; the
  /// admin portal uses `/admin/auth/refresh`, the member app `/auth/refresh`.
  ApiClient({
    required String baseUrl,
    required this.tokenStore,
    this.apiPrefix = '/api/v1',
    this.refreshPath = '/admin/auth/refresh',
    this.onSessionExpired,
    Dio? dio,
    Duration connectTimeout = const Duration(seconds: 15),
    Duration receiveTimeout = const Duration(seconds: 30),
  })  : baseUrl = _trimSlash(baseUrl),
        _dio = dio ?? Dio() {
    _dio.options
      ..connectTimeout = connectTimeout
      ..receiveTimeout = receiveTimeout
      ..headers['Accept'] = 'application/json';
  }

  /// Server origin, without a trailing slash (`http://localhost:4000`).
  final String baseUrl;

  /// API prefix appended to [baseUrl] for relative paths.
  final String apiPrefix;

  /// Refresh endpoint, relative to the API prefix.
  final String refreshPath;

  /// Token storage.
  final TokenStore tokenStore;

  /// Called once when the session can no longer be refreshed.
  void Function()? onSessionExpired;

  final Dio _dio;
  Future<AuthTokens?>? _refreshing;

  /// The underlying Dio instance (tests, advanced use).
  Dio get dio => _dio;

  static String _trimSlash(String s) =>
      s.endsWith('/') ? s.substring(0, s.length - 1) : s;

  /// Resolves [path] to a full URL.
  ///
  /// `/admin/x` → `{baseUrl}/api/v1/admin/x`; `/files/…` and other
  /// server-root paths can be reached with [root] true; absolute URLs are
  /// returned as they are.
  String resolve(String path, {bool root = false}) {
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    final String p = path.startsWith('/') ? path : '/$path';
    return root ? '$baseUrl$p' : '$baseUrl$apiPrefix$p';
  }

  // ───── JSON verbs ─────

  /// GET returning the decoded JSON body.
  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? query,
    bool auth = true,
    CancelToken? cancelToken,
  }) =>
      _send('GET', path, query: query, auth: auth, cancelToken: cancelToken);

  /// GET returning a JSON object.
  Future<Map<String, dynamic>> getMap(
    String path, {
    Map<String, dynamic>? query,
    bool auth = true,
    CancelToken? cancelToken,
  }) async =>
      _asMap(await get(path, query: query, auth: auth, cancelToken: cancelToken));

  /// POST returning the decoded JSON body.
  Future<dynamic> post(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    bool auth = true,
  }) =>
      _send('POST', path, body: body ?? const <String, dynamic>{}, query: query, auth: auth);

  /// PUT returning the decoded JSON body.
  Future<dynamic> put(String path, {Object? body, Map<String, dynamic>? query}) =>
      _send('PUT', path, body: body ?? const <String, dynamic>{}, query: query);

  /// PATCH returning the decoded JSON body.
  Future<dynamic> patch(String path, {Object? body, Map<String, dynamic>? query}) =>
      _send('PATCH', path, body: body ?? const <String, dynamic>{}, query: query);

  /// DELETE returning the decoded JSON body.
  Future<dynamic> delete(String path, {Object? body, Map<String, dynamic>? query}) =>
      _send('DELETE', path, body: body, query: query);

  // ───── Lists ─────

  /// GET a paged list (`{items, page, pageSize, total, pages}`).
  ///
  /// [extra] adds fixed query parameters on top of [query].
  Future<Paged<T>> getPage<T>(
    String path, {
    required T Function(Map<String, dynamic> json) fromJson,
    ListQuery query = const ListQuery(),
    Map<String, dynamic>? extra,
    bool paging = true,
    CancelToken? cancelToken,
  }) async {
    final dynamic data = await get(
      path,
      query: <String, dynamic>{
        ...query.toQueryParameters(paging: paging),
        ...?extra,
      },
      cancelToken: cancelToken,
    );
    try {
      return Paged<T>.fromJson(data, fromJson);
    } on Object catch (e) {
      throw ApiException.from(e);
    }
  }

  /// GET an unpaged `{items: [...]}` list.
  Future<List<T>> getItems<T>(
    String path, {
    required T Function(Map<String, dynamic> json) fromJson,
    Map<String, dynamic>? query,
    String key = 'items',
  }) async {
    final Map<String, dynamic> data = await getMap(path, query: query);
    try {
      return (data[key] as List<dynamic>)
          .map((dynamic e) => fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(growable: false);
    } on Object catch (e) {
      throw ApiException.from(e);
    }
  }

  // ───── Files ─────

  /// Multipart upload of one file (the backend accepts exactly one file per
  /// request, any field name). Returns the decoded JSON body, e.g.
  /// `{id, url, mime, size, width, height}` for `/admin/uploads`.
  Future<Map<String, dynamic>> upload(
    String path, {
    required List<int> bytes,
    required String filename,
    String? mimeType,
    String fieldName = 'file',
    Map<String, String>? fields,
    Map<String, dynamic>? query,
    void Function(int sent, int total)? onProgress,
  }) async {
    FormData build() => FormData.fromMap(<String, dynamic>{
          ...?fields,
          fieldName: MultipartFile.fromBytes(
            bytes,
            filename: filename,
            contentType: mimeType == null ? null : DioMediaType.parse(mimeType),
          ),
        });
    return _asMap(await _send(
      'POST',
      path,
      bodyBuilder: build,
      query: query,
      onSendProgress: onProgress,
    ));
  }

  /// Authenticated binary download (report exports).
  ///
  /// The file name comes from `Content-Disposition`; [fallbackName] is used
  /// when the header is missing.
  Future<DownloadedFile> download(
    String path, {
    Map<String, dynamic>? query,
    String fallbackName = 'download',
  }) async {
    final Response<dynamic> res = await _request(
      'GET',
      path,
      query: query,
      responseType: ResponseType.bytes,
    );
    final Object? data = res.data;
    final Uint8List bytes = data is Uint8List
        ? data
        : Uint8List.fromList((data as List<dynamic>? ?? <dynamic>[]).cast<int>());
    return DownloadedFile(
      bytes: bytes,
      filename: DownloadedFile.filenameFromContentDisposition(
            res.headers.value('content-disposition'),
          ) ??
          fallbackName,
      contentType: res.headers.value('content-type'),
    );
  }

  // ───── Session ─────

  /// Refreshes the session now. Returns the raw refresh response
  /// (`{accessToken, refreshToken, expiresIn, admin}`) or throws.
  Future<Map<String, dynamic>> refreshSession() async {
    final AuthTokens? current = await tokenStore.read();
    if (current == null) {
      throw ApiException.fromResponse(401, null);
    }
    try {
      final Response<dynamic> res = await _dio.request<dynamic>(
        resolve(refreshPath),
        data: <String, dynamic>{'refreshToken': current.refreshToken},
        options: Options(method: 'POST', contentType: Headers.jsonContentType),
      );
      final Map<String, dynamic> data = _asMap(res.data);
      await tokenStore.write(AuthTokens.fromJson(data));
      return data;
    } on Object catch (e) {
      throw ApiException.from(e);
    }
  }

  /// One refresh shared by every caller that hit a 401 at the same time.
  /// Returns the new tokens, or null when the session is gone.
  Future<AuthTokens?> _refreshOnce() {
    return _refreshing ??= () async {
      try {
        await refreshSession();
        return await tokenStore.read();
      } on ApiException catch (e) {
        // Offline is not the same as signed out: keep the tokens.
        if (e.isConnectivity) rethrow;
        await tokenStore.clear();
        onSessionExpired?.call();
        return null;
      } finally {
        _refreshing = null;
      }
    }();
  }

  // ───── Core ─────

  Future<dynamic> _send(
    String method,
    String path, {
    Object? body,
    Object? Function()? bodyBuilder,
    Map<String, dynamic>? query,
    bool auth = true,
    CancelToken? cancelToken,
    void Function(int, int)? onSendProgress,
  }) async {
    final Response<dynamic> res = await _request(
      method,
      path,
      body: body,
      bodyBuilder: bodyBuilder,
      query: query,
      auth: auth,
      cancelToken: cancelToken,
      onSendProgress: onSendProgress,
    );
    return res.data;
  }

  Future<Response<dynamic>> _request(
    String method,
    String path, {
    Object? body,
    Object? Function()? bodyBuilder,
    Map<String, dynamic>? query,
    bool auth = true,
    ResponseType? responseType,
    CancelToken? cancelToken,
    void Function(int, int)? onSendProgress,
  }) async {
    final AuthTokens? tokens = auth ? await tokenStore.read() : null;

    Future<Response<dynamic>> run(String? accessToken) => _dio.request<dynamic>(
          resolve(path),
          // FormData can only be sent once: rebuild it for a retry.
          data: bodyBuilder != null ? bodyBuilder() : body,
          queryParameters: _cleanQuery(query),
          cancelToken: cancelToken,
          onSendProgress: onSendProgress,
          options: Options(
            method: method,
            responseType: responseType,
            headers: <String, dynamic>{
              if (accessToken != null) 'Authorization': 'Bearer $accessToken',
            },
          ),
        );

    try {
      return await run(tokens?.accessToken);
    } on DioException catch (e) {
      final bool expired = e.response?.statusCode == 401 && tokens != null;
      if (!expired) throw ApiException.from(e);

      // Another request may already have rotated the tokens.
      final AuthTokens? latest = await tokenStore.read();
      final AuthTokens? fresh =
          (latest != null && latest.accessToken != tokens.accessToken)
              ? latest
              : await _refreshOnce();
      if (fresh == null) throw ApiException.from(e);
      try {
        return await run(fresh.accessToken);
      } on Object catch (retryError) {
        throw ApiException.from(retryError);
      }
    } on Object catch (e) {
      throw ApiException.from(e);
    }
  }

  static Map<String, dynamic>? _cleanQuery(Map<String, dynamic>? query) {
    if (query == null) return null;
    final Map<String, dynamic> out = <String, dynamic>{};
    query.forEach((String k, dynamic v) {
      final String? encoded = ListQuery.encodeValue(v);
      if (encoded != null) out[k] = encoded;
    });
    return out;
  }

  static Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const ApiException.unknown(
      'The server sent a response this app could not read.',
    );
  }
}
