import 'package:flutter/material.dart';
import '../models/artwork_model.dart';
import '../models/review_model.dart';
import '../services/api_service.dart';

// 5. Hafta State Yönetimi (Provider):
// Eser detayı (GET /artworks/{id}) ve inceleme/puanlama (GET & POST /reviews) durumlarını yönetir.
class ReviewProvider extends ChangeNotifier {
  final ApiService _apiService;

  int? _currentArtworkId;
  ArtworkModel? _artworkDetail;
  List<ReviewModel> _reviews = [];
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  String? _submitError;

  ReviewProvider({ApiService? apiService})
      : _apiService = apiService ?? ApiService();

  int? get currentArtworkId => _currentArtworkId;
  ArtworkModel? get artworkDetail => _artworkDetail;
  List<ReviewModel> get reviews => _reviews;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  String? get submitError => _submitError;
  bool get hasError => _errorMessage != null;
  int get reviewCount => _reviews.length;

  double get averageRating {
    if (_reviews.isEmpty) return 0.0;
    final total = _reviews.fold<int>(0, (sum, item) => sum + item.rating);
    return total / _reviews.length;
  }

  Future<void> loadArtworkAndReviews(
    int artworkId, {
    ArtworkModel? fallbackArtwork,
  }) async {
    _currentArtworkId = artworkId;
    _isLoading = true;
    _errorMessage = null;
    _submitError = null;
    _artworkDetail = fallbackArtwork;
    _reviews = [];
    notifyListeners();

    try {
      ArtworkModel? fetchedDetail = fallbackArtwork;
      try {
        fetchedDetail = await _apiService.fetchArtworkById(artworkId);
      } catch (_) {
        fetchedDetail = fallbackArtwork;
      }

      final fetchedReviews = await _apiService.fetchReviews(artworkId: artworkId);

      // Kullanıcı bu arada başka bir esere geçtiyse eski cevabı yoksay
      if (_currentArtworkId != artworkId) return;

      _artworkDetail = fetchedDetail;
      _reviews = fetchedReviews;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      if (_currentArtworkId != artworkId) return;
      final cleaned = e.toString().replaceFirst('Exception: ', '').trim();
      _errorMessage = cleaned.isNotEmpty
          ? cleaned
          : 'Değerlendirmeler yüklenemedi. Sunucu bağlantınızı kontrol edin.';
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> submitReview({
    required int artworkId,
    required int rating,
    required String comment,
  }) async {
    _isSubmitting = true;
    _submitError = null;
    notifyListeners();

    try {
      final created = await _apiService.createReview(
        artworkId: artworkId,
        rating: rating,
        comment: comment,
      );

      if (_currentArtworkId == artworkId) {
        _reviews = [created, ..._reviews];
      }
      _isSubmitting = false;
      notifyListeners();
      return true;
    } catch (e) {
      _submitError = e.toString().replaceFirst('Exception: ', '').trim();
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  void clearErrors() {
    _errorMessage = null;
    _submitError = null;
    notifyListeners();
  }
}
