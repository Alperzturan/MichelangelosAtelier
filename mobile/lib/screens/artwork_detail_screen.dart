import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/artwork_model.dart';
import '../models/category_model.dart';
import '../models/review_model.dart';
import '../providers/auth_provider.dart';
import '../providers/favorites_provider.dart';
import '../providers/gallery_provider.dart';
import '../providers/review_provider.dart';
import '../widgets/delete_artwork_dialog.dart';

class ArtworkDetailScreen extends StatefulWidget {
  final ArtworkModel? initialArtwork;

  const ArtworkDetailScreen({super.key, this.initialArtwork});

  @override
  State<ArtworkDetailScreen> createState() => _ArtworkDetailScreenState();
}

class _ArtworkDetailScreenState extends State<ArtworkDetailScreen> {
  final GlobalKey<FormState> _reviewFormKey = GlobalKey<FormState>();
  final TextEditingController _commentController = TextEditingController();

  int _selectedRating = 0;
  String? _ratingError;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final routeArtwork = ModalRoute.of(context)?.settings.arguments as ArtworkModel?;
      final artwork = widget.initialArtwork ?? routeArtwork;
      if (artwork != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _safeReadReviews(context, listen: false)?.loadArtworkAndReviews(
            artwork.id,
            fallbackArtwork: artwork,
          );
        });
      }
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  AuthProvider? _safeReadAuth(BuildContext context) {
    try {
      return Provider.of<AuthProvider>(context);
    } catch (_) {
      return null;
    }
  }

  ReviewProvider? _safeReadReviews(BuildContext context, {bool listen = true}) {
    try {
      return Provider.of<ReviewProvider>(context, listen: listen);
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

  Future<void> _handleSubmitReview(
    ArtworkModel artwork,
    ReviewProvider? reviewProvider,
  ) async {
    final isFormValid = _reviewFormKey.currentState?.validate() ?? false;
    if (_selectedRating == 0) {
      setState(() {
        _ratingError = 'Lütfen 1 ile 5 arasında bir yıldız puanı seçin.';
      });
      return;
    }

    if (!isFormValid || reviewProvider == null) return;

    final success = await reviewProvider.submitReview(
      artworkId: artwork.id,
      rating: _selectedRating,
      comment: _commentController.text.trim(),
    );

    if (!mounted) return;

    if (success) {
      setState(() {
        _selectedRating = 0;
        _ratingError = null;
        _commentController.clear();
      });
      FocusScope.of(context).unfocus();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Değerlendirmeniz kaydedildi.'),
          backgroundColor: Color(0xFF5D4037),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            reviewProvider.submitError ?? 'Değerlendirme gönderilemedi.',
          ),
          backgroundColor: Colors.red[700],
        ),
      );
    }
  }

  String? _resolveCategoryName(BuildContext context, int categoryId) {
    try {
      final gallery = Provider.of<GalleryProvider>(context, listen: false);
      for (final CategoryModel category in gallery.categories) {
        if (category.id == categoryId) {
          return category.name;
        }
      }
    } catch (_) {
      // Provider ağacı dışında test edilirse güvenli şekilde null döner
    }
    return null;
  }

  void _openFullScreenImage(BuildContext context, ArtworkModel artwork) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (dialogContext) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Text(
              artwork.title,
              style: const TextStyle(fontSize: 16),
            ),
          ),
          body: Center(
            child: InteractiveViewer(
              minScale: 1.0,
              maxScale: 4.0,
              child: Hero(
                tag: 'artwork-image-${artwork.id}',
                child: CachedNetworkImage(
                  imageUrl: artwork.imageUrl,
                  fit: BoxFit.contain,
                  errorWidget: (context, url, error) => const Icon(
                    Icons.broken_image,
                    size: 72,
                    color: Colors.white54,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final routeArtwork = ModalRoute.of(context)?.settings.arguments as ArtworkModel?;
    final initialArtwork = widget.initialArtwork ?? routeArtwork;

    if (initialArtwork == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Eser Detayı')),
        body: const Center(
          child: Text('Görüntülenecek eser bilgisi bulunamadı.'),
        ),
      );
    }

    final reviewProvider = _safeReadReviews(context);
    final isSameArtwork = reviewProvider?.currentArtworkId == initialArtwork.id;
    final artwork = (isSameArtwork && reviewProvider?.artworkDetail != null)
        ? reviewProvider!.artworkDetail!
        : initialArtwork;
    final reviews = isSameArtwork ? reviewProvider!.reviews : const <ReviewModel>[];
    final averageRating = isSameArtwork ? reviewProvider!.averageRating : 0.0;
    final isLoadingReviews = isSameArtwork && (reviewProvider?.isLoading ?? false);
    final reviewsError = isSameArtwork ? reviewProvider?.errorMessage : null;
    final isSubmitting = reviewProvider?.isSubmitting ?? false;

    final categoryName = _resolveCategoryName(context, artwork.categoryId);
    final authProvider = _safeReadAuth(context);
    final isLoggedIn = authProvider?.isLoggedIn ?? false;
    final isAdmin = authProvider?.isAdmin ?? false;
    final favoritesProvider = _safeReadFavorites(context);
    final isFav = favoritesProvider?.isFavorite(artwork.id) ?? false;

    final double expandedHeaderHeight =
        MediaQuery.of(context).size.height < 620 ? 230.0 : 360.0;

    return Scaffold(
      body: RefreshIndicator(
        color: const Color(0xFF5D4037),
        onRefresh: () async {
          await reviewProvider?.loadArtworkAndReviews(
            artwork.id,
            fallbackArtwork: artwork,
          );
        },
        child: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: expandedHeaderHeight,
            pinned: true,
            stretch: true,
            backgroundColor: const Color(0xFF5D4037),
            foregroundColor: Colors.white,
            title: Text(
              artwork.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              if (isAdmin) ...[
                IconButton(
                  tooltip: 'Eseri Düzenle',
                  icon: const Icon(Icons.edit_outlined, color: Colors.white),
                  onPressed: () async {
                    final result = await Navigator.pushNamed(
                      context,
                      '/artwork-form',
                      arguments: artwork,
                    );
                    if (!context.mounted) return;
                    if (result is ArtworkModel) {
                      await reviewProvider?.loadArtworkAndReviews(
                        result.id,
                        fallbackArtwork: result,
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('"${result.title}" başarıyla güncellendi.'),
                          backgroundColor: const Color(0xFF5D4037),
                        ),
                      );
                    }
                  },
                ),
                IconButton(
                  tooltip: 'Eseri Sil',
                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                  onPressed: () async {
                    final confirmed = await showDeleteArtworkDialog(context, artwork);
                    if (!confirmed || !context.mounted) return;

                    GalleryProvider? gallery;
                    try {
                      gallery = Provider.of<GalleryProvider>(context, listen: false);
                    } catch (_) {}
                    if (gallery == null) return;

                    final messenger = ScaffoldMessenger.of(context);
                    try {
                      await gallery.deleteArtwork(artwork.id);
                      if (context.mounted) {
                        favoritesProvider?.syncArtworkDeleted(artwork.id);
                        Navigator.pop(context, true);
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
                    }
                  },
                ),
              ],
              IconButton(
                tooltip: isFav ? 'Atölyeden Çıkar' : 'Atölyeme Ekle',
                icon: Icon(
                  isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  color: isFav ? const Color(0xFFFF5252) : Colors.white,
                ),
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  messenger.hideCurrentSnackBar();
                  if (!isLoggedIn) {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Favorilere eklemek için lütfen Giriş sekmesinden oturum açın.',
                        ),
                        backgroundColor: Color(0xFF5D4037),
                      ),
                    );
                    return;
                  }
                  if (favoritesProvider == null) return;
                  try {
                    final added = await favoritesProvider.toggleFavorite(artwork);
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          added
                              ? '"${artwork.title}" Atölyem koleksiyonuna eklendi.'
                              : '"${artwork.title}" Atölyem koleksiyonundan çıkarıldı.',
                        ),
                        backgroundColor: const Color(0xFF5D4037),
                        duration: const Duration(seconds: 2),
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
                },
              ),
            ],
            flexibleSpace: LayoutBuilder(
              builder: (context, constraints) {
                final topPadding = MediaQuery.of(context).padding.top;
                final minHeight = kToolbarHeight + topPadding;
                final maxHeight = expandedHeaderHeight;
                final expandRatio = ((constraints.maxHeight - minHeight) /
                        (maxHeight - minHeight))
                    .clamp(0.0, 1.0);
                final collapsedOverlayAlpha = 0.55 * (1.0 - expandRatio);

                return GestureDetector(
                  onTap: expandRatio > 0.25
                      ? () => _openFullScreenImage(context, artwork)
                      : null,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Hero(
                        tag: 'artwork-image-${artwork.id}',
                        child: CachedNetworkImage(
                          imageUrl: artwork.imageUrl,
                          fit: BoxFit.cover,
                          alignment: Alignment.center,
                          placeholder: (context, url) => Container(
                            color: const Color(0xFFEDE7E3),
                            child: const Center(
                              child: CircularProgressIndicator(color: Color(0xFF5D4037)),
                            ),
                          ),
                          errorWidget: (context, url, error) => Container(
                            color: Colors.grey[300],
                            child: const Icon(Icons.broken_image, size: 64, color: Colors.grey),
                          ),
                        ),
                      ),
                      // Genişken üst/alt okunabilirlik gradyanı, daraldıkça başlık arkası koyulaştırma
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.45),
                              Colors.black.withValues(alpha: collapsedOverlayAlpha),
                              Colors.black.withValues(alpha: collapsedOverlayAlpha),
                              Colors.black.withValues(alpha: 0.55),
                            ],
                            stops: const [0.0, 0.28, 0.72, 1.0],
                          ),
                        ),
                      ),
                      if (expandRatio > 0.15)
                        Positioned(
                          right: 14,
                          bottom: 14,
                          child: Opacity(
                            opacity: expandRatio,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.zoom_in, size: 16, color: Colors.white),
                                  SizedBox(width: 4),
                                  Text(
                                    'Yakınlaştır',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),

          // Eser Temel Bilgileri
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (categoryName != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF5D4037),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.auto_awesome, size: 14, color: Colors.white),
                              const SizedBox(width: 6),
                              Text(
                                categoryName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD7CCC8),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.history_edu, size: 15, color: Color(0xFF3E2723)),
                            const SizedBox(width: 5),
                            Text(
                              '${artwork.year}',
                              style: const TextStyle(
                                color: Color(0xFF3E2723),
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    artwork.title,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF3E2723),
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.brush, size: 18, color: Color(0xFF5D4037)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          artwork.artist,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF5D4037),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // 5. Hafta - Görev 2: Zenginleştirilmiş Eser Hakkında Kartı
                  _ArtworkDescriptionCard(description: artwork.description),
                  const SizedBox(height: 16),

                  // 5. Hafta - Görev 2: Sanatçı Biyografisi Kartı
                  _ArtistBiographyCard(
                    artistName: artwork.artist,
                    artworkYear: artwork.year,
                    categoryName: categoryName,
                    customBio: artwork.artistBio,
                    customPeriod: artwork.artistPeriod,
                  ),
                  const SizedBox(height: 24),

                  // 5. Hafta: Değerlendirme Özeti, 1-5 Yıldız Formu ve İnceleme Listesi (API + ReviewProvider)
                  _ReviewSummaryHeader(
                    averageRating: averageRating,
                    reviewCount: reviews.length,
                  ),
                  const SizedBox(height: 14),
                  _ReviewFormCard(
                    isLoggedIn: isLoggedIn,
                    isSubmitting: isSubmitting,
                    formKey: _reviewFormKey,
                    commentController: _commentController,
                    selectedRating: _selectedRating,
                    ratingError: _ratingError,
                    onRatingChanged: (rating) {
                      setState(() {
                        _selectedRating = rating;
                        _ratingError = null;
                      });
                    },
                    onSubmit: () => _handleSubmitReview(artwork, reviewProvider),
                  ),
                  const SizedBox(height: 18),
                  if (isLoadingReviews)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: CircularProgressIndicator(color: Color(0xFF5D4037)),
                      ),
                    )
                  else if (reviewsError != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.red[50],
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.red[200]!),
                      ),
                      child: Column(
                        children: [
                          Text(
                            reviewsError,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.red[800], fontSize: 13.5),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: () => reviewProvider?.loadArtworkAndReviews(
                              artwork.id,
                              fallbackArtwork: artwork,
                            ),
                            icon: const Icon(Icons.refresh, size: 18),
                            label: const Text('Tekrar Dene'),
                          ),
                        ],
                      ),
                    )
                  else
                    _ReviewListSection(reviews: reviews),
                  const SizedBox(height: 28),
                ],
              ),
            ),
          ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _ArtworkDescriptionCard extends StatelessWidget {
  final String description;

  const _ArtworkDescriptionCard({required this.description});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5DDD8)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3E2723).withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.menu_book_rounded, size: 20, color: Color(0xFF5D4037)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Eser Hakkında',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF3E2723),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            description.isNotEmpty
                ? description
                : 'Bu eser hakkında henüz detaylı açıklama eklenmemiştir.',
            style: TextStyle(
              fontSize: 15,
              height: 1.65,
              color: Colors.grey[800],
            ),
          ),
        ],
      ),
    );
  }
}

class _ArtistProfile {
  final String period;
  final String biography;

  const _ArtistProfile({
    required this.period,
    required this.biography,
  });
}

class _ArtistBiographyCard extends StatelessWidget {
  final String artistName;
  final int artworkYear;
  final String? categoryName;
  final String? customBio;
  final String? customPeriod;

  const _ArtistBiographyCard({
    required this.artistName,
    required this.artworkYear,
    this.categoryName,
    this.customBio,
    this.customPeriod,
  });

  static const Map<String, _ArtistProfile> _curatedBiographies = {
    'michelangelo': _ArtistProfile(
      period: '1475 – 1564 • Yüksek Rönesans',
      biography:
          'İtalyan Yüksek Rönesansının en büyük heykeltıraş, ressam ve mimarlarından biridir. '
          'Floransa ve Roma\'da ürettiği Davud, Pietà ve Sistine Şapeli freskleriyle insan anatomisine '
          'duygusal güç ve anıtsal bir dinamizm kazandırmıştır.',
    ),
    'leonardo da vinci': _ArtistProfile(
      period: '1452 – 1519 • Yüksek Rönesans',
      biography:
          'Rönesansın "Evrensel İnsanı" olarak anılan Leonardo da Vinci; ressam, mucit, anatomist ve mühendistir. '
          'Sfumato ışık-gölge geçişleri ve bilimsel gözlem gücüyle Mona Lisa ve Son Akşam Yemeği gibi '
          'sanat tarihinin yönünü değiştiren başyapıtlara imza atmıştır.',
    ),
    'raffaello': _ArtistProfile(
      period: '1483 – 1520 • Yüksek Rönesans',
      biography:
          'Uyum, zarafet ve kusursuz perspektif anlayışıyla tanınan İtalyan Yüksek Rönesans ustasıdır. '
          'Vatikan odalarındaki Atina Okulu başta olmak üzere anıtsal freskleri, klasik felsefe ile '
          'Rönesans idealizmini benzersiz bir dengede buluşturur.',
    ),
    'caravaggio': _ArtistProfile(
      period: '1571 – 1610 • Barok',
      biography:
          'Barok resmin öncüsü kabul edilen Michelangelo Merisi da Caravaggio, dramatik ışık-gölge '
          'kontrastı (chiaroscuro / tenebrizm) ve çarpıcı gerçekçiliğiyle Avrupa resim sanatında '
          'devrim yaratmıştır.',
    ),
    'botticelli': _ArtistProfile(
      period: '1445 – 1510 • Erken Rönesans',
      biography:
          'Floransa Rönesansının zarif çizgileri ve mitolojik anlatılarıyla öne çıkan ustasıdır. '
          'Venüs\'ün Doğuşu ve İlkbahar gibi eserleriyle lirik bir estetik dil geliştirmiştir.',
    ),
    'bernini': _ArtistProfile(
      period: '1598 – 1680 • Barok',
      biography:
          'Barok heykel ve mimarinin en etkili ismi olan Gian Lorenzo Bernini, mermere hareket ve '
          'tiyatral duygu kazandıran eserleriyle Roma\'nın sanatsal çehresini şekillendirmiştir.',
    ),
    'rembrandt': _ArtistProfile(
      period: '1606 – 1669 • Hollanda Altın Çağı / Barok',
      biography:
          'Işık ve psikolojik derinlik ustası Hollandalı ressam Rembrandt van Rijn, portreleri ve '
          'tarihsel kompozisyonlarında insan ruhunun en ince ifadelerini tuvale aktarmıştır.',
    ),
  };

  _ArtistProfile _resolveProfile() {
    final normalized = artistName.toLowerCase().trim();
    final hasCustomPeriod = customPeriod != null && customPeriod!.trim().isNotEmpty;
    final hasCustomBio = customBio != null && customBio!.trim().isNotEmpty;

    for (final entry in _curatedBiographies.entries) {
      if (normalized.contains(entry.key)) {
        return _ArtistProfile(
          period: hasCustomPeriod ? customPeriod!.trim() : entry.value.period,
          biography: hasCustomBio ? customBio!.trim() : entry.value.biography,
        );
      }
    }

    final fallbackPeriod = hasCustomPeriod
        ? customPeriod!.trim()
        : (categoryName != null
            ? '$categoryName • $artworkYear dönemi'
            : '$artworkYear dönemi sanatçısı');

    final fallbackBio = hasCustomBio
        ? customBio!.trim()
        : '$artistName, $artworkYear yılı dolaylarında ürettiği çalışmalarla koleksiyonumuzda yer alan '
            've döneminin üslubunu yansıtan seçkin sanatçılardan biridir.';

    return _ArtistProfile(period: fallbackPeriod, biography: fallbackBio);
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'S';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final profile = _resolveProfile();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF5EFEA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD7CCC8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.person_pin_rounded, size: 20, color: Color(0xFF5D4037)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Sanatçı Biyografisi',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF3E2723),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: const Color(0xFF5D4037),
                child: Text(
                  _initials(artistName),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      artistName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF3E2723),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      profile.period,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF8D6E63),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            profile.biography,
            style: TextStyle(
              fontSize: 14,
              height: 1.65,
              color: Colors.grey[850],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewSummaryHeader extends StatelessWidget {
  final double averageRating;
  final int reviewCount;

  const _ReviewSummaryHeader({
    required this.averageRating,
    required this.reviewCount,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.rate_review_rounded, size: 22, color: Color(0xFF5D4037)),
        const SizedBox(width: 8),
        const Expanded(
          child: Text(
            'Değerlendirmeler & Eleştiriler',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF3E2723),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF8E1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFFFE082)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.star_rounded, size: 17, color: Color(0xFFD97706)),
              const SizedBox(width: 4),
              Text(
                reviewCount > 0
                    ? '${averageRating.toStringAsFixed(1)} ($reviewCount)'
                    : 'Henüz puan yok',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF3E2723),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReviewFormCard extends StatelessWidget {
  final bool isLoggedIn;
  final bool isSubmitting;
  final GlobalKey<FormState> formKey;
  final TextEditingController commentController;
  final int selectedRating;
  final String? ratingError;
  final ValueChanged<int> onRatingChanged;
  final VoidCallback onSubmit;

  const _ReviewFormCard({
    required this.isLoggedIn,
    this.isSubmitting = false,
    required this.formKey,
    required this.commentController,
    required this.selectedRating,
    required this.ratingError,
    required this.onRatingChanged,
    required this.onSubmit,
  });

  static const List<String> _ratingLabels = [
    '',
    '1 / 5 • Zayıf',
    '2 / 5 • Geliştirilebilir',
    '3 / 5 • İyi',
    '4 / 5 • Çok İyi',
    '5 / 5 • Başyapıt',
  ];

  @override
  Widget build(BuildContext context) {
    if (!isLoggedIn) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF5EFEA),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFD7CCC8)),
        ),
        child: const Row(
          children: [
            Icon(Icons.lock_outline_rounded, color: Color(0xFF5D4037)),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Eserlere 1–5 yıldız puan vermek ve eleştiri yazmak için lütfen Giriş sekmesinden oturum açın.',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: Color(0xFF4E342E),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5DDD8)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3E2723).withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Bu Eseri Puanla',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Color(0xFF3E2723),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 2,
              runSpacing: 4,
              children: [
                ...List.generate(5, (index) {
                  final starValue = index + 1;
                  final isFilled = starValue <= selectedRating;
                  return IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    tooltip: '$starValue Yıldız',
                    onPressed: isSubmitting ? null : () => onRatingChanged(starValue),
                    icon: Icon(
                      isFilled ? Icons.star_rounded : Icons.star_outline_rounded,
                      size: 30,
                      color: isFilled ? const Color(0xFFD97706) : const Color(0xFFBDBDBD),
                    ),
                  );
                }),
                if (selectedRating > 0)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Text(
                      _ratingLabels[selectedRating],
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF5D4037),
                      ),
                    ),
                  ),
              ],
            ),
            if (ratingError != null) ...[
              const SizedBox(height: 4),
              Text(
                ratingError!,
                style: TextStyle(fontSize: 12, color: Colors.red[700]),
              ),
            ],
            const SizedBox(height: 12),
            TextFormField(
              controller: commentController,
              enabled: !isSubmitting,
              maxLines: 3,
              maxLength: 500,
              decoration: InputDecoration(
                hintText: 'Eser hakkında eleştirinizi ve izlenimlerinizi yazın...',
                filled: true,
                fillColor: const Color(0xFFFBF8F5),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFD7CCC8)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF5D4037), width: 1.5),
                ),
              ),
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) {
                  return 'Lütfen bir eleştiri yorumu yazın.';
                }
                if (text.length < 5) {
                  return 'Yorumunuz en az 5 karakter olmalıdır.';
                }
                return null;
              },
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF5D4037),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 18),
                label: Text(
                  isSubmitting ? 'Gönderiliyor...' : 'Değerlendirmeyi Gönder',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                onPressed: isSubmitting ? null : onSubmit,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewListSection extends StatelessWidget {
  final List<ReviewModel> reviews;

  const _ReviewListSection({required this.reviews});

  @override
  Widget build(BuildContext context) {
    if (reviews.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5DDD8)),
        ),
        child: Column(
          children: [
            Icon(Icons.forum_outlined, size: 38, color: Colors.grey[400]),
            const SizedBox(height: 10),
            const Text(
              'Henüz değerlendirme yapılmamış.',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Color(0xFF5D4037),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Bu eser hakkında ilk puanı ve eleştiriyi siz bırakabilirsiniz.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey[600]),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        for (int i = 0; i < reviews.length; i++) ...[
          _ReviewCard(review: reviews[i]),
          if (i < reviews.length - 1) const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final ReviewModel review;

  const _ReviewCard({required this.review});

  String _formatDate(DateTime? date) {
    if (date == null) return '';
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    final y = date.year.toString();
    return '$d.$m.$y';
  }

  String _initials(String displayName) {
    final parts = displayName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'S';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final displayName = (review.userName != null && review.userName!.trim().isNotEmpty)
        ? review.userName!.trim()
        : 'Sanatsever #${review.userId}';
    final dateText = _formatDate(review.createdAt);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5DDD8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: const Color(0xFF8D6E63),
                child: Text(
                  _initials(displayName),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF3E2723),
                      ),
                    ),
                    if (dateText.isNotEmpty)
                      Text(
                        dateText,
                        style: TextStyle(fontSize: 11.5, color: Colors.grey[600]),
                      ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(5, (index) {
                  return Icon(
                    index < review.rating ? Icons.star_rounded : Icons.star_outline_rounded,
                    size: 16,
                    color: index < review.rating
                        ? const Color(0xFFD97706)
                        : const Color(0xFFBDBDBD),
                  );
                }),
              ),
            ],
          ),
          if (review.comment.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              review.comment,
              style: TextStyle(
                fontSize: 14,
                height: 1.55,
                color: Colors.grey[850],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
