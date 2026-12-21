import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/artwork_model.dart';
import '../models/category_model.dart';
import '../providers/auth_provider.dart';
import '../providers/favorites_provider.dart';
import '../providers/gallery_provider.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  final TextEditingController _filterController = TextEditingController();
  String _filterQuery = '';

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  AuthProvider? _safeReadAuth(BuildContext context) {
    try {
      return Provider.of<AuthProvider>(context);
    } catch (_) {
      return null;
    }
  }

  FavoritesProvider? _safeReadFavorites(BuildContext context, {bool listen = true}) {
    try {
      return Provider.of<FavoritesProvider>(context, listen: listen);
    } catch (_) {
      return null;
    }
  }

  GalleryProvider? _safeReadGallery(BuildContext context) {
    try {
      return Provider.of<GalleryProvider>(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  String? _resolveCategoryName(BuildContext context, int categoryId) {
    final gallery = _safeReadGallery(context);
    if (gallery == null) return null;
    for (final CategoryModel category in gallery.categories) {
      if (category.id == categoryId) {
        return category.name;
      }
    }
    return null;
  }

  List<ArtworkModel> _applyLocalFilter(List<ArtworkModel> items) {
    final q = _filterQuery.trim().toLowerCase();
    if (q.isEmpty) return items;
    return items.where((artwork) {
      return artwork.title.toLowerCase().contains(q) ||
          artwork.artist.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _refreshFavorites(BuildContext context) async {
    final favoritesProvider = _safeReadFavorites(context, listen: false);
    final gallery = _safeReadGallery(context);
    await favoritesProvider?.loadFavorites(
      knownArtworks: gallery?.artworks ?? const <ArtworkModel>[],
    );
  }

  Future<void> _removeArtworkWithUndo(
    BuildContext context,
    FavoritesProvider favoritesProvider,
    ArtworkModel artwork,
  ) async {
    final removedIndex =
        favoritesProvider.favorites.indexWhere((item) => item.id == artwork.id);
    if (removedIndex < 0) return;

    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();

    try {
      await favoritesProvider.removeArtwork(artwork);
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF3E2723),
          content: Text('"${artwork.title}" atölyenizden çıkarıldı.'),
          action: SnackBarAction(
            label: 'Geri Al',
            textColor: const Color(0xFFFFE082),
            onPressed: () async {
              try {
                await favoritesProvider.restoreArtwork(removedIndex, artwork);
              } catch (e) {
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(e.toString().replaceFirst('Exception: ', '')),
                    backgroundColor: Colors.red[700],
                  ),
                );
              }
            },
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red[700],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = _safeReadAuth(context);
    final isLoggedIn = authProvider?.isLoggedIn ?? false;
    final userName = authProvider?.currentUser?.fullName;
    final favoritesProvider = _safeReadFavorites(context);
    final favorites = favoritesProvider?.favorites ?? const <ArtworkModel>[];
    final isLoading = favoritesProvider?.isLoading ?? false;
    final errorMessage = favoritesProvider?.errorMessage;
    final filteredFavorites = _applyLocalFilter(favorites);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Atölyem'),
        actions: [
          if (isLoggedIn)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Yenile',
              onPressed: isLoading ? null : () => _refreshFavorites(context),
            ),
        ],
      ),
      body: !isLoggedIn
          ? const _GuestAtelierPrompt()
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: Column(
              children: [
                _AtelierHeaderBanner(
                  userName: userName,
                  totalCount: favorites.length,
                ),
                if (favorites.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: TextField(
                      controller: _filterController,
                      onChanged: (val) => setState(() => _filterQuery = val),
                      decoration: InputDecoration(
                        hintText: 'Atölyemde eser veya sanatçı ara...',
                        prefixIcon: const Icon(
                          Icons.search,
                          color: Color(0xFF5D4037),
                        ),
                        suffixIcon: _filterQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  _filterController.clear();
                                  setState(() => _filterQuery = '');
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 0,
                          horizontal: 16,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFFD7CCC8)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFF5D4037),
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (filteredFavorites.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 2, 18, 4),
                    child: Row(
                      children: [
                        Icon(
                          Icons.swipe_left_rounded,
                          size: 15,
                          color: Colors.grey[600],
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Koleksiyondan çıkarmak için sola kaydırın',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontStyle: FontStyle.italic,
                              color: Colors.grey[650],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: isLoading && favorites.isEmpty
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFF5D4037),
                          ),
                        )
                      : errorMessage != null && favorites.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24.0),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.error_outline,
                                      size: 48,
                                      color: Colors.red,
                                    ),
                                    const SizedBox(height: 14),
                                    Text(
                                      errorMessage,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(fontSize: 15),
                                    ),
                                    const SizedBox(height: 16),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF5D4037),
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: () => _refreshFavorites(context),
                                      icon: const Icon(Icons.refresh, size: 18),
                                      label: const Text('Tekrar Dene'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : RefreshIndicator(
                              color: const Color(0xFF5D4037),
                              onRefresh: () => _refreshFavorites(context),
                              child: favorites.isEmpty
                                  ? ListView(
                                      physics: const AlwaysScrollableScrollPhysics(),
                                      children: const [
                                        SizedBox(height: 60),
                                        _EmptyAtelierState(),
                                      ],
                                    )
                                  : filteredFavorites.isEmpty
                                      ? ListView(
                                          physics: const AlwaysScrollableScrollPhysics(),
                                          children: [
                                            const SizedBox(height: 80),
                                            Center(
                                              child: Padding(
                                                padding: const EdgeInsets.all(24.0),
                                                child: Text(
                                                  'Aramanızla eşleşen favori eser bulunamadı.',
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    fontSize: 15,
                                                    color: Colors.grey[600],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        )
                                      : ListView.separated(
                                          physics: const AlwaysScrollableScrollPhysics(),
                                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                                          itemCount: filteredFavorites.length,
                                          separatorBuilder: (_, _) =>
                                              const SizedBox(height: 12),
                                          itemBuilder: (context, index) {
                                            final artwork = filteredFavorites[index];
                                            final categoryName = _resolveCategoryName(
                                              context,
                                              artwork.categoryId,
                                            );
                                            return Dismissible(
                                              key: ValueKey<String>(
                                                'favorite-artwork-${artwork.id}',
                                              ),
                                              direction: DismissDirection.endToStart,
                                              onDismissed: (_) {
                                                if (favoritesProvider != null) {
                                                  _removeArtworkWithUndo(
                                                    context,
                                                    favoritesProvider,
                                                    artwork,
                                                  );
                                                }
                                              },
                                              background: Container(
                                                alignment: Alignment.centerRight,
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 22,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: Colors.red[700],
                                                  borderRadius: BorderRadius.circular(14),
                                                ),
                                                child: const Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Text(
                                                      'Atölyeden Çıkar',
                                                      style: TextStyle(
                                                        color: Colors.white,
                                                        fontWeight: FontWeight.bold,
                                                        fontSize: 13.5,
                                                      ),
                                                    ),
                                                    SizedBox(width: 8),
                                                    Icon(
                                                      Icons.delete_sweep_rounded,
                                                      color: Colors.white,
                                                      size: 26,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              child: _FavoriteArtworkCard(
                                                artwork: artwork,
                                                categoryName: categoryName,
                                                onRemoveTap: favoritesProvider == null
                                                    ? null
                                                    : () => _removeArtworkWithUndo(
                                                          context,
                                                          favoritesProvider,
                                                          artwork,
                                                        ),
                                              ),
                                            );
                                          },
                                        ),
                            ),
                ),
              ],
            ),
              ),
            ),
    );
  }
}

class _AtelierHeaderBanner extends StatelessWidget {
  final String? userName;
  final int totalCount;

  const _AtelierHeaderBanner({
    required this.userName,
    required this.totalCount,
  });

  @override
  Widget build(BuildContext context) {
    final subtitle = (userName != null && userName!.trim().isNotEmpty)
        ? '${userName!.trim()} • Kişisel Koleksiyon'
        : 'Kişisel Sanat Koleksiyonum';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF5D4037), Color(0xFF795548)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3E2723).withValues(alpha: 0.16),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.collections_bookmark_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Atölyem Koleksiyonu',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$totalCount Eser',
              style: const TextStyle(
                color: Color(0xFF3E2723),
                fontWeight: FontWeight.bold,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GuestAtelierPrompt extends StatelessWidget {
  const _GuestAtelierPrompt();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28.0),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE5DDD8)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF3E2723).withValues(alpha: 0.06),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircleAvatar(
                radius: 34,
                backgroundColor: Color(0xFFF5EFEA),
                child: Icon(
                  Icons.lock_person_rounded,
                  size: 34,
                  color: Color(0xFF5D4037),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Kişisel Atölyenizi Oluşturun',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF3E2723),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Beğendiğiniz sanat eserlerini favorilerinize kaydetmek ve kişisel koleksiyonunuzu yönetmek için lütfen Giriş sekmesinden oturum açın.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.55,
                  color: Colors.grey[700],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyAtelierState extends StatelessWidget {
  const _EmptyAtelierState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: const Color(0xFFF5EFEA),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFD7CCC8)),
              ),
              child: const Icon(
                Icons.favorite_border_rounded,
                size: 46,
                color: Color(0xFF8D6E63),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Atölyenizde henüz favori eser yok',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF3E2723),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Galeri veya eser detay ekranındaki kalp ikonuna dokunarak beğendiğiniz başyapıtları koleksiyonunuza ekleyebilirsiniz.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.55,
                color: Colors.grey[650],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FavoriteArtworkCard extends StatelessWidget {
  final ArtworkModel artwork;
  final String? categoryName;
  final VoidCallback? onRemoveTap;

  const _FavoriteArtworkCard({
    required this.artwork,
    this.categoryName,
    this.onRemoveTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      margin: EdgeInsets.zero,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE5DDD8)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.pushNamed(
            context,
            '/artwork-detail',
            arguments: artwork,
          );
        },
        child: SizedBox(
          height: 114,
          child: Row(
            children: [
              SizedBox(
                width: 100,
                height: double.infinity,
                child: Hero(
                  tag: 'artwork-image-${artwork.id}',
                  child: CachedNetworkImage(
                    imageUrl: artwork.imageUrl,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(
                      color: const Color(0xFFEDE7E3),
                      child: const Center(
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF5D4037),
                        ),
                      ),
                    ),
                    errorWidget: (context, url, error) => Container(
                      color: Colors.grey[300],
                      child: const Icon(Icons.broken_image, color: Colors.grey),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  artwork.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF3E2723),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  artwork.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey[700],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (onRemoveTap != null)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 30,
                                minHeight: 30,
                              ),
                              tooltip: 'Atölyeden Çıkar',
                              onPressed: onRemoveTap,
                              icon: const Icon(
                                Icons.favorite_rounded,
                                size: 20,
                                color: Color(0xFFC62828),
                              ),
                            ),
                        ],
                      ),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD7CCC8),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${artwork.year}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF3E2723),
                              ),
                            ),
                          ),
                          if (categoryName != null) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF5EFEA),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: const Color(0xFFD7CCC8)),
                                  ),
                                  child: Text(
                                    categoryName!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF5D4037),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ] else
                            const Spacer(),
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 14,
                            color: Color(0xFF8D6E63),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
