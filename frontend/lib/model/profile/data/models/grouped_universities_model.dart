import 'package:smartstay/model/profile/data/models/university_model.dart';

class GroupedUniversitiesModel {
  const GroupedUniversitiesModel({
    required this.universities,
    required this.faculties,
    required this.privateFaculties,
  });

  final List<UniversityModel> universities;
  final List<UniversityModel> faculties;
  final List<UniversityModel> privateFaculties;

  List<UniversityModel> get all => [
    ...universities,
    ...faculties,
    ...privateFaculties,
  ];

  bool get isEmpty =>
      universities.isEmpty && faculties.isEmpty && privateFaculties.isEmpty;

  factory GroupedUniversitiesModel.fromJson(Map<String, dynamic> json) {
    List<UniversityModel> parse(String key) {
      final raw = json[key];
      if (raw is! List) return const [];
      return raw
          .whereType<Map<String, dynamic>>()
          .map(UniversityModel.fromJson)
          .toList(growable: false);
    }

    return GroupedUniversitiesModel(
      universities: parse('universities'),
      faculties: parse('faculties'),
      privateFaculties: parse('privateFaculties'),
    );
  }
}

