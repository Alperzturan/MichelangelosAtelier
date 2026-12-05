import 'package:flutter/foundation.dart';
import 'artwork_model.dart';

class FavoriteModel {
  final int id;
  final int userId;
  final int artworkId;
  final DateTime? createdAt;
  final ArtworkModel? artwork;

  FavoriteModel({
    required this.id,
    required this.userId,
    required this.artworkId,
    this.createdAt,
    this.artwork,
  });

  factory FavoriteModel.fromJson(Map<String, dynamic> json) {
    final dynamic rawArtwork = json['artwork'];
    return FavoriteModel(
      id: json['id'],
      userId: json['user_id'],
      artworkId: json['artwork_id'],
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      artwork: rawArtwork is Map<String, dynamic>
          ? ArtworkModel.fromJson(rawArtwork)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'artwork_id': artworkId,
      'created_at': createdAt?.toIso8601String(),
      if (artwork != null) 'artwork': artwork!.toJson(),
    };
  }
}

/// Arayüz katmanında ekranlar arası yerel favori senkronizasyonunu sağlar.
/// API / Provider entegrasyonu eklendiğinde yerini FavoritesProvider alır.
class LocalFavoritesStore {
  LocalFavoritesStore._();

  static final LocalFavoritesStore instance = LocalFavoritesStore._();

  final ValueNotifier<List<ArtworkModel>> itemsNotifier =
      ValueNotifier<List<ArtworkModel>>(<ArtworkModel>[]);

  List<ArtworkModel> get items => List.unmodifiable(itemsNotifier.value);

  bool isFavorite(int artworkId) {
    return itemsNotifier.value.any((item) => item.id == artworkId);
  }

  /// Eseri favorilere ekler veya çıkarır. Eklendiyse `true`, çıkarıldıysa `false` döner.
  bool toggle(ArtworkModel artwork) {
    final current = List<ArtworkModel>.from(itemsNotifier.value);
    final existingIndex = current.indexWhere((item) => item.id == artwork.id);
    if (existingIndex >= 0) {
      current.removeAt(existingIndex);
      itemsNotifier.value = current;
      return false;
    } else {
      current.insert(0, artwork);
      itemsNotifier.value = current;
      return true;
    }
  }

  /// Eseri listeden çıkarır ve geri alma (undo) için eski indeksini döner.
  int removeById(int artworkId) {
    final current = List<ArtworkModel>.from(itemsNotifier.value);
    final index = current.indexWhere((item) => item.id == artworkId);
    if (index >= 0) {
      current.removeAt(index);
      itemsNotifier.value = current;
    }
    return index;
  }

  void insertAt(int index, ArtworkModel artwork) {
    final current = List<ArtworkModel>.from(itemsNotifier.value);
    if (current.any((item) => item.id == artwork.id)) return;
    final safeIndex = index.clamp(0, current.length);
    current.insert(safeIndex, artwork);
    itemsNotifier.value = current;
  }

  void clear() {
    itemsNotifier.value = <ArtworkModel>[];
  }
}
