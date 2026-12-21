import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'providers/favorites_provider.dart';
import 'providers/gallery_provider.dart';
import 'providers/review_provider.dart';
import 'screens/admin_dashboard_screen.dart';
import 'screens/artwork_detail_screen.dart';
import 'screens/favorites_screen.dart';
import 'screens/gallery_home_screen.dart';
import 'screens/login_screen.dart';
import 'widgets/app_snackbar.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MichelangelosAtelierApp());
}

class MichelangelosAtelierApp extends StatelessWidget {
  const MichelangelosAtelierApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()..tryAutoLogin()),
        ChangeNotifierProvider(create: (_) => GalleryProvider()..loadInitialData()),
        ChangeNotifierProvider(create: (_) => ReviewProvider()),
        ChangeNotifierProxyProvider<AuthProvider, FavoritesProvider>(
          create: (_) => FavoritesProvider(),
          update: (_, auth, favoritesProvider) {
            final provider = favoritesProvider ?? FavoritesProvider();
            provider.syncAuthState(
              isLoggedIn: auth.isLoggedIn,
              userId: auth.currentUser?.id,
            );
            return provider;
          },
        ),
      ],
      child: MaterialApp(
        title: "Michelangelo's Atelier",
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF8D6E63)),
          scaffoldBackgroundColor: const Color(0xFFFBF8F5),
          useMaterial3: true,
          appBarTheme: const AppBarTheme(
            centerTitle: true,
            backgroundColor: Color(0xFF5D4037),
            foregroundColor: Colors.white,
            elevation: 0,
          ),
          snackBarTheme: SnackBarThemeData(
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        initialRoute: '/',
        routes: {
          '/': (context) => const MainNavigationScreen(),
          '/artwork-detail': (context) => const ArtworkDetailScreen(),
          '/register': (context) => const RegisterScreen(),
          '/admin-dashboard': (context) => const AdminDashboardScreen(),
          '/artwork-form': (context) => const ArtworkFormScreen(),
        },
      ),
    );
  }
}

// 2. & 3. Hafta: Temel Navigasyon İskeleti ve Auth Durumu Entegrasyonu
class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final isLoggedIn = authProvider.isLoggedIn;
    final isAdmin = authProvider.isAdmin;

    final List<Widget> screens = [
      const GalleryHomeScreen(),
      const FavoritesScreen(),
      if (isAdmin) const AdminDashboardScreen(),
      isLoggedIn
          ? _UserProfileView(onLogout: () => setState(() => _selectedIndex = 0))
          : LoginScreen(onLoginSuccess: () => setState(() => _selectedIndex = 0)),
    ];

    final List<BottomNavigationBarItem> navItems = [
      const BottomNavigationBarItem(icon: Icon(Icons.museum), label: 'Galeri'),
      const BottomNavigationBarItem(icon: Icon(Icons.favorite), label: 'Atölyem'),
      if (isAdmin)
        const BottomNavigationBarItem(
          icon: Icon(Icons.admin_panel_settings),
          label: 'Yönetim',
        ),
      BottomNavigationBarItem(
        icon: Icon(isLoggedIn ? Icons.account_circle : Icons.person),
        label: isLoggedIn ? 'Profil' : 'Giriş',
      ),
    ];

    final int safeIndex =
        _selectedIndex >= screens.length ? 0 : _selectedIndex;

    return Scaffold(
      body: screens[safeIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: safeIndex,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF5D4037),
        onTap: (index) => setState(() => _selectedIndex = index),
        items: navItems,
      ),
    );
  }
}

// Giriş Yapmış Kullanıcı Profil Kartı & Çıkış Yap Arayüzü
class _UserProfileView extends StatelessWidget {
  final VoidCallback onLogout;
  const _UserProfileView({required this.onLogout});

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;

    return Scaffold(
      appBar: AppBar(title: const Text('Kullanıcı Profili')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 44,
                  backgroundColor: const Color(0xFF5D4037),
                  child: Text(
                    user != null && user.fullName.isNotEmpty
                        ? user.fullName[0].toUpperCase()
                        : 'U',
                    style: const TextStyle(
                      fontSize: 36,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  user?.fullName ?? 'Kullanıcı',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  user?.email ?? '',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: Colors.grey[600]),
                ),
                const SizedBox(height: 12),
                Chip(
                  label: Text(
                    user?.role == 'admin' ? 'Yönetici (Admin)' : 'Sanatsever (Kullanıcı)',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                  backgroundColor:
                      user?.role == 'admin' ? Colors.deepOrange : const Color(0xFF8D6E63),
                ),
                if (authProvider.isAdmin) ...[
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF5D4037),
                      side: const BorderSide(color: Color(0xFF5D4037)),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                    ),
                    icon: const Icon(Icons.admin_panel_settings_outlined),
                    label: const Text('Yönetim Paneline Git'),
                    onPressed: () => Navigator.pushNamed(context, '/admin-dashboard'),
                  ),
                ],
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red[700],
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                  icon: const Icon(Icons.logout),
                  label: const Text('Oturumu Kapat'),
                  onPressed: () async {
                    final favoritesProvider = Provider.of<FavoritesProvider>(
                      context,
                      listen: false,
                    );
                    await authProvider.logout();
                    favoritesProvider.clear();
                    if (context.mounted) {
                      AppSnackBar.showInfo(context, 'Başarıyla çıkış yapıldı.');
                      onLogout();
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
