import 'package:flutter/material.dart';
import '../models/artwork_model.dart';
import '../models/category_model.dart';
import '../services/api_service.dart';

// No: 23291238 State Yönetimi (Provider):
// Seçili aktif akımı, arama kutusundaki sorguyu ve anlık yüklenme/hata durumunu tutan galeri state mekanizması.
class GalleryProvider extends ChangeNotifier {
  final ApiService _apiService;

  List<CategoryModel> _categories = [];
  List<ArtworkModel> _artworks = [];
  int? _selectedCategoryId;
  String _searchQuery = '';
  bool _isLoading = false;
  bool _isMutating = false;
  String? _errorMessage;
  String? _mutationError;

  GalleryProvider({ApiService? apiService})
      : _apiService = apiService ?? ApiService();

  // Getters
  List<CategoryModel> get categories => _categories;
  List<ArtworkModel> get artworks => _artworks;
  int? get selectedCategoryId => _selectedCategoryId;
  String get searchQuery => _searchQuery;
  bool get isLoading => _isLoading;
  bool get isMutating => _isMutating;
  String? get errorMessage => _errorMessage;
  String? get mutationError => _mutationError;
  bool get hasError => _errorMessage != null;
  int get artworkCount => _artworks.length;

  // Başlangıç verilerini (kategoriler ve tüm eserler) yükleme
  Future<void> loadInitialData() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final categoriesFuture = _apiService.fetchCategories();
      final artworksFuture = _apiService.fetchArtworks(
        categoryId: _selectedCategoryId,
        query: _searchQuery,
      );

      final results = await Future.wait([categoriesFuture, artworksFuture]);

      _categories = results[0] as List<CategoryModel>;
      _artworks = results[1] as List<ArtworkModel>;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Galeri verileri yüklenemedi. Sunucu bağlantınızı kontrol edin.';
      _isLoading = false;
      notifyListeners();
    }
  }

  // Seçili sanat akımını (kategoriyi) değiştirme ve listeyi güncelleme
  Future<void> setCategory(int? categoryId) async {
    if (_selectedCategoryId == categoryId) {
      _selectedCategoryId = null; // Zaten seçiliyse seçimi kaldır ("Tümü")
    } else {
      _selectedCategoryId = categoryId;
    }
    await fetchArtworks();
  }

  // Arama sorgusunu güncelleme ve listeyi filtreleme
  Future<void> setSearchQuery(String query) async {
    _searchQuery = query;
    await fetchArtworks();
  }

  // Arama kutusunu temizleme
  Future<void> clearSearch() async {
    _searchQuery = '';
    await fetchArtworks();
  }

  // Backend'den filtrelenmiş eserleri çekme
  Future<void> fetchArtworks() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await _apiService.fetchArtworks(
        categoryId: _selectedCategoryId,
        query: _searchQuery,
        search: _searchQuery,
      );
      _artworks = results;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Filtrelenen eserler yüklenemedi.';
      _isLoading = false;
      notifyListeners();
    }
  }

  // Tüm galeri verilerini yeniden yükleme (Pull-to-refresh)
  Future<void> refresh() async {
    await loadInitialData();
  }

  bool _matchesCurrentFilter(ArtworkModel artwork) {
    final matchesCategory =
        _selectedCategoryId == null || artwork.categoryId == _selectedCategoryId;
    final q = _searchQuery.trim().toLowerCase();
    final matchesQuery = q.isEmpty ||
        artwork.title.toLowerCase().contains(q) ||
        artwork.artist.toLowerCase().contains(q);
    return matchesCategory && matchesQuery;
  }

  Future<void> _refreshArtworksAfterMutation(
    void Function() applyLocalFallback,
  ) async {
    try {
      _artworks = await _apiService.fetchArtworks(
        categoryId: _selectedCategoryId,
        query: _searchQuery,
        search: _searchQuery,
      );
    } catch (_) {
      applyLocalFallback();
    }
  }

  String _cleanError(Object error) {
    final msg = error.toString().replaceFirst('Exception: ', '').trim();
    return msg.isNotEmpty ? msg : 'İşlem sırasında bir hata oluştu.';
  }

  // 7. Hafta (Admin): Yeni eser ekler ve galeri/yönetici listesini anlık yeniler
  Future<ArtworkModel> createArtwork(ArtworkModel artwork) async {
    _isMutating = true;
    _mutationError = null;
    notifyListeners();

    try {
      final created = await _apiService.createArtwork(artwork);
      await _refreshArtworksAfterMutation(() {
        if (_matchesCurrentFilter(created) &&
            !_artworks.any((item) => item.id == created.id)) {
          _artworks = [..._artworks, created];
        }
      });
      _isMutating = false;
      notifyListeners();
      return created;
    } catch (e) {
      _mutationError = _cleanError(e);
      _isMutating = false;
      notifyListeners();
      rethrow;
    }
  }

  // 7. Hafta (Admin): Mevcut eseri günceller ve listeyi anlık yeniler
  Future<ArtworkModel> updateArtwork(int artworkId, ArtworkModel artwork) async {
    _isMutating = true;
    _mutationError = null;
    notifyListeners();

    try {
      final updated = await _apiService.updateArtwork(artworkId, artwork);
      await _refreshArtworksAfterMutation(() {
        if (_matchesCurrentFilter(updated)) {
          final index = _artworks.indexWhere((item) => item.id == artworkId);
          if (index >= 0) {
            final next = List<ArtworkModel>.from(_artworks);
            next[index] = updated;
            _artworks = next;
          } else {
            _artworks = [..._artworks, updated];
          }
        } else {
          _artworks = _artworks.where((item) => item.id != artworkId).toList();
        }
      });
      _isMutating = false;
      notifyListeners();
      return updated;
    } catch (e) {
      _mutationError = _cleanError(e);
      _isMutating = false;
      notifyListeners();
      rethrow;
    }
  }

  // 7. Hafta (Admin): Eseri siler ve listeyi anlık yeniler
  Future<void> deleteArtwork(int artworkId) async {
    _isMutating = true;
    _mutationError = null;
    notifyListeners();

    try {
      await _apiService.deleteArtwork(artworkId);
      await _refreshArtworksAfterMutation(() {
        _artworks = _artworks.where((item) => item.id != artworkId).toList();
      });
      _isMutating = false;
      notifyListeners();
    } catch (e) {
      _mutationError = _cleanError(e);
      _isMutating = false;
      notifyListeners();
      rethrow;
    }
  }

  void clearMutationError() {
    _mutationError = null;
    notifyListeners();
  }
}
