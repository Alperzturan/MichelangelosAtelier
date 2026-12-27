import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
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
import 'package:mobile/screens/favorites_screen.dart';
import 'package:mobile/screens/gallery_home_screen.dart';
import 'package:mobile/screens/login_screen.dart';
import 'package:mobile/services/api_service.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/storage_service.dart';
import 'package:mobile/widgets/app_snackbar.dart';
import 'package:mobile/widgets/delete_artwork_dialog.dart';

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

class _AdminFakeAuth extends AuthService {
  @override
  Future<String> login({required String email, required String password}) async =>
      'fake_admin_token';

  @override
  Future<UserModel> getCurrentUser(String token) async => UserModel(
        id: 1,
        fullName: 'Michelangelo Buonarroti',
        email: 'admin@atelier.com',
        role: 'admin',
      );
}

class _ResponsiveFakeApi extends ApiService {
  final List<CategoryModel> categories = [
    CategoryModel(id: 1, name: 'Yüksek Rönesans', description: 'Rönesans'),
    CategoryModel(id: 2, name: 'Barok', description: 'Barok'),
  ];

  final List<ArtworkModel> artworks = [
    ArtworkModel(
      id: 1,
      title: 'Davud (David)',
      artist: 'Michelangelo Buonarroti',
      year: 1504,
      imageUrl: 'https://example.com/david.jpg',
      description: 'Rönesans heykel sanatının zirvesi kabul edilen mermer başyapıt.',
      categoryId: 1,
    ),
    ArtworkModel(
      id: 2,
      title: 'Mona Lisa',
      artist: 'Leonardo da Vinci',
      year: 1503,
      imageUrl: 'https://example.com/monalisa.jpg',
      description: 'Sfumato tekniğiyle ünlü tablo.',
      categoryId: 1,
    ),
  ];

  @override
  Future<List<CategoryModel>> fetchCategories() async => categories;

  @override
  Future<List<ArtworkModel>> fetchArtworks({
    int? categoryId,
    String? query,
    String? search,
  }) async =>
      artworks;

  @override
  Future<ArtworkModel> fetchArtworkById(int artworkId) async => artworks.first;

  @override
  Future<List<ReviewModel>> fetchReviews({int? artworkId}) async => const [];

  @override
  Future<List<FavoriteModel>> fetchFavorites() async => [
        FavoriteModel(
          id: 10,
          userId: 1,
          artworkId: 1,
          createdAt: DateTime(2026, 12, 1),
          artwork: artworks.first,
        ),
      ];
}

Future<Widget> _buildResponsiveHost({
  required Widget screen,
  required _ResponsiveFakeApi api,
}) async {
  final auth = AuthProvider(
    authService: _AdminFakeAuth(),
    storageService: _MemStorage(),
  );
  await auth.login(email: 'admin@atelier.com', password: 'password123');

  final gallery = GalleryProvider(apiService: api);
  await gallery.loadInitialData();

  final favorites = FavoritesProvider(apiService: api);
  await favorites.loadFavorites(knownArtworks: gallery.artworks);

  final reviews = ReviewProvider(apiService: api);

  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ChangeNotifierProvider<GalleryProvider>.value(value: gallery),
      ChangeNotifierProvider<FavoritesProvider>.value(value: favorites),
      ChangeNotifierProvider<ReviewProvider>.value(value: reviews),
    ],
    child: MaterialApp(home: screen),
  );
}

void main() {
  const Map<String, Size> viewports = {
    'Küçük Telefon (320x568)': Size(320, 568),
    'Standart Telefon (390x844)': Size(390, 844),
    'Tablet (900x1024)': Size(900, 1024),
  };

  group('Responsive Ekran Boyutu ve UI Cila Testleri', () {
    for (final viewportEntry in viewports.entries) {
      testWidgets(
        'Tüm ana ekranlar ${viewportEntry.key} boyutunda taşma (overflow) olmadan render olmalıdır',
        (tester) async {
          tester.view.physicalSize = viewportEntry.value;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final api = _ResponsiveFakeApi();
          final screens = <Widget>[
            const GalleryHomeScreen(),
            ArtworkDetailScreen(initialArtwork: api.artworks.first),
            const FavoritesScreen(),
            const AdminDashboardScreen(),
            const ArtworkFormScreen(),
            ArtworkFormScreen(initialArtwork: api.artworks.first),
            const LoginScreen(),
            const RegisterScreen(),
          ];

          for (final screen in screens) {
            final app = await _buildResponsiveHost(screen: screen, api: api);
            await tester.pumpWidget(app);
            await tester.pump();
            expect(tester.takeException(), isNull);
          }
        },
      );
    }

    testWidgets(
      'GalleryHomeScreen tablet genişliğinde (900px) 4 sütunlu grid kullanmalıdır',
      (tester) async {
        tester.view.physicalSize = const Size(920, 1024);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final api = _ResponsiveFakeApi();
        final app = await _buildResponsiveHost(
          screen: const GalleryHomeScreen(),
          api: api,
        );
        await tester.pumpWidget(app);
        await tester.pump();

        final gridView = tester.widget<GridView>(find.byType(GridView));
        final delegate =
            gridView.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
        expect(delegate.crossAxisCount, equals(4));
      },
    );

    testWidgets(
      'AppSnackBar başarı ve hata bildirimlerini yüzen (floating) SnackBar olarak göstermelidir',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    ElevatedButton(
                      onPressed: () =>
                          AppSnackBar.showSuccess(context, 'İşlem başarılı'),
                      child: const Text('Success'),
                    ),
                    ElevatedButton(
                      onPressed: () =>
                          AppSnackBar.showError(context, 'Bağlantı hatası'),
                      child: const Text('Error'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Success'));
        await tester.pump();
        expect(find.text('İşlem başarılı'), findsOneWidget);
        expect(find.byIcon(Icons.check_circle_outline_rounded), findsOneWidget);

        await tester.tap(find.text('Error'));
        await tester.pump();
        expect(find.text('Bağlantı hatası'), findsOneWidget);
        expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
      },
    );

    testWidgets(
      'DeleteArtworkDialog dar ekranda (320px) taşma olmadan açılıp kapanmalıdır',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final api = _ResponsiveFakeApi();
        bool? dialogResult;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () async {
                    dialogResult = await showDeleteArtworkDialog(
                      context,
                      api.artworks.first,
                    );
                  },
                  child: const Text('Silme Diyaloğu Aç'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Silme Diyaloğu Aç'));
        await tester.pumpAndSettle();
        expect(find.text('Eseri Silmeyi Onayla'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Vazgeç'));
        await tester.pumpAndSettle();
        expect(dialogResult, isFalse);
      },
    );
  });
}
