import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/models/artwork_model.dart';
import 'package:mobile/models/category_model.dart';
import 'package:mobile/providers/gallery_provider.dart';
import 'package:mobile/services/api_service.dart';

// Mock ApiService for Gallery tests
class FakeGalleryApiService extends ApiService {
  bool shouldFail = false;
  bool shouldFailMutation = false;
  int? lastCategoryId;
  String? lastQuery;
  int nextId = 3;

  final List<CategoryModel> mockCategories = [
    CategoryModel(id: 1, name: 'Yüksek Rönesans', description: 'Rönesans sanatı'),
    CategoryModel(id: 2, name: 'Barok', description: 'Barok sanatı'),
  ];

  final List<ArtworkModel> mockArtworks = [
    ArtworkModel(
      id: 1,
      title: 'Davud',
      artist: 'Michelangelo',
      year: 1504,
      imageUrl: 'https://example.com/david.jpg',
      description: 'Mermer heykel',
      categoryId: 1,
    ),
    ArtworkModel(
      id: 2,
      title: 'Aziz Matta',
      artist: 'Caravaggio',
      year: 1600,
      imageUrl: 'https://example.com/matthew.jpg',
      description: 'Barok tablo',
      categoryId: 2,
    ),
  ];

  @override
  Future<List<CategoryModel>> fetchCategories() async {
    if (shouldFail) throw Exception('Kategori hatası');
    return List<CategoryModel>.from(mockCategories);
  }

  @override
  Future<List<ArtworkModel>> fetchArtworks({
    int? categoryId,
    String? query,
    String? search,
  }) async {
    if (shouldFail) throw Exception('Eser hatası');
    lastCategoryId = categoryId;
    lastQuery = query ?? search;

    var filtered = List<ArtworkModel>.from(mockArtworks);
    if (categoryId != null) {
      filtered = filtered.where((a) => a.categoryId == categoryId).toList();
    }
    if (lastQuery != null && lastQuery!.isNotEmpty) {
      filtered = filtered
          .where((a) =>
              a.title.toLowerCase().contains(lastQuery!.toLowerCase()) ||
              a.artist.toLowerCase().contains(lastQuery!.toLowerCase()))
          .toList();
    }
    return filtered;
  }

  @override
  Future<ArtworkModel> createArtwork(ArtworkModel artwork) async {
    if (shouldFailMutation) {
      throw Exception('Bu işlem için yönetici (admin) yetkisi gereklidir.');
    }
    final created = artwork.copyWith(id: nextId++);
    mockArtworks.add(created);
    return created;
  }

  @override
  Future<ArtworkModel> updateArtwork(int artworkId, ArtworkModel artwork) async {
    if (shouldFailMutation) {
      throw Exception('Güncellenecek sanat eseri bulunamadı.');
    }
    final index = mockArtworks.indexWhere((a) => a.id == artworkId);
    if (index < 0) {
      throw Exception('Güncellenecek sanat eseri bulunamadı.');
    }
    final updated = artwork.copyWith(id: artworkId);
    mockArtworks[index] = updated;
    return updated;
  }

  @override
  Future<void> deleteArtwork(int artworkId) async {
    if (shouldFailMutation) {
      throw Exception('Silinecek sanat eseri bulunamadı.');
    }
    mockArtworks.removeWhere((a) => a.id == artworkId);
  }
}

void main() {
  group('GalleryProvider Tests (No: 23291238 State Yönetimi)', () {
    late FakeGalleryApiService fakeApi;
    late GalleryProvider galleryProvider;

    setUp(() {
      fakeApi = FakeGalleryApiService();
      galleryProvider = GalleryProvider(apiService: fakeApi);
    });

    test('Başlangıçta kategori ve eser listesi boş olmalıdır', () {
      expect(galleryProvider.categories, isEmpty);
      expect(galleryProvider.artworks, isEmpty);
      expect(galleryProvider.selectedCategoryId, isNull);
      expect(galleryProvider.searchQuery, isEmpty);
      expect(galleryProvider.isLoading, isFalse);
    });

    test('loadInitialData kategorileri ve eserleri yüklemelidir', () async {
      await galleryProvider.loadInitialData();

      expect(galleryProvider.isLoading, isFalse);
      expect(galleryProvider.categories.length, equals(2));
      expect(galleryProvider.artworks.length, equals(2));
      expect(galleryProvider.hasError, isFalse);
    });

    test('setCategory seçili akımı güncellemeli ve filtrelemelidir', () async {
      await galleryProvider.loadInitialData();
      await galleryProvider.setCategory(1);

      expect(galleryProvider.selectedCategoryId, equals(1));
      expect(galleryProvider.artworks.length, equals(1));
      expect(galleryProvider.artworks.first.title, equals('Davud'));
      expect(fakeApi.lastCategoryId, equals(1));

      // Aynı kategoriye tekrar tıklanırsa "Tümü"ne dönmelidir
      await galleryProvider.setCategory(1);
      expect(galleryProvider.selectedCategoryId, isNull);
      expect(galleryProvider.artworks.length, equals(2));
    });

    test('setSearchQuery arama sorgusunu güncellemeli ve filtrelemelidir', () async {
      await galleryProvider.loadInitialData();
      await galleryProvider.setSearchQuery('Caravaggio');

      expect(galleryProvider.searchQuery, equals('Caravaggio'));
      expect(galleryProvider.artworks.length, equals(1));
      expect(galleryProvider.artworks.first.artist, equals('Caravaggio'));
      expect(fakeApi.lastQuery, equals('Caravaggio'));
    });

    test('clearSearch arama sorgusunu sıfırlamalıdır', () async {
      await galleryProvider.loadInitialData();
      await galleryProvider.setSearchQuery('Davud');
      expect(galleryProvider.artworks.length, equals(1));

      await galleryProvider.clearSearch();
      expect(galleryProvider.searchQuery, isEmpty);
      expect(galleryProvider.artworks.length, equals(2));
    });

    test('Hata durumunda errorMessage atanmalıdır', () async {
      fakeApi.shouldFail = true;
      await galleryProvider.loadInitialData();

      expect(galleryProvider.isLoading, isFalse);
      expect(galleryProvider.hasError, isTrue);
      expect(galleryProvider.errorMessage, isNotNull);
    });

    test('createArtwork eseri eklemeli ve galeri listesini anlık yenilemelidir', () async {
      await galleryProvider.loadInitialData();
      expect(galleryProvider.artworkCount, equals(2));

      final draft = ArtworkModel(
        id: 0,
        title: 'Pieta',
        artist: 'Michelangelo',
        year: 1499,
        imageUrl: 'https://example.com/pieta.jpg',
        description: 'Mermer heykel',
        categoryId: 1,
      );

      final created = await galleryProvider.createArtwork(draft);

      expect(created.id, equals(3));
      expect(galleryProvider.isMutating, isFalse);
      expect(galleryProvider.mutationError, isNull);
      expect(galleryProvider.artworkCount, equals(3));
      expect(galleryProvider.artworks.any((a) => a.title == 'Pieta'), isTrue);
    });

    test('updateArtwork eseri güncellemeli ve listedeki veriyi yenilemelidir', () async {
      await galleryProvider.loadInitialData();

      final updatedInput = galleryProvider.artworks.first.copyWith(
        title: 'Davud (Restore Edildi)',
        year: 1504,
      );

      final updated = await galleryProvider.updateArtwork(1, updatedInput);

      expect(updated.title, equals('Davud (Restore Edildi)'));
      expect(galleryProvider.isMutating, isFalse);
      expect(
        galleryProvider.artworks.firstWhere((a) => a.id == 1).title,
        equals('Davud (Restore Edildi)'),
      );
    });

    test('deleteArtwork eseri silmeli ve listeyi anlık yenilemelidir', () async {
      await galleryProvider.loadInitialData();
      expect(galleryProvider.artworkCount, equals(2));

      await galleryProvider.deleteArtwork(2);

      expect(galleryProvider.isMutating, isFalse);
      expect(galleryProvider.artworkCount, equals(1));
      expect(galleryProvider.artworks.any((a) => a.id == 2), isFalse);
    });

    test('CRUD hata durumunda mutationError atanmalı ve mevcut galeri listesi korunmalıdır', () async {
      await galleryProvider.loadInitialData();
      fakeApi.shouldFailMutation = true;

      await expectLater(
        () => galleryProvider.deleteArtwork(1),
        throwsException,
      );

      expect(galleryProvider.isMutating, isFalse);
      expect(galleryProvider.mutationError, contains('bulunamadı'));
      expect(galleryProvider.hasError, isFalse);
      expect(galleryProvider.artworkCount, equals(2));
    });
  });
}
