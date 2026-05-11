import 'package:flutter_test/flutter_test.dart';
import 'package:smartstay/model/profile/data/models/university_model.dart';

void main() {
  test('UniversityModel parses JSON', () {
    const json = {
      'id': 1,
      'name': 'ISI Kef',
      'city': 'Kef',
      'latitude': 36.1781,
      'longitude': 8.7049,
    };
    final model = UniversityModel.fromJson(json);
    expect(model.id, 1);
    expect(model.name, 'ISI Kef');
    expect(model.city, 'Kef');
    expect(model.latitude, 36.1781);
    expect(model.longitude, 8.7049);
  });
}
