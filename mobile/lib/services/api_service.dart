import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import '../models/artwork_model.dart';
import '../models/category_model.dart';
import '../models/favorite_model.dart';
import '../models/review_model.dart';
import 'storage_service.dart';

class ApiService {
  final StorageService _storageService;

  ApiService({StorageService? storageService})
      : _storageService = storageService ?? StorageService();

  static const String _envBaseUrl = String.fromEnvironment('API_URL');

  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
    if (kIsWeb) return 'http://localhost:8000';
    try {
      if (Platform.isAndroid) return 'http://10.0.2.2:8000';
    } catch (_) {}
    return 'http://localhost:8000';
  }

  // 3. Hafta: StorageService üzerinden JWT Token saklama, okuma ve silme
  Future<void> saveToken(String token) async {
    await _storageService.saveToken(token);
  }

  Future<String?> getToken() async {
    return await _storageService.getToken();
  }

  Future<void> deleteToken() async {
    await _storageService.deleteToken();
  }

  // 3. Hafta: Kullanıcı Girişi (/auth/login) ve Token Kaydetme
  Future<String> login({
    required String email,
    required String password,
  }) async {
    var uri = Uri.parse('$baseUrl/api/v1/auth/login');
    var response = await http.post(
      uri,
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {
        'username': email,
        'password': password,
      },
    );

    if (response.statusCode == 404) {
      uri = Uri.parse('$baseUrl/auth/login');
      response = await http.post(
        uri,
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'username': email,
          'password': password,
        },
      );
    }

    if (response.statusCode == 200) {
      final data = json.decode(utf8.decode(response.bodyBytes));
      final token = data['access_token'];
      if (token != null) {
        await saveToken(token);
        return token;
      } else {
        throw Exception('Token alınamadı.');
      }
    } else {
      throw Exception('Giriş başarısız: ${response.statusCode}');
    }
  }

  // 4. Hafta: Kategori (category_id) ve Arama (q) destekli eser listeleme (/api/v1/artworks/?category_id=&q=)
  Future<List<ArtworkModel>> fetchArtworks({
    int? categoryId,
    String? query,
    String? search,
  }) async {
    final effectiveQuery = (query != null && query.trim().isNotEmpty)
        ? query.trim()
        : (search != null && search.trim().isNotEmpty ? search.trim() : null);

    final Map<String, String> queryParams = {};
    if (categoryId != null) {
      queryParams['category_id'] = categoryId.toString();
    }
    if (effectiveQuery != null) {
      queryParams['q'] = effectiveQuery;
    }

    final uri = Uri.parse('$baseUrl/api/v1/artworks/').replace(
      queryParameters: queryParams.isNotEmpty ? queryParams : null,
    );

    final response = await http.get(uri);

    if (response.statusCode == 200) {
      Iterable data = json.decode(utf8.decode(response.bodyBytes));
      return data.map((item) => ArtworkModel.fromJson(item)).toList();
    } else {
      throw Exception('Sanat eserleri yüklenemedi.');
    }
  }

  Future<List<CategoryModel>> fetchCategories() async {
    final response = await http.get(Uri.parse('$baseUrl/api/v1/categories/'));

    if (response.statusCode == 200) {
      Iterable data = json.decode(utf8.decode(response.bodyBytes));
      return data.map((item) => CategoryModel.fromJson(item)).toList();
    } else {
      throw Exception('Kategoriler yüklenemedi.');
    }
  }

  // FastAPI hata gövdesinden okunabilir Türkçe "detail" mesajını ayıklar
  String _extractErrorMessage(http.Response response, String fallback) {
    try {
      final decoded = json.decode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic> && decoded['detail'] != null) {
        final detail = decoded['detail'];
        if (detail is String && detail.trim().isNotEmpty) {
          return detail.trim();
        }
        if (detail is List && detail.isNotEmpty) {
          final first = detail.first;
          if (first is Map<String, dynamic> && first['msg'] != null) {
            return first['msg'].toString();
          }
        }
      }
    } catch (_) {}
    return fallback;
  }

  // 5. Hafta: Tekil Eser Detayı (GET /api/v1/artworks/{id})
  Future<ArtworkModel> fetchArtworkById(int artworkId) async {
    final uri = Uri.parse('$baseUrl/api/v1/artworks/$artworkId');
    final response = await http.get(uri);

    if (response.statusCode == 200) {
      final data = json.decode(utf8.decode(response.bodyBytes));
      return ArtworkModel.fromJson(data);
    } else if (response.statusCode == 404) {
      throw Exception(_extractErrorMessage(response, 'Sanat eseri bulunamadı.'));
    } else {
      throw Exception(
        _extractErrorMessage(
          response,
          'Eser detayı yüklenemedi (${response.statusCode}).',
        ),
      );
    }
  }

  // 5. Hafta: Eser İncelemelerini Listeleme (GET /api/v1/reviews/?artwork_id=)
  Future<List<ReviewModel>> fetchReviews({int? artworkId}) async {
    final Map<String, String> queryParams = {};
    if (artworkId != null) {
      queryParams['artwork_id'] = artworkId.toString();
    }

    final uri = Uri.parse('$baseUrl/api/v1/reviews/').replace(
      queryParameters: queryParams.isNotEmpty ? queryParams : null,
    );

    final response = await http.get(uri);

    if (response.statusCode == 200) {
      final Iterable data = json.decode(utf8.decode(response.bodyBytes));
      var reviews = data.map((item) => ReviewModel.fromJson(item)).toList();
      if (artworkId != null) {
        reviews = reviews.where((r) => r.artworkId == artworkId).toList();
      }
      return reviews;
    } else {
      throw Exception(
        _extractErrorMessage(
          response,
          'Değerlendirmeler yüklenemedi (${response.statusCode}).',
        ),
      );
    }
  }

  // 5. Hafta: Yeni İnceleme ve 1-5 Yıldız Puanı Gönderme (JWT Korumalı POST /api/v1/reviews/)
  Future<ReviewModel> createReview({
    required int artworkId,
    required int rating,
    required String comment,
  }) async {
    final token = await getToken();
    if (token == null || token.isEmpty) {
      throw Exception('Değerlendirme yapmak için giriş yapmanız gerekiyor.');
    }

    final uri = Uri.parse('$baseUrl/api/v1/reviews/');
    final response = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: json.encode({
        'artwork_id': artworkId,
        'rating': rating,
        'comment': comment.trim(),
      }),
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      final data = json.decode(utf8.decode(response.bodyBytes));
      return ReviewModel.fromJson(data);
    } else if (response.statusCode == 401) {
      throw Exception('Oturum süreniz dolmuş. Lütfen tekrar giriş yapın.');
    } else if (response.statusCode == 404) {
      throw Exception(
        _extractErrorMessage(
          response,
          'Değerlendirilmek istenen sanat eseri bulunamadı.',
        ),
      );
    } else if (response.statusCode == 422) {
      throw Exception(
        _extractErrorMessage(
          response,
          'Lütfen 1-5 arası puan ve geçerli bir yorum girin.',
        ),
      );
    } else {
      throw Exception(
        _extractErrorMessage(
          response,
          'Değerlendirme gönderilemedi (${response.statusCode}).',
        ),
      );
    }
  }

  // Giriş yapmış kullanıcının favori koleksiyonunu getirir (GET /api/v1/favorites/)
  Future<List<FavoriteModel>> fetchFavorites() async {
    final token = await getToken();
    if (token == null || token.isEmpty) {
      throw Exception('Favorileri görüntülemek için giriş yapmanız gerekiyor.');
    }

    final uri = Uri.parse('$baseUrl/api/v1/favorites/');
    final response = await http.get(
      uri,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      final Iterable data = json.decode(utf8.decode(response.bodyBytes));
      return data
          .map((item) => FavoriteModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } else if (response.statusCode == 401) {
      throw Exception('Oturum süreniz dolmuş. Lütfen tekrar giriş yapın.');
    } else {
      throw Exception(
        _extractErrorMessage(
          response,
          'Favoriler yüklenemedi (${response.statusCode}).',
        ),
      );
    }
  }

  // Sanat eserini favorilere ekler (POST /api/v1/favorites/)
  Future<FavoriteModel> addFavorite(int artworkId) async {
    final token = await getToken();
    if (token == null || token.isEmpty) {
      throw Exception('Favorilere eklemek için giriş yapmanız gerekiyor.');
    }

    final uri = Uri.parse('$baseUrl/api/v1/favorites/');
    final response = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: json.encode({'artwork_id': artworkId}),
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      final data = json.decode(utf8.decode(response.bodyBytes));
      return FavoriteModel.fromJson(data as Map<String, dynamic>);
    } else if (response.statusCode == 401) {
      throw Exception('Oturum süreniz dolmuş. Lütfen tekrar giriş yapın.');
    } else if (response.statusCode == 404) {
      throw Exception(
        _extractErrorMessage(
          response,
          'Favorilere eklenmek istenen sanat eseri bulunamadı.',
        ),
      );
    } else if (response.statusCode == 409) {
      throw Exception(
        _extractErrorMessage(
          response,
          'Bu eser zaten favorilerinizde bulunuyor.',
        ),
      );
    } else {
      throw Exception(
        _extractErrorMessage(
          response,
          'Favorilere eklenemedi (${response.statusCode}).',
        ),
      );
    }
  }

  // Sanat eserini favorilerden çıkarır (DELETE /api/v1/favorites/{artwork_id})
  Future<void> removeFavorite(int artworkId) async {
    final token = await getToken();
    if (token == null || token.isEmpty) {
      throw Exception('Favorilerden çıkarmak için giriş yapmanız gerekiyor.');
    }

    final uri = Uri.parse('$baseUrl/api/v1/favorites/$artworkId');
    final response = await http.delete(
      uri,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200 || response.statusCode == 204) {
      return;
    } else if (response.statusCode == 401) {
      throw Exception('Oturum süreniz dolmuş. Lütfen tekrar giriş yapın.');
    } else if (response.statusCode == 404) {
      throw Exception(
        _extractErrorMessage(
          response,
          'Favorilerinizde bu esere ait kayıt bulunamadı.',
        ),
      );
    } else {
      throw Exception(
        _extractErrorMessage(
          response,
          'Favorilerden çıkarılamadı (${response.statusCode}).',
        ),
      );
    }
  }

  Future<String> _requireToken(String missingTokenMessage) async {
    final token = await getToken();
    if (token == null || token.isEmpty) {
      throw Exception(missingTokenMessage);
    }
    return token;
  }

  Never _throwAdminArtworkError(
    http.Response response, {
    required String notFoundFallback,
    required String validationFallback,
    required String defaultFallback,
  }) {
    if (response.statusCode == 401) {
      throw Exception('Oturum süreniz dolmuş. Lütfen tekrar giriş yapın.');
    } else if (response.statusCode == 403) {
      throw Exception(
        _extractErrorMessage(
          response,
          'Bu işlem için yönetici (admin) yetkisi gereklidir.',
        ),
      );
    } else if (response.statusCode == 404) {
      throw Exception(_extractErrorMessage(response, notFoundFallback));
    } else if (response.statusCode == 400 || response.statusCode == 422) {
      throw Exception(_extractErrorMessage(response, validationFallback));
    } else {
      throw Exception(
        _extractErrorMessage(
          response,
          '$defaultFallback (${response.statusCode}).',
        ),
      );
    }
  }

  // 7. Hafta (Admin): Yeni sanat eseri ekler (POST /api/v1/artworks/)
  Future<ArtworkModel> createArtwork(ArtworkModel artwork) async {
    final token = await _requireToken(
      'Yeni sanat eseri eklemek için yönetici olarak giriş yapmanız gerekiyor.',
    );

    final uri = Uri.parse('$baseUrl/api/v1/artworks/');
    final response = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: json.encode(artwork.toCrudJson()),
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      final data = json.decode(utf8.decode(response.bodyBytes));
      return ArtworkModel.fromJson(data as Map<String, dynamic>);
    }

    _throwAdminArtworkError(
      response,
      notFoundFallback: 'Belirtilen sanat akımı (kategori) bulunamadı.',
      validationFallback: 'Lütfen eser bilgilerini eksiksiz ve geçerli formatta girin.',
      defaultFallback: 'Sanat eseri eklenemedi',
    );
  }

  // 7. Hafta (Admin): Mevcut sanat eserini günceller (PUT /api/v1/artworks/{artwork_id})
  Future<ArtworkModel> updateArtwork(int artworkId, ArtworkModel artwork) async {
    final token = await _requireToken(
      'Sanat eserini güncellemek için yönetici olarak giriş yapmanız gerekiyor.',
    );

    final uri = Uri.parse('$baseUrl/api/v1/artworks/$artworkId');
    final response = await http.put(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: json.encode(artwork.toCrudJson()),
    );

    if (response.statusCode == 200) {
      final data = json.decode(utf8.decode(response.bodyBytes));
      return ArtworkModel.fromJson(data as Map<String, dynamic>);
    }

    _throwAdminArtworkError(
      response,
      notFoundFallback: 'Güncellenecek sanat eseri veya kategori bulunamadı.',
      validationFallback: 'Lütfen güncellenecek eser bilgilerini geçerli formatta girin.',
      defaultFallback: 'Sanat eseri güncellenemedi',
    );
  }

  // 7. Hafta (Admin): Sanat eserini siler (DELETE /api/v1/artworks/{artwork_id})
  Future<void> deleteArtwork(int artworkId) async {
    final token = await _requireToken(
      'Sanat eserini silmek için yönetici olarak giriş yapmanız gerekiyor.',
    );

    final uri = Uri.parse('$baseUrl/api/v1/artworks/$artworkId');
    final response = await http.delete(
      uri,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200 || response.statusCode == 204) {
      return;
    }

    _throwAdminArtworkError(
      response,
      notFoundFallback: 'Silinecek sanat eseri bulunamadı.',
      validationFallback: 'Geçersiz eser silme isteği.',
      defaultFallback: 'Sanat eseri silinemedi',
    );
  }
}
