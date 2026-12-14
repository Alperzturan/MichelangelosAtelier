import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:mobile/main.dart';
import 'package:mobile/models/artwork_model.dart';
import 'package:mobile/models/category_model.dart';
import 'package:mobile/models/favorite_model.dart';
import 'package:mobile/models/review_model.dart';
import 'package:mobile/models/user_model.dart';
import 'package:mobile/providers/auth_provider.dart';
import 'package:mobile/providers/favorites_provider.dart';
import 'package:mobile/providers/gallery_provider.dart';
import 'package:mobile/providers/review_provider.dart';
import 'package:mobile/screens/admin_dashboard_screen.dart';
import 'package:mobile/screens/artwork_detail_screen.dart';
import 'package:mobile/services/api_service.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/storage_service.dart';

class _MemStorage extends StorageService {
  String? _token;
  String? _user;

  @override
  Future<void> saveToken(String token) async => _token = token;

  @override
  Future<String?> getToken() async => _token;

  @override
  Future<void> deleteToken() async => _token = null;

  @override
  Future<void> saveUserData(String userDataJson) async => _user = userDataJson;

  @override
  Future<String?> getUserData() async => _user;

  @override
  Future<void> clearAll() async {
    _token = null;
    _user = null;
  }
}

class _RoleAuthService extends AuthService {
  final String role;
  _RoleAuthService({required this.role});

  @override
  Future<String> login({required String email, required String password}) async =>
      'fake_jwt_token';

  @override
  Future<UserModel> getCurrentUser(String token) async {
    return UserModel(
      id: role == 'admin' ? 1 : 2,
      fullName: role == 'admin' ? 'Michelangelo Admin' : 'Sanatsever Üye',
      email: role == 'admin' ? 'admin@atelier.com' : 'user@atelier.com',
      role: role,
    );
  }
}

class _E2eFakeApiService extends ApiService {
  int _nextId = 100;

  final List<CategoryModel> categories = [
    CategoryModel(id: 1, name: 'Yüksek Rönesans', description: 'Rönesans'),
    CategoryModel(id: 2, name: 'Barok', description: 'Barok'),
  ];

  final List<ArtworkModel> artworks = [
    ArtworkModel(
      id: 1,
      title: 'Davud',
      artist: 'Michelangelo Buonarroti',
      year: 1504,
      imageUrl: 'https://example.com/david.jpg',
      description: 'Mermer heykel',
      categoryId: 1,
    ),
  ];

  @override
  Future<List<CategoryModel>> fetchCategories() async =>
      List<CategoryModel>.from(categories);

  @override
  Future<List<ArtworkModel>> fetchArtworks({
    int? categoryId,
    String? query,
    String? search,
  }) async =>
      List<ArtworkModel>.from(artworks);

  @override
  Future<ArtworkModel> fetchArtworkById(int artworkId) async {
    return artworks.firstWhere((a) => a.id == artworkId);
  }

  @override
  Future<List<ReviewModel>> fetchReviews({int? artworkId}) async => const [];

  @override
  Future<List<FavoriteModel>> fetchFavorites() async => const [];

  @override
  Future<ArtworkModel> createArtwork(ArtworkModel artwork) async {
    final created = artwork.copyWith(id: _nextId++);
    artworks.add(created);
    return created;
  }

  @override
  Future<ArtworkModel> updateArtwork(int artworkId, ArtworkModel artwork) async {
    final idx = artworks.indexWhere((a) => a.id == artworkId);
    final updated = artwork.copyWith(id: artworkId);
    if (idx >= 0) artworks[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteArtwork(int artworkId) async {
    artworks.removeWhere((a) => a.id == artworkId);
  }
}

Future<Widget> _wrapWithProviders({
  required Widget home,
  required _E2eFakeApiService api,
  AuthProvider? authProvider,
  GalleryProvider? galleryProvider,
  FavoritesProvider? favoritesProvider,
}) async {
  final auth = authProvider ??
      AuthProvider(
        authService: _RoleAuthService(role: 'user'),
        storageService: _MemStorage(),
      );
  final gallery = galleryProvider ?? GalleryProvider(apiService: api);
  if (gallery.artworks.isEmpty) {
    await gallery.loadInitialData();
  }
  final favorites = favoritesProvider ?? FavoritesProvider(apiService: api);
  final reviews = ReviewProvider(apiService: api);

  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ChangeNotifierProvider<GalleryProvider>.value(value: gallery),
      ChangeNotifierProvider<FavoritesProvider>.value(value: favorites),
      ChangeNotifierProvider<ReviewProvider>.value(value: reviews),
    ],
    child: MaterialApp(
      home: home,
      routes: {
        '/artwork-detail': (context) => const ArtworkDetailScreen(),
        '/admin-dashboard': (context) => const AdminDashboardScreen(),
        '/artwork-form': (context) => const ArtworkFormScreen(),
      },
    ),
  );
}

void main() {
  group('Rol Tabanlı Dinamik Gizleme ve Uçtan Uca CRUD Testleri', () {
    testWidgets(
      'Ziyaretçi ve normal kullanıcıda Yönetim sekmesi ve detay admin butonları gizli olmalıdır',
      (tester) async {
        final api = _E2eFakeApiService();

        // 1. Ziyaretçi (giriş yapmamış)
        final guestApp = await _wrapWithProviders(
          home: const MainNavigationScreen(),
          api: api,
        );
        await tester.pumpWidget(guestApp);
        await tester.pump();

        expect(find.text('Yönetim'), findsNothing);
        expect(find.text('Galeri'), findsOneWidget);
        expect(find.text('Atölyem'), findsOneWidget);
        expect(find.text('Giriş'), findsOneWidget);

        // 2. Normal kullanıcı (role: 'user')
        final userAuth = AuthProvider(
          authService: _RoleAuthService(role: 'user'),
          storageService: _MemStorage(),
        );
        await userAuth.login(email: 'user@atelier.com', password: 'password123');

        final userNavApp = await _wrapWithProviders(
          home: const MainNavigationScreen(),
          api: api,
          authProvider: userAuth,
        );
        await tester.pumpWidget(userNavApp);
        await tester.pump();

        expect(find.text('Yönetim'), findsNothing);
        expect(find.text('Profil'), findsOneWidget);

        // 3. Normal kullanıcıda ArtworkDetailScreen'de Düzenle/Sil butonları gizli
        final detailApp = await _wrapWithProviders(
          home: ArtworkDetailScreen(initialArtwork: api.artworks.first),
          api: api,
          authProvider: userAuth,
        );
        await tester.pumpWidget(detailApp);
        await tester.pump();

        expect(find.byTooltip('Eseri Düzenle'), findsNothing);
        expect(find.byTooltip('Eseri Sil'), findsNothing);
      },
    );

    testWidgets(
      'Admin girişinde Yönetim sekmesi ve detay admin butonları görünür, çıkışta tekrar gizlenir',
      (tester) async {
        final api = _E2eFakeApiService();
        final adminAuth = AuthProvider(
          authService: _RoleAuthService(role: 'admin'),
          storageService: _MemStorage(),
        );
        await adminAuth.login(email: 'admin@atelier.com', password: 'password123');

        final navApp = await _wrapWithProviders(
          home: const MainNavigationScreen(),
          api: api,
          authProvider: adminAuth,
        );
        await tester.pumpWidget(navApp);
        await tester.pump();

        expect(find.text('Yönetim'), findsOneWidget);

        // Yönetim sekmesine geç ve çıkış yapıldığında IndexError olmadan gizlendiğini doğrula
        await tester.tap(find.text('Yönetim'));
        await tester.pump();
        expect(find.text('Yönetici Paneli'), findsOneWidget);

        await adminAuth.logout();
        await tester.pump();
        expect(find.text('Yönetim'), findsNothing);

        // Tekrar admin girişi yapıp ArtworkDetailScreen butonlarını doğrula
        await adminAuth.login(email: 'admin@atelier.com', password: 'password123');
        final detailApp = await _wrapWithProviders(
          home: ArtworkDetailScreen(initialArtwork: api.artworks.first),
          api: api,
          authProvider: adminAuth,
        );
        await tester.pumpWidget(detailApp);
        await tester.pump();

        expect(find.byTooltip('Eseri Düzenle'), findsOneWidget);
        expect(find.byTooltip('Eseri Sil'), findsOneWidget);
      },
    );

    testWidgets(
      'Admin mobilden uçtan uca tam CRUD (Ekle -> Listele -> Güncelle -> Onaylı Silme) yapabilmelidir',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final api = _E2eFakeApiService();
        final adminAuth = AuthProvider(
          authService: _RoleAuthService(role: 'admin'),
          storageService: _MemStorage(),
        );
        await adminAuth.login(email: 'admin@atelier.com', password: 'password123');

        final gallery = GalleryProvider(apiService: api);
        await gallery.loadInitialData();

        final app = await _wrapWithProviders(
          home: const AdminDashboardScreen(),
          api: api,
          authProvider: adminAuth,
          galleryProvider: gallery,
        );
        await tester.pumpWidget(app);
        await tester.pump();

        // 1. CREATE: Yeni eser ekle
        await tester.tap(find.text('Yeni Eser'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        final createFields = find.byType(TextFormField);
        await tester.enterText(createFields.at(0), 'Atina Okulu');
        await tester.enterText(createFields.at(1), 'Raffaello Sanzio');
        await tester.enterText(createFields.at(2), '1511');
        await tester.enterText(createFields.at(3), 'https://example.com/athens.jpg');
        await tester.enterText(createFields.at(4), 'Vatikan freski');

        await tester.tap(find.text('Eseri Galeriye Ekle'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // 2. READ: Yeni eser listede görünüyor
        expect(find.text('Atina Okulu'), findsOneWidget);

        // 3. UPDATE: Yeni eseri düzenle
        await tester.tap(find.byTooltip('Düzenle').last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        final editFields = find.byType(TextFormField);
        await tester.enterText(editFields.at(0), 'Atina Okulu (Fresk)');
        await tester.tap(find.text('Değişiklikleri Kaydet'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('Atina Okulu (Fresk)'), findsOneWidget);

        // 4. DELETE (Vazgeç): AlertDialog açılır, Vazgeç seçilince eser kalır
        await tester.tap(find.byTooltip('Sil').last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.text('Eseri Silmeyi Onayla'), findsOneWidget);
        await tester.tap(find.text('Vazgeç'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text('Atina Okulu (Fresk)'), findsOneWidget);

        // 5. DELETE (Onayla): Kalıcı Olarak Sil seçilince eser listeden kalkar
        await tester.tap(find.byTooltip('Sil').last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        await tester.tap(find.text('Kalıcı Olarak Sil'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('Atina Okulu (Fresk)'), findsNothing);
        expect(gallery.artworks.length, equals(1));
      },
    );
  });
}
