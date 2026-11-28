import 'dart:async';
import 'dart:convert';

import '../models/listing_photo.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

/// Set with --dart-define=API_BASE_URL=http://localhost:3000 on Flutter web.
/// Android emulator: http://10.0.2.2:3000. Physical phones require a reachable
/// LAN address and HTTPS for production.
class AuthApi {
  AuthApi({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _base = Uri.parse(baseUrl ??
            const String.fromEnvironment('API_BASE_URL',
                defaultValue: 'http://localhost:3000'));

  final http.Client _client;
  final Uri _base;

  /// Resolve API-owned media paths against the configured API origin.
  String? resolveCatalogImage(Object? value) {
    if (value is! String || value.trim().isEmpty) return null;
    final uri = Uri.tryParse(value.trim());
    if (uri == null) return null;
    final localPath = RegExp(r'^/media/catalog/[a-f0-9]{64}\.(webp|png|jpg|jpeg|gif)$');
    final localHost = const ['localhost', '127.0.0.1', '10.0.2.2', '::1'].contains(uri.host);
    if (localPath.hasMatch(uri.path) &&
        ((!uri.hasScheme && !uri.hasAuthority) ||
            (localHost && (uri.scheme == 'http' || uri.scheme == 'https')))) {
      return _base.resolve(uri.path).toString();
    }
    if (uri.scheme == 'https' && uri.host.isNotEmpty && uri.userInfo.isEmpty) {
      return uri.toString();
    }
    return null;
  }


  static bool isListingImagePath(Object? value, {required bool privateView}) {
    if (value is! String) return false;
    final segment = privateView ? 'private-images' : 'images';
    final uuid = r'[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}';
    return RegExp('^/marketplace/$uuid/$segment/$uuid' r'\.webp$').hasMatch(value);
  }

  String? resolveListingImage(Object? value) =>
      isListingImagePath(value, privateView: false)
          ? _base.resolve(value as String).toString() : null;

  Future<Uint8List> privateListingImage(String path, String token) async {
    if (!isListingImagePath(path, privateView: true)) {
      throw const AuthApiException('Invalid image path.');
    }
    final request = http.Request('GET', _base.resolve(path))
      ..followRedirects = false
      ..headers['Authorization'] = 'Bearer $token';
    final streamed = await _client.send(request).timeout(const Duration(seconds: 15));
    final response = await http.Response.fromStream(streamed)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw AuthApiException('Image unavailable.', statusCode: response.statusCode);
    }
    if (response.headers['content-type']?.split(';').first != 'image/webp') {
      throw const AuthApiException('Invalid image response.');
    }
    return response.bodyBytes;
  }

  Future<Map<String, dynamic>> uploadListing(
    Map<String, dynamic> details, List<ListingPhoto> photos, String token,
  ) {
    final request = http.MultipartRequest('POST', _base.resolve('/marketplace/with-images'))
      ..followRedirects = false
      ..headers['Authorization'] = 'Bearer $token'
      ..headers['Accept'] = 'application/json'
      ..fields['details'] = jsonEncode(details);
    for (final photo in photos) {
      request.files.add(http.MultipartFile.fromBytes('images', photo.bytes,
        filename: photo.name));
    }
    return _sendJson(request, timeout: const Duration(seconds: 90));
  }

  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
  }) => request('POST', '/auth/register',
      body: {'name': name, 'email': email, 'password': password});

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) => request('POST', '/auth/login',
      body: {'email': email, 'password': password});

  Future<Map<String, dynamic>> me(String accessToken) =>
      request('GET', '/auth/me', accessToken: accessToken);

  Future<Map<String, dynamic>> updateName(
          String accessToken, String name) =>
      request('PATCH', '/auth/me',
          accessToken: accessToken, body: {'name': name});

  Future<Map<String, dynamic>> request(
    String method,
    String route, {
    Map<String, dynamic>? body,
    String? accessToken,
  }) async {
    final uri = _base.resolve(route);
    final request = http.Request(method, uri);
    request.headers['Accept'] = 'application/json';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    if (accessToken != null) {
      request.headers['Authorization'] = 'Bearer $accessToken';
    }
    return _sendJson(request);
  }

  Future<Map<String, dynamic>> _sendJson(http.BaseRequest request, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    try {
      final streamed = await _client.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed).timeout(timeout);
      Object? decoded;
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        throw const AuthApiException('Unexpected response from the server.');
      }
      if (decoded is! Map<String, dynamic>) {
        throw const AuthApiException('Unexpected response from the server.');
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = decoded['message'];
        final explanation = message is String
            ? message
            : message is List
                ? message.join(', ')
                : 'Request failed. Please try again.';
        throw AuthApiException(explanation, statusCode: response.statusCode);
      }
      return decoded;
    } on AuthApiException {
      rethrow;
    } on TimeoutException {
      throw const AuthApiException('Server timed out. Please try again.');
    } on http.ClientException {
      throw const AuthApiException('Cannot reach the server. Check the API URL.');
    }
  }

  void close() => _client.close();
}

class AuthApiException implements Exception {
  const AuthApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class AccountCreatedButLoginFailedException implements Exception {
  const AccountCreatedButLoginFailedException();
}

class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
  });

  final String id;
  final String name;
  final String email;
  final String role;

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final email = json['email'];
    final role = json['role'];
    if (id is! String || id.isEmpty || name is! String ||
        name.trim().isEmpty || email is! String || role is! String) {
      throw const FormatException('Invalid user data from server');
    }
    return AuthUser(id: id, name: name, email: email, role: role);
  }
}

/// Manages the authentication session provided by the NestJS backend.
/// Never grant permissions based on Flutter UI state alone.
class AuthSession extends ChangeNotifier {
  AuthSession({
    AuthApi? api,
    FlutterSecureStorage? storage,
  })  : _api = api ?? AuthApi(),
        _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'engibridge_nest_access_token';
  final AuthApi _api;
  final FlutterSecureStorage _storage;

  bool _initializing = true;
  String? _token;
  AuthUser? _user;
  int _generation = 0;

  bool get initializing => _initializing;
  bool get isAuthenticated => _user != null && _token != null;
  AuthUser? get user => _user;

  Future<void> restore() async {
    final current = ++_generation;
    try {
      final token = await _storage.read(key: _tokenKey);
      if (current != _generation) return;
      if (token != null && token.isNotEmpty) {
        final response = await _api.me(token);
        if (current != _generation) return;
        _user = AuthUser.fromJson(response);
        _token = token;
      }
    } catch (_) {
      if (current != _generation) return;
      _token = null;
      _user = null;
      try {
        await _storage.delete(key: _tokenKey);
      } catch (_) {
        // A storage failure must not authenticate a user.
      }
    } finally {
      if (current == _generation) {
        _initializing = false;
        notifyListeners();
      }
    }
  }

  Future<void> login(String email, String password) async {
    final current = ++_generation;
    final response = await _api.login(email: email, password: password);
    final token = response['accessToken'];
    final userData = response['user'];
    if (token is! String || token.isEmpty ||
        userData is! Map<String, dynamic>) {
      throw const AuthApiException('Invalid login response from server.');
    }
    final user = AuthUser.fromJson(userData);
    if (current != _generation) return;
    await _storage.write(key: _tokenKey, value: token);
    if (current != _generation) return;
    _token = token;
    _user = user;
    _initializing = false;
    notifyListeners();
  }

  /// Registration does not issue a session. Log in with the new credentials.
  Future<void> signUp(String name, String email, String password) async {
    await _api.register(name: name, email: email, password: password);
    try {
      await login(email, password);
    } catch (_) {
      // The account exists now: do not let users accidentally re-register it.
      throw const AccountCreatedButLoginFailedException();
    }
  }

  Future<void> updateDisplayName(String input) async {
    final token = _token;
    if (token == null) throw const AuthApiException('Please sign in.');
    try {
      final response = await _api.updateName(token, input.trim());
      _user = AuthUser.fromJson(response);
      notifyListeners();
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await invalidate();
      }
      rethrow;
    }
  }

  Future<void> signOut({bool revokeServer = true}) async {
    ++_generation;
    final oldToken = _token;
    _token = null;
    _user = null;
    _initializing = false;
    notifyListeners();
    await _storage.delete(key: _tokenKey);
    if (revokeServer && oldToken != null) {
      try {
        await _api.request('POST', '/auth/logout', accessToken: oldToken);
      } catch (_) {
        // Offline logout must still clear the local token.
      }
    }
  }

  Future<void> changePassword(String currentPassword, String newPassword) async {
    await authorizedRequest('PATCH', '/auth/password', body: {
      'currentPassword': currentPassword,
      'newPassword': newPassword,
    });
    await signOut(revokeServer: false);
  }

  Future<Map<String, dynamic>> authorizedRequest(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final token = _token;
    if (token == null) throw const AuthApiException('Please sign in.', statusCode: 401);
    try {
      return await _api.request(method, path, body: body, accessToken: token);
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) await invalidate();
      rethrow;
    }
  }

  Future<Map<String, dynamic>> uploadListing(
    Map<String, dynamic> details, List<ListingPhoto> photos,
  ) async {
    final token = _token;
    final generation = _generation;
    if (token == null) throw const AuthApiException('Please sign in.', statusCode: 401);
    try {
      return await _api.uploadListing(details, photos, token);
    } on AuthApiException catch (error) {
      if (error.statusCode == 401 && generation == _generation) await invalidate();
      rethrow;
    }
  }

  Future<Uint8List> privateListingImage(String path) async {
    final token = _token;
    final generation = _generation;
    if (token == null) throw const AuthApiException('Please sign in.', statusCode: 401);
    final bytes = await _api.privateListingImage(path, token);
    if (generation != _generation) throw const AuthApiException('Session changed.');
    return bytes;
  }

  /// Call when a protected request returns 401. A server-side expired token
  /// should never leave an authenticated screen active.
  Future<void> invalidate() => signOut(revokeServer: false);

  @override
  void dispose() {
    _api.close();
    super.dispose();
  }
}

final authSession = AuthSession();
).hasMatch(value);
  }

  String? resolveListingImage(Object? value) =>
      isListingImagePath(value, privateView: false)
          ? _base.resolve(value as String).toString() : null;

  Future<Uint8List> privateListingImage(String path, String token) async {
    if (!isListingImagePath(path, privateView: true)) {
      throw const AuthApiException('Invalid image path.');
    }
    final request = http.Request('GET', _base.resolve(path))
      ..followRedirects = false
      ..headers['Authorization'] = 'Bearer $token';
    final streamed = await _client.send(request).timeout(const Duration(seconds: 15));
    final response = await http.Response.fromStream(streamed)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw AuthApiException('Image unavailable.', statusCode: response.statusCode);
    }
    if (response.headers['content-type']?.split(';').first != 'image/webp') {
      throw const AuthApiException('Invalid image response.');
    }
    return response.bodyBytes;
  }

  Future<Map<String, dynamic>> uploadListing(
    Map<String, dynamic> details, List<ListingPhoto> photos, String token,
  ) {
    final request = http.MultipartRequest('POST', _base.resolve('/marketplace/with-images'))
      ..followRedirects = false
      ..headers['Authorization'] = 'Bearer $token'
      ..headers['Accept'] = 'application/json'
      ..fields['details'] = jsonEncode(details);
    for (final photo in photos) {
      request.files.add(http.MultipartFile.fromBytes('images', photo.bytes,
        filename: photo.name));
    }
    return _sendJson(request, timeout: const Duration(seconds: 90));
  }

  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
  }) => request('POST', '/auth/register',
      body: {'name': name, 'email': email, 'password': password});

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) => request('POST', '/auth/login',
      body: {'email': email, 'password': password});

  Future<Map<String, dynamic>> me(String accessToken) =>
      request('GET', '/auth/me', accessToken: accessToken);

  Future<Map<String, dynamic>> updateName(
          String accessToken, String name) =>
      request('PATCH', '/auth/me',
          accessToken: accessToken, body: {'name': name});

  Future<Map<String, dynamic>> request(
    String method,
    String route, {
    Map<String, dynamic>? body,
    String? accessToken,
  }) async {
    final uri = _base.resolve(route);
    final request = http.Request(method, uri);
    request.headers['Accept'] = 'application/json';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    if (accessToken != null) {
      request.headers['Authorization'] = 'Bearer $accessToken';
    }
    return _sendJson(request);
  }

  Future<Map<String, dynamic>> _sendJson(http.BaseRequest request, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    try {
      final streamed = await _client.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed).timeout(timeout);
      Object? decoded;
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        throw const AuthApiException('Unexpected response from the server.');
      }
      if (decoded is! Map<String, dynamic>) {
        throw const AuthApiException('Unexpected response from the server.');
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = decoded['message'];
        final explanation = message is String
            ? message
            : message is List
                ? message.join(', ')
                : 'Request failed. Please try again.';
        throw AuthApiException(explanation, statusCode: response.statusCode);
      }
      return decoded;
    } on AuthApiException {
      rethrow;
    } on TimeoutException {
      throw const AuthApiException('Server timed out. Please try again.');
    } on http.ClientException {
      throw const AuthApiException('Cannot reach the server. Check the API URL.');
    }
  }

  void close() => _client.close();
}

class AuthApiException implements Exception {
  const AuthApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class AccountCreatedButLoginFailedException implements Exception {
  const AccountCreatedButLoginFailedException();
}

class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
  });

  final String id;
  final String name;
  final String email;
  final String role;

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final email = json['email'];
    final role = json['role'];
    if (id is! String || id.isEmpty || name is! String ||
        name.trim().isEmpty || email is! String || role is! String) {
      throw const FormatException('Invalid user data from server');
    }
    return AuthUser(id: id, name: name, email: email, role: role);
  }
}

/// Manages the authentication session provided by the NestJS backend.
/// Never grant permissions based on Flutter UI state alone.
class AuthSession extends ChangeNotifier {
  AuthSession({
    AuthApi? api,
    FlutterSecureStorage? storage,
  })  : _api = api ?? AuthApi(),
        _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'engibridge_nest_access_token';
  final AuthApi _api;
  final FlutterSecureStorage _storage;

  bool _initializing = true;
  String? _token;
  AuthUser? _user;
  int _generation = 0;

  bool get initializing => _initializing;
  bool get isAuthenticated => _user != null && _token != null;
  AuthUser? get user => _user;

  Future<void> restore() async {
    final current = ++_generation;
    try {
      final token = await _storage.read(key: _tokenKey);
      if (current != _generation) return;
      if (token != null && token.isNotEmpty) {
        final response = await _api.me(token);
        if (current != _generation) return;
        _user = AuthUser.fromJson(response);
        _token = token;
      }
    } catch (_) {
      if (current != _generation) return;
      _token = null;
      _user = null;
      try {
        await _storage.delete(key: _tokenKey);
      } catch (_) {
        // A storage failure must not authenticate a user.
      }
    } finally {
      if (current == _generation) {
        _initializing = false;
        notifyListeners();
      }
    }
  }

  Future<void> login(String email, String password) async {
    final current = ++_generation;
    final response = await _api.login(email: email, password: password);
    final token = response['accessToken'];
    final userData = response['user'];
    if (token is! String || token.isEmpty ||
        userData is! Map<String, dynamic>) {
      throw const AuthApiException('Invalid login response from server.');
    }
    final user = AuthUser.fromJson(userData);
    if (current != _generation) return;
    await _storage.write(key: _tokenKey, value: token);
    if (current != _generation) return;
    _token = token;
    _user = user;
    _initializing = false;
    notifyListeners();
  }

  /// Registration does not issue a session. Log in with the new credentials.
  Future<void> signUp(String name, String email, String password) async {
    await _api.register(name: name, email: email, password: password);
    try {
      await login(email, password);
    } catch (_) {
      // The account exists now: do not let users accidentally re-register it.
      throw const AccountCreatedButLoginFailedException();
    }
  }

  Future<void> updateDisplayName(String input) async {
    final token = _token;
    if (token == null) throw const AuthApiException('Please sign in.');
    try {
      final response = await _api.updateName(token, input.trim());
      _user = AuthUser.fromJson(response);
      notifyListeners();
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await invalidate();
      }
      rethrow;
    }
  }

  Future<void> signOut({bool revokeServer = true}) async {
    ++_generation;
    final oldToken = _token;
    _token = null;
    _user = null;
    _initializing = false;
    notifyListeners();
    await _storage.delete(key: _tokenKey);
    if (revokeServer && oldToken != null) {
      try {
        await _api.request('POST', '/auth/logout', accessToken: oldToken);
      } catch (_) {
        // Offline logout must still clear the local token.
      }
    }
  }

  Future<void> changePassword(String currentPassword, String newPassword) async {
    await authorizedRequest('PATCH', '/auth/password', body: {
      'currentPassword': currentPassword,
      'newPassword': newPassword,
    });
    await signOut(revokeServer: false);
  }

  Future<Map<String, dynamic>> authorizedRequest(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final token = _token;
    if (token == null) throw const AuthApiException('Please sign in.', statusCode: 401);
    try {
      return await _api.request(method, path, body: body, accessToken: token);
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) await invalidate();
      rethrow;
    }
  }

  Future<Map<String, dynamic>> uploadListing(
    Map<String, dynamic> details, List<ListingPhoto> photos,
  ) async {
    final token = _token;
    final generation = _generation;
    if (token == null) throw const AuthApiException('Please sign in.', statusCode: 401);
    try {
      return await _api.uploadListing(details, photos, token);
    } on AuthApiException catch (error) {
      if (error.statusCode == 401 && generation == _generation) await invalidate();
      rethrow;
    }
  }

  Future<Uint8List> privateListingImage(String path) async {
    final token = _token;
    final generation = _generation;
    if (token == null) throw const AuthApiException('Please sign in.', statusCode: 401);
    final bytes = await _api.privateListingImage(path, token);
    if (generation != _generation) throw const AuthApiException('Session changed.');
    return bytes;
  }

  /// Call when a protected request returns 401. A server-side expired token
  /// should never leave an authenticated screen active.
  Future<void> invalidate() => signOut(revokeServer: false);

  @override
  void dispose() {
    _api.close();
    super.dispose();
  }
}

final authSession = AuthSession();
