import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/models/artwork_model.dart';
import 'package:mobile/models/review_model.dart';
import 'package:mobile/providers/review_provider.dart';
import 'package:mobile/services/api_service.dart';

class FakeReviewApiService extends ApiService {
  bool shouldFailDetail = false;
  bool shouldFailReviews = false;
  bool shouldFailSubmit = false;

  final ArtworkModel mockArtwork = ArtworkModel(
    id: 1,
    title: 'Davud (David)',
    artist: 'Michelangelo Buonarroti',
    year: 1504,
    imageUrl: 'https://example.com/david.jpg',
    description: 'Rönesans mermer başyapıtı.',
    categoryId: 2,
  );

  final List<ReviewModel> mockReviews = [
    ReviewModel(
      id: 1,
      userId: 2,
      artworkId: 1,
      rating: 5,
      comment: 'Olağanüstü anatomi ve işçilik.',
      createdAt: DateTime(2026, 11, 20),
      userName: 'Orhan Yağız Türedi',
    ),
    ReviewModel(
      id: 2,
      userId: 1,
      artworkId: 1,
      rating: 3,
      comment: 'Çok etkileyici bir eser.',
      createdAt: DateTime(2026, 11, 19),
      userName: 'Michelangelo Buonarroti',
    ),
  ];

  @override
  Future<ArtworkModel> fetchArtworkById(int artworkId) async {
    if (shouldFailDetail) throw Exception('Eser bulunamadı.');
    return mockArtwork;
  }

  @override
  Future<List<ReviewModel>> fetchReviews({int? artworkId}) async {
    if (shouldFailReviews) throw Exception('İncelemeler alınamadı.');
    if (artworkId == null) return mockReviews;
    return mockReviews.where((r) => r.artworkId == artworkId).toList();
  }

  @override
  Future<ReviewModel> createReview({
    required int artworkId,
    required int rating,
    required String comment,
  }) async {
    if (shouldFailSubmit) throw Exception('Oturum süreniz dolmuş.');
    return ReviewModel(
      id: 99,
      userId: 2,
      artworkId: artworkId,
      rating: rating,
      comment: comment,
      createdAt: DateTime(2026, 11, 28),
      userName: 'Orhan Yağız Türedi',
    );
  }
}

void main() {
  group('ReviewProvider Tests (5. Hafta)', () {
    late FakeReviewApiService fakeApi;
    late ReviewProvider reviewProvider;

    setUp(() {
      fakeApi = FakeReviewApiService();
      reviewProvider = ReviewProvider(apiService: fakeApi);
    });

    test('Başlangıçta inceleme listesi boş ve ortalama puan 0.0 olmalıdır', () {
      expect(reviewProvider.reviews, isEmpty);
      expect(reviewProvider.averageRating, equals(0.0));
      expect(reviewProvider.isLoading, isFalse);
      expect(reviewProvider.isSubmitting, isFalse);
      expect(reviewProvider.hasError, isFalse);
    });

    test('loadArtworkAndReviews eser detayını ve incelemeleri yüklemelidir', () async {
      await reviewProvider.loadArtworkAndReviews(1);

      expect(reviewProvider.isLoading, isFalse);
      expect(reviewProvider.artworkDetail?.title, equals('Davud (David)'));
      expect(reviewProvider.reviews.length, equals(2));
      expect(reviewProvider.averageRating, equals(4.0));
      expect(reviewProvider.hasError, isFalse);
    });

    test('submitReview başarılı olduğunda yeni incelemeyi başa eklemelidir', () async {
      await reviewProvider.loadArtworkAndReviews(1);

      final result = await reviewProvider.submitReview(
        artworkId: 1,
        rating: 5,
        comment: 'Kesinlikle başyapıt!',
      );

      expect(result, isTrue);
      expect(reviewProvider.isSubmitting, isFalse);
      expect(reviewProvider.reviews.length, equals(3));
      expect(reviewProvider.reviews.first.comment, equals('Kesinlikle başyapıt!'));
      expect(reviewProvider.submitError, isNull);
    });

    test('İnceleme yükleme hatasında errorMessage atanmalıdır', () async {
      fakeApi.shouldFailReviews = true;
      await reviewProvider.loadArtworkAndReviews(1);

      expect(reviewProvider.isLoading, isFalse);
      expect(reviewProvider.hasError, isTrue);
      expect(reviewProvider.errorMessage, isNotNull);
    });

    test('submitReview hata aldığında false dönmeli ve submitError atanmalıdır', () async {
      fakeApi.shouldFailSubmit = true;
      await reviewProvider.loadArtworkAndReviews(1);

      final result = await reviewProvider.submitReview(
        artworkId: 1,
        rating: 4,
        comment: 'Güzel eser.',
      );

      expect(result, isFalse);
      expect(reviewProvider.isSubmitting, isFalse);
      expect(reviewProvider.submitError, contains('Oturum'));
      expect(reviewProvider.reviews.length, equals(2));
    });
  });
}
