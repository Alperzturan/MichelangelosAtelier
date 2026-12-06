import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/models/artwork_model.dart';
import 'package:mobile/models/favorite_model.dart';
import 'package:mobile/providers/favorites_provider.dart';
import 'package:mobile/services/api_service.dart';

class FakeFavoritesApiService extends ApiService {
  bool shouldFailLoad = false;
  bool shouldFailMutation = false;

  final ArtworkModel david = ArtworkModel(
    id: 1,
    title: 'Davud (David)',
    artist: 'Michelangelo Buonarroti',
    year: 1504,
    imageUrl: 'https://example.com/david.jpg',
    description: 'Mermer heykel',
    categoryId: 2,
  );

  final ArtworkModel monaLisa = ArtworkModel(
    id: 4,
    title: 'Mona Lisa',
    artist: 'Leonardo da Vinci',
    year: 1503,
    imageUrl: 'https://example.com/monalisa.jpg',
    description: 'Sfumato portre',
    categoryId: 1,
  );

  late List<FavoriteModel> serverFavorites;

  FakeFavoritesApiService() {
    serverFavorites = [
      FavoriteModel(
        id: 10,
        userId: 2,
        artworkId: 1,
        createdAt: DateTime(2026, 12, 1),
        artwork: david,
      ),
    ];
  }

  @override
  Future<List<FavoriteModel>> fetchFavorites() async {
    if (shouldFailLoad) throw Exception('Sunucu hatası');
    return List<FavoriteModel>.from(serverFavorites);
  }

  @override
  Future<FavoriteModel> addFavorite(int artworkId) async {
    if (shouldFailMutation) throw Exception('Favorilere eklenemedi.');
    final artwork = artworkId == 4 ? monaLisa : david;
    final created = FavoriteModel(
      id: 20 + artworkId,
      userId: 2,
      artworkId: artworkId,
      createdAt: DateTime(2026, 12, 6),
      artwork: artwork,
    );
    serverFavorites.insert(0, created);
    return created;
  }

  @override
  Future<void> removeFavorite(int artworkId) async {
    if (shouldFailMutation) throw Exception('Favorilerden çıkarılamadı.');
    serverFavorites.removeWhere((f) => f.artworkId == artworkId);
  }
}

void main() {
  group('FavoritesProvider Tests (No: 23291238 State Yönetimi)', () {
    late FakeFavoritesApiService fakeApi;
    late FavoritesProvider provider;

    setUp(() {
      fakeApi = FakeFavoritesApiService();
      provider = FavoritesProvider(apiService: fakeApi);
    });

    test('Başlangıçta favori listesi boş ve isLoading false olmalıdır', () {
      expect(provider.favorites, isEmpty);
      expect(provider.count, equals(0));
      expect(provider.isLoading, isFalse);
      expect(provider.hasError, isFalse);
    });

    test('loadFavorites sunucudaki favori eserleri yüklemelidir', () async {
      await provider.loadFavorites();

      expect(provider.isLoading, isFalse);
      expect(provider.count, equals(1));
      expect(provider.isFavorite(1), isTrue);
      expect(provider.favorites.first.title, equals('Davud (David)'));
    });

    test('toggleFavorite olmayan eseri eklemeli, olan eseri çıkarmalıdır', () async {
      await provider.loadFavorites();

      final added = await provider.toggleFavorite(fakeApi.monaLisa);
      expect(added, isTrue);
      expect(provider.isFavorite(4), isTrue);
      expect(provider.count, equals(2));

      final removed = await provider.toggleFavorite(fakeApi.monaLisa);
      expect(removed, isFalse);
      expect(provider.isFavorite(4), isFalse);
      expect(provider.count, equals(1));
    });

    test('removeArtwork ve restoreArtwork Dismissible geri alma akışını korumalıdır', () async {
      await provider.loadFavorites();
      expect(provider.isFavorite(1), isTrue);

      await provider.removeArtwork(fakeApi.david);
      expect(provider.isFavorite(1), isFalse);
      expect(provider.count, equals(0));

      await provider.restoreArtwork(0, fakeApi.david);
      expect(provider.isFavorite(1), isTrue);
      expect(provider.count, equals(1));
    });

    test('API hata fırlattığında iyimser değişiklik geri alınmalıdır (rollback)', () async {
      await provider.loadFavorites();
      fakeApi.shouldFailMutation = true;

      await expectLater(
        () => provider.toggleFavorite(fakeApi.monaLisa),
        throwsException,
      );
      expect(provider.isFavorite(4), isFalse);
      expect(provider.count, equals(1));

      await expectLater(
        () => provider.removeArtwork(fakeApi.david),
        throwsException,
      );
      expect(provider.isFavorite(1), isTrue);
      expect(provider.count, equals(1));
    });

    test('syncAuthState oturum açılınca yüklemeli, kapanınca listeyi temizlemelidir', () async {
      provider.syncAuthState(isLoggedIn: true, userId: 2);
      await Future<void>.delayed(Duration.zero);

      expect(provider.count, equals(1));
      expect(provider.isFavorite(1), isTrue);

      provider.syncAuthState(isLoggedIn: false, userId: null);
      expect(provider.count, equals(0));
      expect(provider.favorites, isEmpty);
    });
  });
}
