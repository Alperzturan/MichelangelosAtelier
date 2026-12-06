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
