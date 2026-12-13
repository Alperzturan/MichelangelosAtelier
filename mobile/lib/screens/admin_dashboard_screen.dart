import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/artwork_model.dart';
import '../models/category_model.dart';
import '../providers/auth_provider.dart';
import '../providers/favorites_provider.dart';
import '../providers/gallery_provider.dart';
export 'artwork_form_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  int? _selectedCategoryId;
  final Set<int> _deletingIds = <int>{};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  AuthProvider? _safeReadAuth(BuildContext context) {
    try {
      return Provider.of<AuthProvider>(context);
    } catch (_) {
      return null;
    }
  }

  GalleryProvider? _safeReadGallery(BuildContext context, {bool listen = true}) {
    try {
      return Provider.of<GalleryProvider>(context, listen: listen);
    } catch (_) {
      return null;
    }
  }

  FavoritesProvider? _safeReadFavorites(BuildContext context) {
    try {
      return Provider.of<FavoritesProvider>(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  String? _resolveCategoryName(List<CategoryModel> categories, int categoryId) {
    for (final category in categories) {
      if (category.id == categoryId) return category.name;
    }
    return null;
  }

  List<ArtworkModel> _filterArtworks(List<ArtworkModel> allArtworks) {
    final q = _searchQuery.trim().toLowerCase();
    return allArtworks.where((artwork) {
      final matchesCategory =
          _selectedCategoryId == null || artwork.categoryId == _selectedCategoryId;
      final matchesQuery = q.isEmpty ||
          artwork.title.toLowerCase().contains(q) ||
          artwork.artist.toLowerCase().contains(q);
      return matchesCategory && matchesQuery;
    }).toList();
  }

  Future<void> _openArtworkForm(BuildContext context, {ArtworkModel? artwork}) async {
    final result = await Navigator.pushNamed(
      context,
      '/artwork-form',
      arguments: artwork,
    );

    if (!context.mounted) return;
    if (result is ArtworkModel) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            artwork == null
                ? '"${result.title}" galeriye eklendi.'
                : '"${result.title}" başarıyla güncellendi.',
          ),
          backgroundColor: const Color(0xFF5D4037),
        ),
      );
    }
  }

  Future<void> _onDeletePressed(BuildContext context, ArtworkModel artwork) async {
    if (_deletingIds.contains(artwork.id)) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eseri Sil'),
        content: Text(
          '"${artwork.title}" eserini galeriden kalıcı olarak silmek istediğinize emin misiniz?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red[700],
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    final gallery = _safeReadGallery(context, listen: false);
    if (gallery == null) return;

    setState(() => _deletingIds.add(artwork.id));
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();

    try {
      await gallery.deleteArtwork(artwork.id);
      if (context.mounted) {
        _safeReadFavorites(context)?.syncArtworkDeleted(artwork.id);
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text('"${artwork.title}" galeriden silindi.'),
          backgroundColor: const Color(0xFF5D4037),
        ),
      );
    } catch (e) {
      final cleaned = e.toString().replaceFirst('Exception: ', '').trim();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            cleaned.isNotEmpty ? cleaned : 'Eser silinemedi.',
          ),
          backgroundColor: Colors.red[700],
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _deletingIds.remove(artwork.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = _safeReadAuth(context);
    final isLoggedIn = authProvider?.isLoggedIn ?? false;
    final isAdmin = authProvider?.isAdmin ?? false;
    final gallery = _safeReadGallery(context);
    final artworks = gallery?.artworks ?? const <ArtworkModel>[];
    final categories = gallery?.categories ?? const <CategoryModel>[];
    final isLoading = gallery?.isLoading ?? false;
    final filteredArtworks = _filterArtworks(artworks);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Yönetici Paneli'),
        actions: [
          if (isLoggedIn && isAdmin)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Envanteri Yenile',
              onPressed: isLoading ? null : () => gallery?.refresh(),
            ),
        ],
      ),
      floatingActionButton: (isLoggedIn && isAdmin)
          ? FloatingActionButton.extended(
              backgroundColor: const Color(0xFF5D4037),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_photo_alternate_rounded),
              label: const Text(
                'Yeni Eser',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              onPressed: () => _openArtworkForm(context),
            )
          : null,
      body: (!isLoggedIn || !isAdmin)
          ? _AdminAccessDeniedView(isLoggedIn: isLoggedIn)
          : Column(
              children: [
                _AdminSummaryHeader(
                  adminName: authProvider?.currentUser?.fullName ?? 'Yönetici',
                  artworkCount: artworks.length,
                  categoryCount: categories.length,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _searchQuery = value),
                    decoration: InputDecoration(
                      hintText: 'Envanterde eser veya sanatçı ara...',
                      prefixIcon: const Icon(
                        Icons.search,
                        color: Color(0xFF5D4037),
                      ),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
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
                if (categories.isNotEmpty)
                  SizedBox(
                    height: 46,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: categories.length + 1,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          final selected = _selectedCategoryId == null;
                          return ChoiceChip(
                            label: const Text('Tümü'),
                            selected: selected,
                            selectedColor: const Color(0xFF5D4037),
                            labelStyle: TextStyle(
                              color: selected ? Colors.white : Colors.black87,
                              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                              fontSize: 12.5,
                            ),
                            onSelected: (_) => setState(() => _selectedCategoryId = null),
                          );
                        }
                        final cat = categories[index - 1];
                        final selected = _selectedCategoryId == cat.id;
                        return ChoiceChip(
                          label: Text(cat.name),
                          selected: selected,
                          selectedColor: const Color(0xFF5D4037),
                          labelStyle: TextStyle(
                            color: selected ? Colors.white : Colors.black87,
                            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                            fontSize: 12.5,
                          ),
                          onSelected: (_) => setState(() {
                            _selectedCategoryId = selected ? null : cat.id;
                          }),
                        );
                      },
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 4),
                  child: Row(
                    children: [
                      Text(
                        '${filteredArtworks.length} Eser Görüntüleniyor',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontStyle: FontStyle.italic,
                          color: Colors.grey[700],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: isLoading && artworks.isEmpty
                      ? const Center(
                          child: CircularProgressIndicator(color: Color(0xFF5D4037)),
                        )
                      : RefreshIndicator(
                          color: const Color(0xFF5D4037),
                          onRefresh: () async => gallery?.refresh(),
                          child: filteredArtworks.isEmpty
                              ? ListView(
                                  physics: const AlwaysScrollableScrollPhysics(),
                                  children: [
                                    const SizedBox(height: 80),
                                    Center(
                                      child: Padding(
                                        padding: const EdgeInsets.all(24.0),
                                        child: Text(
                                          'Kriterlere uygun sanat eseri bulunamadı.',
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
                                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                                  itemCount: filteredArtworks.length,
                                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                                  itemBuilder: (context, index) {
                                    final artwork = filteredArtworks[index];
                                    return _AdminArtworkCard(
                                      artwork: artwork,
                                      categoryName: _resolveCategoryName(
                                        categories,
                                        artwork.categoryId,
                                      ),
                                      isDeleting: _deletingIds.contains(artwork.id),
                                      onEdit: () => _openArtworkForm(
                                        context,
                                        artwork: artwork,
                                      ),
                                      onDelete: () => _onDeletePressed(context, artwork),
                                    );
                                  },
                                ),
                        ),
                ),
              ],
            ),
    );
  }
}

class _AdminAccessDeniedView extends StatelessWidget {
  final bool isLoggedIn;

  const _AdminAccessDeniedView({required this.isLoggedIn});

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
                  Icons.admin_panel_settings_outlined,
                  size: 36,
                  color: Color(0xFF5D4037),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isLoggedIn ? 'Yönetici Yetkisi Gerekli' : 'Yönetici Girişi Gerekli',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF3E2723),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                isLoggedIn
                    ? 'Bu alan yalnızca yönetici (admin) rolüne sahip hesaplar içindir. Galeri envanterini düzenlemek için yönetici hesabıyla giriş yapın.'
                    : 'Galeriye yeni sanat eseri eklemek veya mevcut eserleri düzenlemek için Giriş sekmesinden yönetici hesabınızla oturum açın.',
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

class _AdminSummaryHeader extends StatelessWidget {
  final String adminName;
  final int artworkCount;
  final int categoryCount;

  const _AdminSummaryHeader({
    required this.adminName,
    required this.artworkCount,
    required this.categoryCount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF3E2723), Color(0xFF5D4037)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3E2723).withValues(alpha: 0.18),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified_user_rounded, color: Color(0xFFFFE082), size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Küratör: $adminName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatPill(
                  icon: Icons.museum_outlined,
                  label: 'Toplam Eser',
                  value: '$artworkCount',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatPill(
                  icon: Icons.category_outlined,
                  label: 'Sanat Akımı',
                  value: '$categoryCount',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _StatPill({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFFFFE082), size: 20),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                label,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AdminArtworkCard extends StatelessWidget {
  final ArtworkModel artwork;
  final String? categoryName;
  final bool isDeleting;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _AdminArtworkCard({
    required this.artwork,
    required this.categoryName,
    this.isDeleting = false,
    required this.onEdit,
    required this.onDelete,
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
        onTap: isDeleting ? null : onEdit,
        child: SizedBox(
          height: 104,
          child: Row(
            children: [
              SizedBox(
                width: 88,
                height: double.infinity,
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
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            artwork.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF3E2723),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            artwork.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: Colors.grey[700]),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD7CCC8),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${artwork.year}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF3E2723),
                              ),
                            ),
                          ),
                          if (categoryName != null) ...[
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                categoryName!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF5D4037),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Düzenle',
                    icon: const Icon(Icons.edit_outlined, color: Color(0xFF5D4037)),
                    onPressed: isDeleting ? null : onEdit,
                  ),
                  isDeleting
                      ? const Padding(
                          padding: EdgeInsets.all(10.0),
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF5D4037),
                            ),
                          ),
                        )
                      : IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Sil',
                          icon: Icon(Icons.delete_outline_rounded, color: Colors.red[700]),
                          onPressed: onDelete,
                        ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
