// ignore_for_file: use_build_context_synchronously, depend_on_referenced_packages

import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../app_colors.dart' as app_colors;
import '../customwidget/snakbar_helper.dart';

/// API base URL — override at build time via `--dart-define=API_BASE_URL=...`
/// so the same bundle can target dev / staging / prod without recompiling.
const String _defaultApiBaseUrl = 'http://localhost:3000';
const String apiBaseUrl =
    String.fromEnvironment('API_BASE_URL', defaultValue: _defaultApiBaseUrl);

/// Thrown by `ApiHelper.me()` when the server returned 404 — i.e. the
/// authenticated user has no Mongo profile yet (signup wasn't completed).
class ProfileMissingException implements Exception {
  const ProfileMissingException();
  @override
  String toString() => 'ProfileMissingException';
}

/// Thrown by `ApiHelper.me()` (and possibly other helpers in the future) for
/// every non-404 failure — network error, 5xx, malformed response, etc.
class ApiException implements Exception {
  final String message;
  const ApiException(this.message);
  @override
  String toString() => 'ApiException: $message';
}

class ApiHelper {
  /// Returns headers with the current user's Firebase ID token attached.
  /// Forces a fresh token when the cached one is close to expiry.
  static Future<Map<String, String>> _authHeaders({
    bool forceRefresh = false,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    final token = user == null ? null : await user.getIdToken(forceRefresh);
    return {
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  static Uri _u(String path) => Uri.parse('$apiBaseUrl/$path');

  /// Network timeout for every API call. Without this, a stalled request on a
  /// flaky/slow connection (e.g. mobile through the tunnel) would hang forever,
  /// leaving callers (like the login spinner) stuck. On timeout `http` throws
  /// `TimeoutException`, which callers surface as a normal failure.
  static const Duration _timeout = Duration(seconds: 20);

  // The timeout wraps the WHOLE operation — `_authHeaders()` (which calls
  // Firebase `getIdToken()`) AND the HTTP call — so a stall in either one can
  // never hang the caller forever. On timeout `http`/`Future` throw
  // `TimeoutException`, surfaced to callers as a normal failure.
  static Future<http.Response> _post(String path, [Object? body]) {
    return Future(() async {
      final headers = await _authHeaders();
      return http.post(_u(path),
          headers: headers, body: body == null ? null : jsonEncode(body));
    }).timeout(_timeout);
  }

  static Future<http.Response> _get(String path) {
    return Future(() async {
      final headers = await _authHeaders();
      return http.get(_u(path), headers: headers);
    }).timeout(_timeout);
  }

  // ---------- user ----------

  /// Creates the Mongo profile for the *currently signed-in* Firebase user.
  /// The server reads uid + email from the ID token, so we never send them
  /// in the body. Caller passes display fields only.
  static Future<bool> registration(
    String name,
    String number,
    String img,
    String type,
    BuildContext context,
  ) async {
    try {
      final r = await _post('register', {
        'name': name,
        'number': number,
        'img': img,
        'type': type,
      });
      final data = jsonDecode(utf8.decode(r.bodyBytes));
      if (r.statusCode >= 200 && r.statusCode < 300) {
        if (context.mounted) show_snackbar(context, data['message'] ?? 'ok');
        return data['status'] == true;
      }
      if (context.mounted) {
        show_snackbar(context, data['message'] ?? 'register failed',
            app_colors.red);
      }
      return false;
    } catch (e) {
      debugPrint('registration error: $e');
      if (context.mounted) {
        show_snackbar(context, 'try again later', app_colors.red);
      }
      return false;
    }
  }

  /// Returns the current user's profile (the Mongo row + an `admin` flag).
  /// 404 means the user has signed in to Firebase but never completed signup.
  static Future<Map?> me() async {
    try {
      final r = await _get('me');
      if (r.statusCode == 200) {
        return jsonDecode(utf8.decode(r.bodyBytes))['data'] as Map?;
      }
      // 404 means: token is valid but the user has no Mongo profile yet.
      // The login flow distinguishes this from a network failure so the
      // user sees the right error message.
      if (r.statusCode == 404) {
        throw const ProfileMissingException();
      }
      throw ApiException(
          'me returned HTTP ${r.statusCode}: ${utf8.decode(r.bodyBytes)}');
    } on ProfileMissingException {
      rethrow;
    } catch (e) {
      debugPrint('me error: $e');
      throw ApiException(e.toString());
    }
  }

  /// Look up a user by Firebase UID (preferred) or email (fallback).
  /// Used by chat name lookup + detail-page owner info.
  static Future<Map> findOne({String? uid, String? email}) async {
    try {
      final body = uid != null ? {'uid': uid} : {'email': email};
      final r = await _post('findone', body);
      final data = jsonDecode(utf8.decode(r.bodyBytes));
      return (data['data'] as Map?) ?? {};
    } catch (_) {
      return {};
    }
  }

  static Future<List> allUsers() async {
    try {
      final r = await _post('allusers');
      return (jsonDecode(utf8.decode(r.bodyBytes))['data'] as List?) ?? [];
    } catch (_) {
      return [];
    }
  }

  static Future<bool> deleteUser(String id) async {
    try {
      final r = await _post('deleteusers', {'id': id});
      return jsonDecode(utf8.decode(r.bodyBytes))['status'] == true;
    } catch (_) {
      return false;
    }
  }

  // ---------- cars ----------

  static Future<bool> registerCar(
    String title,
    String des,
    List img,
    String price,
    String km,
    String city,
    String year,
    String brand,
    String register,
    String color,
    String engine,
    String enginecapacity,
    String transmission,
    String assembly,
    BuildContext context,
  ) async {
    try {
      final r = await _post('registercar', {
        'title': title,
        'des': des,
        'img': img,
        'price': price,
        'milage': km,
        'city': city,
        'year': year,
        'brand': brand,
        'register': register,
        'color': color,
        'engine': engine,
        'enginecapacity': enginecapacity,
        'transmission': transmission,
        'assembly': assembly,
        'status': 'false',
      });
      final data = jsonDecode(utf8.decode(r.bodyBytes));
      if (context.mounted) show_snackbar(context, data['message'] ?? 'ok');
      return data['status'] == true;
    } catch (e) {
      if (context.mounted) {
        show_snackbar(context, 'try again later', app_colors.red);
      }
      return false;
    }
  }

  static Future<List> allCar() async {
    try {
      final r = await _post('allcar');
      return (jsonDecode(utf8.decode(r.bodyBytes))['data'] as List?) ?? [];
    } catch (_) {
      return [];
    }
  }

  static Future<bool> statusChange(String id, String status) async {
    try {
      final r = await _post('statuschange', {'id': id, 'status': status});
      return jsonDecode(utf8.decode(r.bodyBytes))['status'] == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> deleteCar(String id) async {
    try {
      final r = await _post('deletecar', {'id': id});
      return jsonDecode(utf8.decode(r.bodyBytes))['status'] == true;
    } catch (_) {
      return false;
    }
  }

  static Future<Map> findonecar(String id) async {
    try {
      final r = await _post('findonecar', {'id': id});
      return (jsonDecode(utf8.decode(r.bodyBytes))['data'] as Map?) ?? {};
    } catch (_) {
      return {};
    }
  }

  // ---------- products ----------

  static Future<bool> registerProduct(
    String title,
    String des,
    List img,
    String price,
    BuildContext context,
  ) async {
    try {
      final r = await _post('registerproduct', {
        'title': title,
        'des': des,
        'img': img,
        'price': price,
      });
      final data = jsonDecode(utf8.decode(r.bodyBytes));
      if (context.mounted) show_snackbar(context, data['message'] ?? 'ok');
      return data['status'] == true;
    } catch (_) {
      if (context.mounted) {
        show_snackbar(context, 'try again later', app_colors.red);
      }
      return false;
    }
  }

  static Future<List> allProducts() async {
    try {
      final r = await _post('allproduct');
      return (jsonDecode(utf8.decode(r.bodyBytes))['data'] as List?) ?? [];
    } catch (_) {
      return [];
    }
  }

  static Future<bool> statusChangeProduct(String id, String status) async {
    try {
      final r = await _post('statuschangeproduct', {'id': id, 'status': status});
      return jsonDecode(utf8.decode(r.bodyBytes))['status'] == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> deleteProduct(String id) async {
    try {
      final r = await _post('deleteproduct', {'id': id});
      return jsonDecode(utf8.decode(r.bodyBytes))['status'] == true;
    } catch (_) {
      return false;
    }
  }

  static Future<Map> findoneproduct(String id) async {
    try {
      final r = await _post('findoneproduct', {'id': id});
      return (jsonDecode(utf8.decode(r.bodyBytes))['data'] as Map?) ?? {};
    } catch (_) {
      return {};
    }
  }

  // ---------- cart ----------

  static Future<bool> registercart(
    String pid,
    String quantity,
    String type,
    BuildContext context,
  ) async {
    try {
      final r = await _post('registercart', {
        'pid': pid,
        'quantity': quantity,
        'type': type,
      });
      final data = jsonDecode(utf8.decode(r.bodyBytes));
      if (context.mounted) show_snackbar(context, data['message'] ?? 'ok');
      return data['status'] == true;
    } catch (_) {
      if (context.mounted) {
        show_snackbar(context, 'try again later', app_colors.red);
      }
      return false;
    }
  }

  static Future<List> allcart() async {
    try {
      final r = await _post('allcart');
      return (jsonDecode(utf8.decode(r.bodyBytes))['data'] as List?) ?? [];
    } catch (_) {
      return [];
    }
  }

  static Future<bool> changecartproduct(String id, String quantity) async {
    try {
      final r = await _post('changecartproduct', {'id': id, 'quantity': quantity});
      return jsonDecode(utf8.decode(r.bodyBytes))['status'] == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> deletecart(String id) async {
    try {
      final r = await _post('deletecart', {'id': id});
      return jsonDecode(utf8.decode(r.bodyBytes))['status'] == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> checkout() async {
    try {
      final r = await _post('checkout');
      return jsonDecode(utf8.decode(r.bodyBytes))['status'] == true;
    } catch (_) {
      return false;
    }
  }

  // ---------- reminders (renamed from "remainder") ----------

  static Future<bool> registerReminder(
    String title,
    String des,
    String date,
    String freq,
    BuildContext context,
  ) async {
    try {
      final r = await _post('registerreminder', {
        'title': title,
        'des': des,
        'date': date,
        'freq': freq,
      });
      final data = jsonDecode(utf8.decode(r.bodyBytes));
      if (context.mounted) show_snackbar(context, data['message'] ?? 'ok');
      return data['status'] == true;
    } catch (_) {
      if (context.mounted) {
        show_snackbar(context, 'try again later', app_colors.red);
      }
      return false;
    }
  }

  static Future<List> allReminder() async {
    try {
      final r = await _post('allreminder');
      return (jsonDecode(utf8.decode(r.bodyBytes))['data'] as List?) ?? [];
    } catch (_) {
      return [];
    }
  }

  static Future<bool> updateRemDate(String id, dynamic date) async {
    try {
      final r = await _post('updateremdate', {'id': id, 'date': date});
      return jsonDecode(utf8.decode(r.bodyBytes))['status'] == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> deleteReminder(String id) async {
    try {
      final r = await _post('deletereminder', {'id': id});
      return jsonDecode(utf8.decode(r.bodyBytes))['status'] == true;
    } catch (_) {
      return false;
    }
  }

  // ---------- chat ----------

  /// Server picks uid from the auth token; caller supplies the other party.
  static Future<Map> registerChat(String did) async {
    try {
      final r = await _post('registerchat', {'did': did});
      return jsonDecode(utf8.decode(r.bodyBytes)) as Map;
    } catch (_) {
      return {};
    }
  }

  static Future<Map> allChatByid(String id) async {
    try {
      final r = await _post('allchatbyid', {'id': id});
      return (jsonDecode(utf8.decode(r.bodyBytes))['data'] as Map?) ?? {};
    } catch (_) {
      return {};
    }
  }

  /// Returns every chat the *caller* participates in. No uid in the body —
  /// the server uses the auth token.
  static Future<List> allChatBydid() async {
    try {
      final r = await _post('allchatbydid');
      return (jsonDecode(utf8.decode(r.bodyBytes))['data'] as List?) ?? [];
    } catch (_) {
      return [];
    }
  }

  static Future<bool> addChat(String id, Map data) async {
    try {
      final r = await _post('addchat', {'id': id, 'data': data});
      return jsonDecode(utf8.decode(r.bodyBytes))['status'] == true;
    } catch (_) {
      return false;
    }
  }
}
