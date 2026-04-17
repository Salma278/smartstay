import 'package:flutter/material.dart';
import 'package:smartstay/views/home/filter_properties_use_case.dart';
import 'package:smartstay/views/home/property.dart';
import 'package:smartstay/views/home/property_details_page.dart';
import 'package:smartstay/views/home/property_filter.dart';
import 'package:smartstay/widgets/cards/property_card.dart';
import 'package:smartstay/widgets/cards/property_ui_constants.dart';

class HomePage extends StatefulWidget {
  final List<Property> produits;
  final Future<void> Function(Property) onFavoriteTap;
  final Future<void> Function()? onRefresh;

  const HomePage({
    super.key,
    required this.produits,
    required this.onFavoriteTap,
    this.onRefresh,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _searchController = TextEditingController();
  final FilterPropertiesUseCase _filterPropertiesUseCase =
      FilterPropertiesUseCase();

  PropertyFilter _filter = const PropertyFilter();
  bool _isRefreshing = false;

  List<Property> get filteredProduits {
    return _filterPropertiesUseCase(widget.produits, _filter);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refreshHome() async {
    if (_isRefreshing || widget.onRefresh == null) return;

    setState(() => _isRefreshing = true);
    try {
      await widget.onRefresh!.call();
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  void _openFilterSheet() {
    String? tempCity = _filter.selectedCity;
    String? tempType = _filter.selectedFilterType;
    double tempMaxPrice = _filter.maxPrice;
    double tempMinRating = _filter.minRating;

    final cities = widget.produits.map((e) => e.lieu).toSet().toList();
    final types = widget.produits.map((e) => e.type).toSet().toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Center(
                      child: SizedBox(width: 50, child: Divider(thickness: 4)),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Filtrer la recherche',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: PropertyUiConstants.textDark,
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Ville',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _buildFilterChoice(
                          label: 'Toutes',
                          isSelected: tempCity == null,
                          onTap: () => setModalState(() => tempCity = null),
                        ),
                        ...cities.map(
                          (city) => _buildFilterChoice(
                            label: city,
                            isSelected: tempCity == city,
                            onTap: () => setModalState(() => tempCity = city),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      'Type de logement',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _buildFilterChoice(
                          label: 'Tous',
                          isSelected: tempType == null,
                          onTap: () => setModalState(() => tempType = null),
                        ),
                        ...types.map(
                          (type) => _buildFilterChoice(
                            label: type,
                            isSelected: tempType == type,
                            onTap: () => setModalState(() => tempType = type),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'Prix maximum : ${tempMaxPrice.toInt()} dt',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    Slider(
                      value: tempMaxPrice,
                      min: 100,
                      max: 1000,
                      divisions: 18,
                      label: '${tempMaxPrice.toInt()} dt',
                      activeColor: PropertyUiConstants.primaryColor,
                      onChanged: (value) {
                        setModalState(() => tempMaxPrice = value);
                      },
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Note minimum : ${tempMinRating.toStringAsFixed(1)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    Slider(
                      value: tempMinRating,
                      min: 0,
                      max: 5,
                      divisions: 10,
                      label: tempMinRating.toStringAsFixed(1),
                      activeColor: PropertyUiConstants.primaryColor,
                      onChanged: (value) {
                        setModalState(() => tempMinRating = value);
                      },
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() {
                                _filter = const PropertyFilter();
                              });
                              Navigator.pop(context);
                            },
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: const Text('Reinitialiser'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              setState(() {
                                _filter = _filter.copyWith(
                                  selectedCity: tempCity,
                                  clearSelectedCity: tempCity == null,
                                  selectedFilterType: tempType,
                                  clearSelectedFilterType: tempType == null,
                                  maxPrice: tempMaxPrice,
                                  minRating: tempMinRating,
                                );
                              });
                              Navigator.pop(context);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: PropertyUiConstants.primaryColor,
                              minimumSize: const Size.fromHeight(52),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: const Text(
                              'Appliquer',
                              style: TextStyle(color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildFilterChoice({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? PropertyUiConstants.primaryColor
              : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.black87,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final results = filteredProduits;

    return Scaffold(
      backgroundColor: PropertyUiConstants.bgColor,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            _buildTopBar(),
            const SizedBox(height: 22),
            _buildHeader(),
            const SizedBox(height: 20),
            _buildSearchBar(),
            const SizedBox(height: 16),
            _buildCategories(),
            const SizedBox(height: 22),
            _buildSectionTitle(results.length),
            const SizedBox(height: 14),
            Expanded(
              child: results.isEmpty
                  ? _buildEmptyState()
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: GridView.builder(
                        physics: const BouncingScrollPhysics(),
                        itemCount: results.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 14,
                              mainAxisSpacing: 16,
                              childAspectRatio: 0.63,
                            ),
                        itemBuilder: (context, index) {
                          return PropertyCard(
                            property: results[index],
                            primaryColor: PropertyUiConstants.primaryColor,
                            onFavoriteTap: () {
                              widget.onFavoriteTap(results[index]);
                              setState(() {});
                            },
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      DetailsPage(property: results[index]),
                                ),
                              ).then((_) {
                                setState(() {});
                              });
                            },
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          _iconBox(
            child: const Center(
              child: Icon(
                Icons.menu_rounded,
                color: PropertyUiConstants.textDark,
                size: 24,
              ),
            ),
          ),
          const Spacer(),
          const Text(
            'Home',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: PropertyUiConstants.textDark,
            ),
          ),
          const Spacer(),
          if (widget.onRefresh != null) ...[
            _iconBox(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _isRefreshing ? null : _refreshHome,
                child: Center(
                  child: _isRefreshing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        )
                      : const Icon(
                          Icons.refresh_rounded,
                          color: PropertyUiConstants.primaryColor,
                          size: 24,
                        ),
                ),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Container(
            height: 48,
            width: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset('assets/logo.jpeg', fit: BoxFit.cover),
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconBox({required Widget child}) {
    return Container(
      height: 48,
      width: 48,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildHeader() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Find your perfect stay',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: PropertyUiConstants.textDark,
              height: 1.15,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Explore modern apartments, studios and shared spaces in your favorite city.',
            style: TextStyle(
              fontSize: 14,
              color: PropertyUiConstants.textGrey,
              height: 1.6,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Container(
        height: 58,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: TextField(
          controller: _searchController,
          onChanged: (value) {
            setState(() {
              _filter = _filter.copyWith(searchText: value);
            });
          },
          decoration: InputDecoration(
            hintText: 'Search city, apartment, studio...',
            hintStyle: TextStyle(
              color: Colors.grey.shade400,
              fontWeight: FontWeight.w500,
            ),
            prefixIcon: Icon(Icons.search_rounded, color: Colors.grey.shade500),
            suffixIcon: _searchController.text.isNotEmpty
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            _filter = _filter.copyWith(searchText: '');
                          });
                        },
                        icon: Icon(
                          Icons.close_rounded,
                          color: Colors.grey.shade500,
                        ),
                      ),
                      GestureDetector(
                        onTap: _openFilterSheet,
                        child: Container(
                          margin: const EdgeInsets.only(right: 10),
                          height: 38,
                          width: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F4FF),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.tune_rounded,
                            size: 20,
                            color: PropertyUiConstants.primaryColor,
                          ),
                        ),
                      ),
                    ],
                  )
                : GestureDetector(
                    onTap: _openFilterSheet,
                    child: SizedBox(
                      width: 58,
                      child: Center(
                        child: Container(
                          height: 38,
                          width: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F4FF),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.tune_rounded,
                            size: 20,
                            color: PropertyUiConstants.primaryColor,
                          ),
                        ),
                      ),
                    ),
                  ),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 18),
          ),
        ),
      ),
    );
  }

  Widget _buildCategories() {
    return SizedBox(
      height: 46,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        scrollDirection: Axis.horizontal,
        itemCount: PropertyUiConstants.categories.length,
        separatorBuilder: (context, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final category = PropertyUiConstants.categories[index];
          final isSelected = _filter.selectedCategory == category;

          return GestureDetector(
            onTap: () {
              setState(() {
                _filter = _filter.copyWith(selectedCategory: category);
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(
                color: isSelected
                    ? PropertyUiConstants.primaryColor
                    : Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: isSelected
                        ? PropertyUiConstants.primaryColor.withOpacity(0.22)
                        : Colors.black.withOpacity(0.03),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  category,
                  style: TextStyle(
                    color: isSelected ? Colors.white : const Color(0xFF707070),
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSectionTitle(int count) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          const Text(
            'Popular Places',
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              color: PropertyUiConstants.textDark,
            ),
          ),
          const Spacer(),
          Text(
            '$count results',
            style: const TextStyle(
              color: PropertyUiConstants.textGrey,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 30),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 46,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 14),
            const Text(
              'Aucun logement trouve',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: PropertyUiConstants.textDark,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Essayez un autre mot-cle ou une autre categorie.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: PropertyUiConstants.textGrey,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
