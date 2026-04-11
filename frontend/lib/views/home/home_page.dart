import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/model/property.dart';
import 'package:smartstay/views/home/details_page.dart';
import 'package:smartstay/widgets/cards/property_card.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String selectedCategory = "All";

  final List<String> categories = [
    "All",
    "Studio",
    "Room",
    "Apartment",
    "Shared",
  ];

  // fake data مؤقت
  List<Property> properties = [];

  List<Property> get filteredProperties {
    if (selectedCategory == "All") return properties;

    return properties.where((p) => p.type == selectedCategory).toList();
  }

  @override
  Widget build(BuildContext context) {
    final properties = filteredProperties;

    return Scaffold(
      backgroundColor: AppColors.background, // ✅ FIX
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(height: 10),
            _buildHeader(),
            SizedBox(height: 16),
            _buildSearch(),
            SizedBox(height: 14),
            _buildCategories(),
            SizedBox(height: 18),
            Expanded(
              child: properties.isEmpty
                  ? Center(
                      child: Text(
                        "No properties found",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary, // ✅ FIX
                        ),
                      ),
                    )
                  : GridView.builder(
                      padding: EdgeInsets.symmetric(horizontal: 18),
                      itemCount: properties.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 16,
                        childAspectRatio: 0.63,
                      ),
                      itemBuilder: (context, index) {
                        final property = properties[index];

                        return PropertyCard(
                          property: property,
                          primaryColor: AppColors.primary,
                          onFavoriteTap: () {
                            print("favorite tapped");
                          },
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => DetailsPage(property: property),
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          Text(
            "Discover",
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearch() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 18),
      child: TextField(
        decoration: InputDecoration(
          hintText: "Search...",
          prefixIcon: Icon(Icons.search),
          filled: true,
          fillColor: AppColors.surface,
        ),
      ),
    );
  }

  Widget _buildCategories() {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        padding: EdgeInsets.symmetric(horizontal: 18),
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, __) => SizedBox(width: 10),
        itemBuilder: (context, index) {
          final category = categories[index];
          final isSelected = category == selectedCategory;

          return GestureDetector(
            onTap: () {
              setState(() {
                selectedCategory = category;
              });
            },
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.primary : AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                category,
                style: TextStyle(
                  color: isSelected ? Colors.white : AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
