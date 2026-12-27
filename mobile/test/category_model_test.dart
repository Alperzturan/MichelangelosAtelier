import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/models/category_model.dart';

void main() {
  test('CategoryModel nullable description alanini bos string olarak islemelidir', () {
    final category = CategoryModel.fromJson({
      'id': 1,
      'name': 'Rönesans',
      'description': null,
    });

    expect(category.id, 1);
    expect(category.name, 'Rönesans');
    expect(category.description, isEmpty);
  });
}
