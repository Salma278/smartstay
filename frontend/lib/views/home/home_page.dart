import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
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
  final PropertyFilter initialFilter;
  final Future<void> Function(PropertyFilter filter)? onApplyFilter;
  final Future<void> Function(String query)? onSearchCommitted;
  final Future<void> Function(Property property)? onPropertyOpened;

  const HomePage({
    super.key,
    required this.produits,
    required this.onFavoriteTap,
    this.onRefresh,
    this.initialFilter = const PropertyFilter(),
    this.onApplyFilter,
    this.onSearchCommitted,
    this.onPropertyOpened,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _searchController = TextEditingController();
  final FilterPropertiesUseCase _filterPropertiesUseCase =
      FilterPropertiesUseCase();
  final MapController _mapController = MapController();

  late PropertyFilter _filter;
  bool _isRefreshing = false;
  bool _showMapView = false;
  Property? _selectedMapProperty;
  LatLngBounds? _pendingMapBounds;
  bool _hasFittedMap = false;

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
    _searchController.text = widget.initialFilter.searchText;
  }

  @override
  void didUpdateWidget(covariant HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialFilter != widget.initialFilter) {
      _filter = widget.initialFilter;
      if (_searchController.text != widget.initialFilter.searchText) {
        _searchController.text = widget.initialFilter.searchText;
      }
    }
    if (oldWidget.produits != widget.produits) {
      _hasFittedMap = false;
    }
  }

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

  void _fitMapToProperties(List<Property> properties) {
    if (_hasFittedMap || properties.isEmpty) {
      return;
    }

    final points = properties
        .where((property) => property.latitude != null && property.longitude != null)
        .map((property) => LatLng(property.latitude!, property.longitude!))
        .toList();

    if (points.isEmpty) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      if (points.length == 1) {
        _mapController.move(points.first, 13.2);
      } else {
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(points),
            padding: const EdgeInsets.fromLTRB(48, 72, 48, 130),
          ),
        );
      }

      _hasFittedMap = true;
    });
  }

  void _focusPropertyOnMap(Property property) {
    if (property.latitude == null || property.longitude == null) {
      return;
    }

    _mapController.move(
      LatLng(property.latitude!, property.longitude!),
      13.8,
    );

    setState(() {
      _selectedMapProperty = property;
    });
  }

  void _openFilterSheet() {
    String? tempCity = _filter.selectedCity;
    String? tempType = _filter.selectedFilterType;
    double tempMinPrice = _filter.minPrice;
    double tempMaxPrice = _filter.maxPrice;
    int tempMinRooms = _filter.minRooms;
    double tempMinRating = _filter.minRating;
    bool tempAvailableNowOnly = _filter.availableNowOnly;
    DateTime? tempStartDate = _filter.startDate;
    DateTime? tempEndDate = _filter.endDate;
    double? tempMaxCampusDistanceKm = _filter.maxCampusDistanceKm;
    final tempAmenities = <String>[..._filter.requiredAmenities];
    int? tempRoommateCount = _filter.roommateCount;
    String tempPreferredGender = _filter.preferredGender;
    bool tempNonSmokingOnly = _filter.nonSmokingOnly;
    PropertySort tempSortBy = _filter.sortBy;

    final cities = widget.produits.map((e) => e.lieu).toSet().toList();
    final types = widget.produits.map((e) => e.type).toSet().toList();
    const amenities = ['WiFi', 'Cuisine', 'Clim', 'Meuble'];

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
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Disponible maintenant',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      value: tempAvailableNowOnly,
                      activeColor: PropertyUiConstants.primaryColor,
                      onChanged: (value) {
                        setModalState(() => tempAvailableNowOnly = value);
                      },
                    ),
                    const SizedBox(height: 6),
                    _buildDateSelector(
                      label: 'Date d’entrée',
                      value: tempStartDate,
                      onTap: () async {
                        final picked = await _pickDate(tempStartDate);
                        if (picked != null) {
                          setModalState(() => tempStartDate = picked);
                        }
                      },
                      onClear: tempStartDate == null
                          ? null
                          : () => setModalState(() => tempStartDate = null),
                    ),
                    const SizedBox(height: 10),
                    _buildDateSelector(
                      label: 'Date de sortie',
                      value: tempEndDate,
                      onTap: () async {
                        final picked = await _pickDate(tempEndDate);
                        if (picked != null) {
                          setModalState(() => tempEndDate = picked);
                        }
                      },
                      onClear: tempEndDate == null
                          ? null
                          : () => setModalState(() => tempEndDate = null),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'Prix minimum : ${tempMinPrice.toInt()} dt',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    Slider(
                      value: tempMinPrice,
                      min: 0,
                      max: 1000,
                      divisions: 20,
                      label: '${tempMinPrice.toInt()} dt',
                      activeColor: PropertyUiConstants.primaryColor,
                      onChanged: (value) {
                        setModalState(() {
                          tempMinPrice = value;
                          if (tempMinPrice > tempMaxPrice) {
                            tempMaxPrice = tempMinPrice;
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 8),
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
                        setModalState(() {
                          tempMaxPrice = value;
                          if (tempMaxPrice < tempMinPrice) {
                            tempMinPrice = tempMaxPrice;
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Chambres minimum : $tempMinRooms',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    Slider(
                      value: tempMinRooms.toDouble(),
                      min: 0,
                      max: 6,
                      divisions: 6,
                      label: '$tempMinRooms',
                      activeColor: PropertyUiConstants.primaryColor,
                      onChanged: (value) {
                        setModalState(() => tempMinRooms = value.round());
                      },
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Equipements',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: amenities.map((amenity) {
                        final selected = tempAmenities.contains(amenity);
                        return _buildFilterChoice(
                          label: amenity,
                          isSelected: selected,
                          onTap: () {
                            setModalState(() {
                              if (selected) {
                                tempAmenities.remove(amenity);
                              } else {
                                tempAmenities.add(amenity);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      'Distance de l’universite',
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
                          isSelected: tempMaxCampusDistanceKm == null,
                          onTap: () => setModalState(
                            () => tempMaxCampusDistanceKm = null,
                          ),
                        ),
                        ...[2.0, 5.0, 10.0, 20.0].map(
                          (distance) => _buildFilterChoice(
                            label: '${distance.toInt()} km',
                            isSelected: tempMaxCampusDistanceKm == distance,
                            onTap: () => setModalState(
                              () => tempMaxCampusDistanceKm = distance,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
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
                    const Text(
                      'Filtres colocation',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _buildFilterChoice(
                          label: 'Tous',
                          isSelected: tempRoommateCount == null,
                          onTap: () => setModalState(() => tempRoommateCount = null),
                        ),
                        ...[1, 2, 3, 4].map(
                          (count) => _buildFilterChoice(
                            label: '$count+ coloc',
                            isSelected: tempRoommateCount == count,
                            onTap: () => setModalState(
                              () => tempRoommateCount = count,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _buildFilterChoice(
                          label: 'Mixte',
                          isSelected: tempPreferredGender == 'any',
                          onTap: () => setModalState(
                            () => tempPreferredGender = 'any',
                          ),
                        ),
                        _buildFilterChoice(
                          label: 'Garcons',
                          isSelected: tempPreferredGender == 'male',
                          onTap: () => setModalState(
                            () => tempPreferredGender = 'male',
                          ),
                        ),
                        _buildFilterChoice(
                          label: 'Filles',
                          isSelected: tempPreferredGender == 'female',
                          onTap: () => setModalState(
                            () => tempPreferredGender = 'female',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Non-fumeur uniquement',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      value: tempNonSmokingOnly,
                      activeColor: PropertyUiConstants.primaryColor,
                      onChanged: (value) {
                        setModalState(() => tempNonSmokingOnly = value);
                      },
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Trier par',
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
                        (PropertySort.relevance, 'Pertinence'),
                        (PropertySort.priceLowToHigh, 'Prix croissant'),
                        (PropertySort.priceHighToLow, 'Prix decroissant'),
                        (PropertySort.distanceToCampus, 'Distance'),
                        (PropertySort.topRated, 'Note'),
                      ].map((entry) {
                        return _buildFilterChoice(
                          label: entry.$2,
                          isSelected: tempSortBy == entry.$1,
                          onTap: () => setModalState(() => tempSortBy = entry.$1),
                        );
                      }).toList(),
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
                                _pendingMapBounds = null;
                              });
                              widget.onApplyFilter?.call(const PropertyFilter());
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
                            onPressed: () async {
                              if (tempStartDate != null &&
                                  tempEndDate != null &&
                                  tempStartDate!.isAfter(tempEndDate!)) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'La date d’entrée doit précéder la date de sortie',
                                    ),
                                  ),
                                );
                                return;
                              }

                              final nextFilter = _filter.copyWith(
                                selectedCity: tempCity,
                                clearSelectedCity: tempCity == null,
                                selectedFilterType: tempType,
                                clearSelectedFilterType: tempType == null,
                                minPrice: tempMinPrice,
                                maxPrice: tempMaxPrice,
                                minRooms: tempMinRooms,
                                minRating: tempMinRating,
                                availableNowOnly: tempAvailableNowOnly,
                                startDate: tempStartDate,
                                clearStartDate: tempStartDate == null,
                                endDate: tempEndDate,
                                clearEndDate: tempEndDate == null,
                                maxCampusDistanceKm: tempMaxCampusDistanceKm,
                                clearMaxCampusDistanceKm:
                                    tempMaxCampusDistanceKm == null,
                                requiredAmenities: tempAmenities,
                                roommateCount: tempRoommateCount,
                                clearRoommateCount: tempRoommateCount == null,
                                preferredGender: tempPreferredGender,
                                nonSmokingOnly: tempNonSmokingOnly,
                                sortBy: tempSortBy,
                              );
                              setState(() {
                                _filter = nextFilter;
                              });
                              await widget.onApplyFilter?.call(nextFilter);
                              if (!context.mounted) return;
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

  Widget _buildDateSelector({
    required String label,
    required DateTime? value,
    required Future<void> Function() onTap,
    VoidCallback? onClear,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE1E8F7)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_today_rounded,
              size: 18,
              color: PropertyUiConstants.primaryColor,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value == null ? 'Aucune date choisie' : _formatDate(value),
                    style: const TextStyle(
                      color: PropertyUiConstants.textGrey,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            if (onClear != null)
              IconButton(
                onPressed: onClear,
                icon: const Icon(Icons.close_rounded),
              ),
          ],
        ),
      ),
    );
  }

  Future<DateTime?> _pickDate(DateTime? initialDate) {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
      initialDate: initialDate ?? now,
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final results = filteredProduits;
    final suggestions = _searchSuggestions;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 2),
            _buildTopBar(),
            const SizedBox(height: 22),
            _buildHeader(),
            const SizedBox(height: 20),
            _buildSearchBar(),
            if (suggestions.isNotEmpty) ...[
              const SizedBox(height: 12),
              _buildSearchSuggestions(suggestions),
            ],
            const SizedBox(height: 16),
            _buildCategories(),
            const SizedBox(height: 18),
            _buildSectionTitle(results.length),
            const SizedBox(height: 14),
            Expanded(
              child: Container(
                width: double.infinity,
                color: Colors.white,
                child: results.isEmpty
                    ? _buildEmptyState()
                    : _showMapView
                    ? _buildMapResults(results)
                    : _buildGridResults(results),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<String> get _searchSuggestions {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) {
      return const [];
    }

    final values = <String>{
      ...widget.produits.map((property) => property.nom),
      ...widget.produits.map((property) => property.lieu),
      ...widget.produits.map((property) => property.address ?? ''),
    };

    return values
        .where((value) => value.trim().isNotEmpty)
        .where((value) => value.toLowerCase().contains(query))
        .take(6)
        .toList();
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          const SizedBox(width: 48, height: 48),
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
                borderRadius: BorderRadius.circular(14),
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
          SizedBox(
            height: 44,
            width: 44,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.asset('assets/logo.jpeg', fit: BoxFit.cover),
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconBox({required Widget child}) {
    return SizedBox(
      height: 48,
      width: 48,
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
          onSubmitted: (value) async {
            final query = value.trim();
            if (query.isNotEmpty) {
              await widget.onSearchCommitted?.call(query);
            }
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
                      _buildSearchAction(
                        icon: _showMapView
                            ? Icons.view_list_rounded
                            : Icons.map_outlined,
                        onTap: () {
                          setState(() {
                            _showMapView = !_showMapView;
                            _selectedMapProperty = null;
                          });
                        },
                      ),
                      const SizedBox(width: 8),
                      _buildSearchAction(
                        icon: Icons.tune_rounded,
                        onTap: _openFilterSheet,
                      ),
                      const SizedBox(width: 10),
                    ],
                  )
                : SizedBox(
                    width: 104,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        _buildSearchAction(
                          icon: _showMapView
                              ? Icons.view_list_rounded
                              : Icons.map_outlined,
                          onTap: () {
                            setState(() {
                              _showMapView = !_showMapView;
                              _selectedMapProperty = null;
                            });
                          },
                        ),
                        const SizedBox(width: 8),
                        _buildSearchAction(
                          icon: Icons.tune_rounded,
                          onTap: _openFilterSheet,
                        ),
                        const SizedBox(width: 10),
                      ],
                    ),
                  ),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 18),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchSuggestions(List<String> suggestions) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          children: suggestions.map((suggestion) {
            return ListTile(
              dense: true,
              leading: const Icon(
                Icons.search_rounded,
                color: PropertyUiConstants.textGrey,
              ),
              title: Text(
                suggestion,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              onTap: () {
                _searchController.text = suggestion;
                setState(() {
                  _filter = _filter.copyWith(searchText: suggestion);
                });
                widget.onSearchCommitted?.call(suggestion);
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildSearchAction({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 38,
        width: 38,
        decoration: BoxDecoration(
          color: const Color(0xFFF1F4FF),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          icon,
          size: 20,
          color: PropertyUiConstants.primaryColor,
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

  Widget _buildGridResults(List<Property> results) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
      child: GridView.builder(
        physics: const BouncingScrollPhysics(),
        itemCount: results.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 14,
          mainAxisSpacing: 16,
          childAspectRatio: 1.02,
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
              widget.onPropertyOpened?.call(results[index]);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DetailsPage(property: results[index]),
                ),
              ).then((_) {
                setState(() {});
              });
            },
          );
        },
      ),
    );
  }

  Widget _buildMapResults(List<Property> results) {
    final mapProperties = results
        .where((property) => property.latitude != null && property.longitude != null)
        .toList();

    _fitMapToProperties(mapProperties);

    if (mapProperties.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Container(
            padding: const EdgeInsets.all(22),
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
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.map_outlined,
                  size: 42,
                  color: PropertyUiConstants.primaryColor,
                ),
                SizedBox(height: 12),
                Text(
                  'Aucun logement geolocalise disponible',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                    color: PropertyUiConstants.textDark,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Ajoute des coordonnees aux logements pour les voir sur la carte.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: PropertyUiConstants.textGrey,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Colors.white),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: SizedBox(
          height: 680,
          child: Stack(
            children: [
              Positioned.fill(
                child: Container(
                  color: Colors.white,
                  child: FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: LatLng(
                        mapProperties.first.latitude!,
                        mapProperties.first.longitude!,
                      ),
                      initialZoom: 11.5,
                      interactionOptions: const InteractionOptions(
                        flags: InteractiveFlag.all,
                      ),
                      onTap: (_, __) {
                        setState(() => _selectedMapProperty = null);
                      },
                      onPositionChanged: (position, hasGesture) {
                        if (!hasGesture || position.bounds == null) {
                          return;
                        }
                        setState(() {
                          _pendingMapBounds = position.bounds;
                        });
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://a.tile.openstreetmap.fr/hot/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.example.smartstay',
                      ),
                      MarkerLayer(
                        markers: mapProperties.map((property) {
                          return Marker(
                            point: LatLng(
                              property.latitude!,
                              property.longitude!,
                            ),
                            width: 76,
                            height: 78,
                            child: GestureDetector(
                              onTap: () => _focusPropertyOnMap(property),
                              child: _MapPricePin(
                                price: '${property.prix} dt',
                                selected:
                                    _selectedMapProperty?.logementId ==
                                    property.logementId,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 16,
                left: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.96),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.07),
                        blurRadius: 16,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F4FF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.map_outlined,
                          color: PropertyUiConstants.primaryColor,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Vue carte',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15.5,
                              color: PropertyUiConstants.textDark,
                            ),
                          ),
                          Text(
                            '${mapProperties.length} logement(s)',
                            style: const TextStyle(
                              color: PropertyUiConstants.textGrey,
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (_pendingMapBounds != null)
                Positioned(
                  top: 16,
                  right: 16,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final bounds = _pendingMapBounds;
                      if (bounds == null) return;
                      final nextFilter = _filter.copyWith(
                        minLat: bounds.south,
                        maxLat: bounds.north,
                        minLng: bounds.west,
                        maxLng: bounds.east,
                      );
                      setState(() {
                        _filter = nextFilter;
                        _pendingMapBounds = null;
                      });
                      await widget.onApplyFilter?.call(nextFilter);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: PropertyUiConstants.textDark,
                      elevation: 0,
                      side: const BorderSide(color: Color(0xFFE5EAF6)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: PropertyUiConstants.primaryColor,
                    ),
                    label: const Text(
                      'Chercher ici',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              Positioned(
                top: 84,
                left: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.96),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.touch_app_rounded,
                        size: 16,
                        color: PropertyUiConstants.primaryColor,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Clique sur un prix',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: PropertyUiConstants.textDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_selectedMapProperty != null)
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 14,
                  child: _MapPropertyCard(
                    property: _selectedMapProperty!,
                    onDetailsTap: () {
                      final property = _selectedMapProperty!;
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => DetailsPage(property: property),
                        ),
                      ).then((_) => setState(() {}));
                    },
                  ),
                ),
            ],
          ),
        ),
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

class _MapPricePin extends StatelessWidget {
  const _MapPricePin({
    required this.price,
    required this.selected,
  });

  final String price;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? PropertyUiConstants.primaryColor
                : Colors.white,
            borderRadius: BorderRadius.circular(999),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.14),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Text(
            price,
            style: TextStyle(
              color: selected ? Colors.white : PropertyUiConstants.textDark,
              fontWeight: FontWeight.w800,
              fontSize: 12.5,
            ),
          ),
        ),
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: selected
                ? PropertyUiConstants.primaryColor
                : Colors.white,
            borderRadius: const BorderRadius.only(
              bottomLeft: Radius.circular(4),
              bottomRight: Radius.circular(10),
              topLeft: Radius.circular(10),
              topRight: Radius.circular(10),
            ),
          ),
          transform: Matrix4.rotationZ(0.78),
        ),
      ],
    );
  }
}

class _MapPropertyCard extends StatelessWidget {
  const _MapPropertyCard({
    required this.property,
    required this.onDetailsTap,
  });

  final Property property;
  final VoidCallback onDetailsTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.10),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: property.imageUrl.trim().isNotEmpty
                ? Image.network(
                    property.imageUrl,
                    width: 88,
                    height: 88,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _fallbackImage(),
                  )
                : _fallbackImage(),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  property.nom,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16.5,
                    color: PropertyUiConstants.textDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  property.lieu,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: PropertyUiConstants.textGrey,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${property.prix} dt / mois',
                  style: const TextStyle(
                    color: PropertyUiConstants.primaryColor,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  property.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: PropertyUiConstants.textGrey,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 40,
                  child: ElevatedButton(
                    onPressed: onDetailsTap,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: PropertyUiConstants.primaryColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Voir details',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _fallbackImage() {
    return Container(
      width: 88,
      height: 88,
      color: const Color(0xFFF1F4FF),
      alignment: Alignment.center,
      child: const Icon(
        Icons.home_work_rounded,
        color: PropertyUiConstants.primaryColor,
      ),
    );
  }
}
