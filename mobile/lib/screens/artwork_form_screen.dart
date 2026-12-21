import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/artwork_model.dart';
import '../models/category_model.dart';
import '../providers/favorites_provider.dart';
import '../providers/gallery_provider.dart';

class ArtworkFormScreen extends StatefulWidget {
  final ArtworkModel? initialArtwork;

  const ArtworkFormScreen({super.key, this.initialArtwork});

  @override
  State<ArtworkFormScreen> createState() => _ArtworkFormScreenState();
}

class _ArtworkFormScreenState extends State<ArtworkFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _artistController = TextEditingController();
  final TextEditingController _yearController = TextEditingController();
  final TextEditingController _imageUrlController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  ArtworkModel? _editingArtwork;
  int? _selectedCategoryId;
  bool _initialized = false;
  bool _isSubmitting = false;
  String _previewUrl = '';

  bool get _isEditMode => _editingArtwork != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final routeArg = ModalRoute.of(context)?.settings.arguments;
      final ArtworkModel? artwork =
          widget.initialArtwork ?? (routeArg is ArtworkModel ? routeArg : null);

      _editingArtwork = artwork;
      if (artwork != null) {
        _titleController.text = artwork.title;
        _artistController.text = artwork.artist;
        _yearController.text = artwork.year.toString();
        _imageUrlController.text = artwork.imageUrl;
        _descriptionController.text = artwork.description;
        _selectedCategoryId = artwork.categoryId;
        _previewUrl = artwork.imageUrl.trim();
      } else {
        final categories = _safeReadCategories(context);
        if (categories.isNotEmpty) {
          _selectedCategoryId = categories.first.id;
        }
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _artistController.dispose();
    _yearController.dispose();
    _imageUrlController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  GalleryProvider? _safeReadGallery(BuildContext context) {
    try {
      return Provider.of<GalleryProvider>(context, listen: false);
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

  List<CategoryModel> _safeReadCategories(BuildContext context) {
    return _safeReadGallery(context)?.categories ?? const <CategoryModel>[];
  }

  bool _isValidHttpUrl(String value) {
    final trimmed = value.trim();
    if (!(trimmed.startsWith('http://') || trimmed.startsWith('https://'))) {
      return false;
    }
    final uri = Uri.tryParse(trimmed);
    return uri != null && uri.host.isNotEmpty;
  }

  Future<void> _handleSave() async {
    if (_isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final categories = _safeReadCategories(context);
    final int? categoryId = _selectedCategoryId ??
        (categories.isNotEmpty ? categories.first.id : null);
    if (categoryId == null || categoryId <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Lütfen geçerli bir sanat akımı seçin.'),
          backgroundColor: Colors.red[700],
        ),
      );
      return;
    }

    final int parsedYear = int.parse(_yearController.text.trim());

    final resultArtwork = ArtworkModel(
      id: _editingArtwork?.id ?? 0,
      title: _titleController.text.trim(),
      artist: _artistController.text.trim(),
      year: parsedYear,
      imageUrl: _imageUrlController.text.trim(),
      description: _descriptionController.text.trim(),
      categoryId: categoryId,
    );

    final gallery = _safeReadGallery(context);
    if (gallery == null) {
      Navigator.pop(context, resultArtwork);
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final ArtworkModel savedArtwork = _isEditMode
          ? await gallery.updateArtwork(_editingArtwork!.id, resultArtwork)
          : await gallery.createArtwork(resultArtwork);

      if (_isEditMode && mounted) {
        _safeReadFavorites(context)?.syncArtworkUpdated(savedArtwork);
      }

      if (!mounted) return;
      Navigator.pop(context, savedArtwork);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      final cleaned = e.toString().replaceFirst('Exception: ', '').trim();
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            cleaned.isNotEmpty ? cleaned : 'İşlem sırasında bir hata oluştu.',
          ),
          backgroundColor: Colors.red[700],
        ),
      );
    }
  }

  InputDecoration _fieldDecoration({
    required String label,
    required String hint,
    required IconData icon,
    String? helperText,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      helperText: helperText,
      prefixIcon: Icon(icon, color: const Color(0xFF5D4037)),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFD7CCC8)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFD7CCC8)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF5D4037), width: 1.6),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = _safeReadCategories(context);
    final bool hasSelectedInList = categories.any((c) => c.id == _selectedCategoryId);
    final int? dropdownValue = hasSelectedInList
        ? _selectedCategoryId
        : (categories.isNotEmpty ? categories.first.id : null);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditMode ? 'Eseri Düzenle' : 'Yeni Eser Ekle'),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Canlı Görsel Önizleme Kartı
              _ImagePreviewCard(
                imageUrl: _previewUrl,
                isValidUrl: _isValidHttpUrl(_previewUrl),
              ),
              const SizedBox(height: 20),

              // Eser Başlığı (1–200 karakter, zorunlu)
              TextFormField(
                controller: _titleController,
                textInputAction: TextInputAction.next,
                maxLength: 200,
                decoration: _fieldDecoration(
                  label: 'Eser Başlığı *',
                  hint: 'Örn: Davud (David)',
                  icon: Icons.title_rounded,
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) {
                    return 'Eser başlığı boş bırakılamaz.';
                  }
                  if (text.length > 200) {
                    return 'Eser başlığı en fazla 200 karakter olabilir.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),

              // Sanatçı Adı (1–150 karakter, zorunlu)
              TextFormField(
                controller: _artistController,
                textInputAction: TextInputAction.next,
                maxLength: 150,
                decoration: _fieldDecoration(
                  label: 'Sanatçı Adı *',
                  hint: 'Örn: Michelangelo Buonarroti',
                  icon: Icons.brush_rounded,
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) {
                    return 'Sanatçı adı boş bırakılamaz.';
                  }
                  if (text.length > 150) {
                    return 'Sanatçı adı en fazla 150 karakter olabilir.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),

              // Yapım Yılı (-3000 ile 2100 arası tam sayı, zorunlu)
              TextFormField(
                controller: _yearController,
                keyboardType: const TextInputType.numberWithOptions(signed: true),
                textInputAction: TextInputAction.next,
                decoration: _fieldDecoration(
                  label: 'Yapım Yılı *',
                  hint: 'Örn: 1504 (MÖ için -130)',
                  icon: Icons.history_edu_rounded,
                  helperText: '-3000 ile 2100 arasında tam sayı girin',
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) {
                    return 'Yapım yılı boş bırakılamaz.';
                  }
                  final parsed = int.tryParse(text);
                  if (parsed == null) {
                    return 'Geçerli bir tam sayı yıl girin.';
                  }
                  if (parsed < -3000 || parsed > 2100) {
                    return 'Yıl -3000 ile 2100 arasında olmalıdır.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Sanat Akımı / Kategori Seçimi (category_id > 0, zorunlu)
              DropdownButtonFormField<int>(
                initialValue: dropdownValue,
                isExpanded: true,
                decoration: _fieldDecoration(
                  label: 'Sanat Akımı (Kategori) *',
                  hint: 'Sanat akımı seçin',
                  icon: Icons.category_rounded,
                ),
                items: categories
                    .map(
                      (cat) => DropdownMenuItem<int>(
                        value: cat.id,
                        child: Text(
                          cat.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _selectedCategoryId = value),
                validator: (value) {
                  if (value == null || value <= 0) {
                    return 'Lütfen bir sanat akımı seçin.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Görsel URL (5–500 karakter, http:// veya https:// zorunlu)
              TextFormField(
                controller: _imageUrlController,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.next,
                maxLength: 500,
                onChanged: (val) => setState(() => _previewUrl = val.trim()),
                decoration: _fieldDecoration(
                  label: 'Görsel URL *',
                  hint: 'https://...',
                  icon: Icons.link_rounded,
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) {
                    return 'Görsel URL alanı boş bırakılamaz.';
                  }
                  if (text.length < 5 || text.length > 500) {
                    return 'Görsel URL 5 ile 500 karakter arasında olmalıdır.';
                  }
                  if (!_isValidHttpUrl(text)) {
                    return "Görsel URL'si 'http://' veya 'https://' ile başlamalıdır.";
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),

              // Eser Açıklaması (Opsiyonel)
              TextFormField(
                controller: _descriptionController,
                maxLines: 4,
                textInputAction: TextInputAction.newline,
                decoration: _fieldDecoration(
                  label: 'Eser Açıklaması (İsteğe Bağlı)',
                  hint: 'Eserin hikayesi, tekniği ve dönemi hakkında bilgi...',
                  icon: Icons.description_outlined,
                ),
              ),
              const SizedBox(height: 24),

              // Kaydet / Güncelle Butonu
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF5D4037),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        _isEditMode ? Icons.save_rounded : Icons.add_circle_outline_rounded,
                      ),
                label: Text(
                  _isSubmitting
                      ? (_isEditMode ? 'Güncelleniyor...' : 'Kaydediliyor...')
                      : (_isEditMode ? 'Değişiklikleri Kaydet' : 'Eseri Galeriye Ekle'),
                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
                ),
                onPressed: _isSubmitting ? null : _handleSave,
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF5D4037),
                  side: const BorderSide(color: Color(0xFF8D6E63)),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _isSubmitting ? null : () => Navigator.pop(context),
                child: const Text('Vazgeç'),
              ),
            ],
          ),
        ),
          ),
        ),
      ),
    );
  }
}

class _ImagePreviewCard extends StatelessWidget {
  final String imageUrl;
  final bool isValidUrl;

  const _ImagePreviewCard({
    required this.imageUrl,
    required this.isValidUrl,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 190,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFFF5EFEA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD7CCC8)),
      ),
      child: isValidUrl
          ? Stack(
              fit: StackFit.expand,
              children: [
                CachedNetworkImage(
                  imageUrl: imageUrl,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => const Center(
                    child: CircularProgressIndicator(color: Color(0xFF5D4037)),
                  ),
                  errorWidget: (context, url, error) => const _PreviewPlaceholder(
                    icon: Icons.broken_image_outlined,
                    text: 'Görsel yüklenemedi. URL adresini kontrol edin.',
                  ),
                ),
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Text(
                      'Canlı Önizleme',
                      style: TextStyle(color: Colors.white, fontSize: 11.5),
                    ),
                  ),
                ),
              ],
            )
          : const _PreviewPlaceholder(
              icon: Icons.image_outlined,
              text: 'Geçerli bir görsel URL girdiğinizde önizleme burada görünür.',
            ),
    );
  }
}

class _PreviewPlaceholder extends StatelessWidget {
  final IconData icon;
  final String text;

  const _PreviewPlaceholder({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 42, color: const Color(0xFF8D6E63)),
            const SizedBox(height: 8),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey[700]),
            ),
          ],
        ),
      ),
    );
  }
}
