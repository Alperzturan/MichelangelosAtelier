import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/models/category_model.dart';

void main() {
  test('a category can omit its optional API description', () {
    final category = CategoryModel.fromJson({
      'id': 1,
      'name': 'Renaissance',
      'description': null,
    });

    expect(category.id, 1);
    expect(category.name, 'Renaissance');
    expect(category.description, isEmpty);
  });
}
