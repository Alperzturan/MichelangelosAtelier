import 'package:flutter/material.dart';
import '../models/artwork_model.dart';
import '../models/favorite_model.dart';
import '../services/api_service.dart';

// No: 23291238 State Yönetimi (Provider):
// Kullanıcının "Atölyem" favori koleksiyonunu API (GET/POST/DELETE /favorites) ile yerel olarak senkronize eder.
class FavoritesProvider extends ChangeNotifier {
  final ApiService _apiService;

  final List<ArtworkModel> _favoriteArtworks = [];
  int? _syncedUserId;
  bool _isLoading = false;
  String? _errorMessage;

  FavoritesProvider({ApiService? apiService})
      : _apiService = apiService ?? ApiService();

  List<ArtworkModel> get favorites => List.unmodifiable(_favoriteArtworks);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get hasError => _errorMessage != null;
  int get count => _favoriteArtworks.length;

  bool isFavorite(int artworkId) {
    return _favoriteArtworks.any((item) => item.id == artworkId);
  }

  /// AuthProvider durumu değiştikçe (otomatik giriş, manuel giriş veya çıkış) favorileri senkronize eder.
  void syncAuthState({required bool isLoggedIn, int? userId}) {
    if (!isLoggedIn || userId == null) {
      if (_syncedUserId != null || _favoriteArtworks.isNotEmpty || _errorMessage != null) {
        _syncedUserId = null;
        clear();
      }
      return;
    }

    if (_syncedUserId != userId) {
      _syncedUserId = userId;
      loadFavorites();
    }
  }

  /// Sunucudan kullanıcının favorilerini çeker; gömülü artwork gelmezse knownArtworks veya detay API'si ile tamamlar.
  Future<void> loadFavorites({List<ArtworkModel> knownArtworks = const []}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final records = await _apiService.fetchFavorites();
      final Map<int, ArtworkModel> knownMap = {
        for (final art in knownArtworks) art.id: art,
      };

      final List<ArtworkModel> resolved = [];
      for (final FavoriteModel fav in records) {
        if (fav.artwork != null) {
          resolved.add(fav.artwork!);
        } else if (knownMap.containsKey(fav.artworkId)) {
          resolved.add(knownMap[fav.artworkId]!);
        } else {
          try {
            final fetched = await _apiService.fetchArtworkById(fav.artworkId);
            resolved.add(fetched);
          } catch (_) {}
        }
      }

      _favoriteArtworks
        ..clear()
        ..addAll(resolved);
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      final cleaned = e.toString().replaceFirst('Exception: ', '').trim();
      _errorMessage = cleaned.isNotEmpty
          ? cleaned
          : 'Favoriler yüklenemedi. Sunucu bağlantınızı kontrol edin.';
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Kalp butonuna basıldığında anında yerel listeyi günceller ve arka planda API ile senkronize eder.
  /// Eklendiyse `true`, çıkarıldıysa `false` döner; API hata verirse yerel değişikliği geri alır.
  Future<bool> toggleFavorite(ArtworkModel artwork) async {
    final existingIndex = _favoriteArtworks.indexWhere((a) => a.id == artwork.id);

    if (existingIndex >= 0) {
      final removedArtwork = _favoriteArtworks.removeAt(existingIndex);
      notifyListeners();

      try {
        await _apiService.removeFavorite(artwork.id);
        return false;
      } catch (e) {
        final safeIdx = existingIndex.clamp(0, _favoriteArtworks.length);
        _favoriteArtworks.insert(safeIdx, removedArtwork);
        notifyListeners();
        rethrow;
      }
    } else {
      _favoriteArtworks.insert(0, artwork);
      notifyListeners();

      try {
        final created = await _apiService.addFavorite(artwork.id);
        if (created.artwork != null) {
          final idx = _favoriteArtworks.indexWhere((a) => a.id == artwork.id);
          if (idx >= 0) {
            _favoriteArtworks[idx] = created.artwork!;
            notifyListeners();
          }
        }
        return true;
      } catch (e) {
        _favoriteArtworks.removeWhere((a) => a.id == artwork.id);
        notifyListeners();
        rethrow;
      }
    }
  }

  /// Dismissible ile kaydırarak silme işlemi (iyimser yerel çıkarma + API DELETE).
  Future<void> removeArtwork(ArtworkModel artwork) async {
    final existingIndex = _favoriteArtworks.indexWhere((a) => a.id == artwork.id);
    if (existingIndex < 0) return;

    final removedArtwork = _favoriteArtworks.removeAt(existingIndex);
    notifyListeners();

    try {
      await _apiService.removeFavorite(artwork.id);
    } catch (e) {
      final safeIdx = existingIndex.clamp(0, _favoriteArtworks.length);
      _favoriteArtworks.insert(safeIdx, removedArtwork);
      notifyListeners();
      rethrow;
    }
  }

  /// Geri Al (Undo) aksiyonu için eseri eski indeksine ekleyip API POST çağırır.
  Future<void> restoreArtwork(int index, ArtworkModel artwork) async {
    if (_favoriteArtworks.any((a) => a.id == artwork.id)) return;
    final safeIdx = index.clamp(0, _favoriteArtworks.length);
    _favoriteArtworks.insert(safeIdx, artwork);
    notifyListeners();

    try {
      await _apiService.addFavorite(artwork.id);
    } catch (e) {
      _favoriteArtworks.removeWhere((a) => a.id == artwork.id);
      notifyListeners();
      rethrow;
    }
  }

  void syncArtworkUpdated(ArtworkModel updated) {
    final index = _favoriteArtworks.indexWhere((a) => a.id == updated.id);
    if (index >= 0) {
      _favoriteArtworks[index] = updated;
      notifyListeners();
    }
  }

  void syncArtworkDeleted(int artworkId) {
    final before = _favoriteArtworks.length;
    _favoriteArtworks.removeWhere((a) => a.id == artworkId);
    if (_favoriteArtworks.length != before) {
      notifyListeners();
    }
  }

  void clear() {
    _favoriteArtworks.clear();
    _errorMessage = null;
    _isLoading = false;
    notifyListeners();
  }
}
