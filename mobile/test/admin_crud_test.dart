import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:mobile/models/artwork_model.dart';
import 'package:mobile/models/category_model.dart';
import 'package:mobile/models/user_model.dart';
import 'package:mobile/providers/auth_provider.dart';
import 'package:mobile/providers/favorites_provider.dart';
import 'package:mobile/providers/gallery_provider.dart';
import 'package:mobile/screens/admin_dashboard_screen.dart';
import 'package:mobile/services/api_service.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/storage_service.dart';

class _InMemoryStorageService extends StorageService {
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

class _RoleFakeAuthService extends AuthService {
  final String role;
  _RoleFakeAuthService({required this.role});

  @override
  Future<String> login({required String email, required String password}) async {
    return 'test_jwt_token';
  }

  @override
  Future<UserModel> getCurrentUser(String token) async {
    return UserModel(
      id: 1,
      fullName: role == 'admin' ? 'Orhan Yağız' : 'Normal Kullanıcı',
      email: role == 'admin' ? 'admin@atelier.com' : 'user@atelier.com',
      role: role,
    );
  }
}

class _AdminFakeApiService extends ApiService {
  bool shouldFailMutation = false;
  int _nextId = 10;

  final List<CategoryModel> categories = [
    CategoryModel(id: 1, name: 'Yüksek Rönesans', description: 'Rönesans'),
    CategoryModel(id: 2, name: 'Barok', description: 'Barok'),
  ];

  final List<ArtworkModel> artworks = [
    ArtworkModel(
      id: 1,
      title: 'Davud',
      artist: 'Michelangelo',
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
  }) async {
    return List<ArtworkModel>.from(artworks);
  }

  @override
  Future<ArtworkModel> createArtwork(ArtworkModel artwork) async {
    if (shouldFailMutation) {
      throw Exception('Bu işlem için yönetici (admin) yetkisi gereklidir.');
    }
    final created = artwork.copyWith(id: _nextId++);
    artworks.add(created);
    return created;
  }

  @override
  Future<ArtworkModel> updateArtwork(int artworkId, ArtworkModel artwork) async {
    if (shouldFailMutation) {
      throw Exception('Güncelleme başarısız.');
    }
    final idx = artworks.indexWhere((a) => a.id == artworkId);
    final updated = artwork.copyWith(id: artworkId);
    if (idx >= 0) artworks[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteArtwork(int artworkId) async {
    if (shouldFailMutation) {
      throw Exception('Silme işlemi başarısız.');
    }
    artworks.removeWhere((a) => a.id == artworkId);
  }
}

Future<Widget> _buildTestApp({
  required String role,
  required _AdminFakeApiService api,
}) async {
  final storage = _InMemoryStorageService();
  final authProvider = AuthProvider(
    authService: _RoleFakeAuthService(role: role),
    storageService: storage,
  );
  await authProvider.login(email: 'a@b.com', password: 'password123');

  final galleryProvider = GalleryProvider(apiService: api);
  await galleryProvider.loadInitialData();

  final favoritesProvider = FavoritesProvider(apiService: api);

  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
      ChangeNotifierProvider<GalleryProvider>.value(value: galleryProvider),
      ChangeNotifierProvider<FavoritesProvider>.value(value: favoritesProvider),
    ],
    child: MaterialApp(
      home: const AdminDashboardScreen(),
      routes: {
        '/artwork-form': (context) => const ArtworkFormScreen(),
      },
    ),
  );
}

void main() {
  group('ArtworkModel & Admin CRUD Kontrat Testleri (7. Hafta)', () {
    test('toCrudJson ArtworkCreate/ArtworkUpdate backend kontratıyla birebir örtüşmelidir', () {
      final model = ArtworkModel(
        id: 99,
        title: '  Son Akşam Yemeği  ',
        artist: '  Leonardo da Vinci ',
        year: 1498,
        imageUrl: ' https://example.com/last_supper.jpg ',
        description: ' Fresk ',
        categoryId: 1,
        artistBio: 'Rönesans ustası',
        artistPeriod: '1452-1519',
      );

      final payload = model.toCrudJson();

      expect(
        payload,
        equals({
          'title': 'Son Akşam Yemeği',
          'artist': 'Leonardo da Vinci',
          'year': 1498,
          'image_url': 'https://example.com/last_supper.jpg',
          'description': 'Fresk',
          'category_id': 1,
        }),
      );
      expect(payload.containsKey('id'), isFalse);
      expect(payload.containsKey('artist_bio'), isFalse);
    });

    testWidgets('Normal user rolü yönetici paneline erişememelidir', (tester) async {
      final api = _AdminFakeApiService();
      final app = await _buildTestApp(role: 'user', api: api);

      await tester.pumpWidget(app);
      await tester.pump();

      expect(find.text('Yönetici Yetkisi Gerekli'), findsOneWidget);
      expect(find.text('Yeni Eser'), findsNothing);
    });

    testWidgets('Admin yeni eser ekleyebilmeli ve liste anlık güncellenmelidir', (tester) async {
      final api = _AdminFakeApiService();
      final app = await _buildTestApp(role: 'admin', api: api);

      await tester.pumpWidget(app);
      await tester.pump();

      expect(find.text('Davud'), findsOneWidget);

      await tester.tap(find.text('Yeni Eser'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Yeni Eser Ekle'), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Mona Lisa');
      await tester.enterText(fields.at(1), 'Leonardo da Vinci');
      await tester.enterText(fields.at(2), '1503');
      await tester.enterText(fields.at(3), 'https://example.com/mona.jpg');
      await tester.enterText(fields.at(4), 'Klasik portre');

      await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -600));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Eseri Galeriye Ekle'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Yönetici Paneli'), findsOneWidget);
      expect(find.text('Mona Lisa'), findsOneWidget);
      expect(find.text('"Mona Lisa" galeriye eklendi.'), findsOneWidget);
    });

    testWidgets('Admin mevcut eseri düzenleyebilmeli ve API hatasında form açık kalmalıdır', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final api = _AdminFakeApiService()..shouldFailMutation = true;
      final app = await _buildTestApp(role: 'admin', api: api);

      await tester.pumpWidget(app);
      await tester.pump();

      await tester.tap(find.byTooltip('Düzenle').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Eseri Düzenle'), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Davud (Güncel)');

      await tester.tap(find.text('Değişiklikleri Kaydet'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Hata durumunda form kapanmamalı ve hata SnackBar'ı görünmeli
      expect(find.text('Eseri Düzenle'), findsOneWidget);
      expect(find.text('Güncelleme başarısız.'), findsOneWidget);

      // SnackBar'ı kapatıp tekrar kaydetmeyi dene
      ScaffoldMessenger.of(tester.element(find.byType(Form))).hideCurrentSnackBar();
      await tester.pump(const Duration(milliseconds: 350));

      // Hata düzelince kaydetme başarılı olmalı
      api.shouldFailMutation = false;
      await tester.tap(find.text('Değişiklikleri Kaydet'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Yönetici Paneli'), findsOneWidget);
      expect(find.text('Davud (Güncel)'), findsOneWidget);
      expect(find.text('"Davud (Güncel)" başarıyla güncellendi.'), findsOneWidget);
    });

    testWidgets('Admin onay diyaloğu ile eseri silebilmelidir', (tester) async {
      final api = _AdminFakeApiService();
      final app = await _buildTestApp(role: 'admin', api: api);

      await tester.pumpWidget(app);
      await tester.pump();

      await tester.tap(find.byTooltip('Sil').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Eseri Sil'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Sil'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Davud'), findsNothing);
      expect(find.text('"Davud" galeriden silindi.'), findsOneWidget);
    });
  });
}
