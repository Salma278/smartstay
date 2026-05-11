import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:smartstay/services/logement/filter_properties_use_case.dart';
import 'package:smartstay/views/home/property.dart';
import 'package:smartstay/views/home/property_details_page.dart';
import 'package:smartstay/views/home/property_filter.dart';
import 'package:smartstay/views/colocation/colocation_details_page.dart';
import 'package:smartstay/widgets/cards/property_card.dart';
import 'package:smartstay/widgets/cards/property_ui_constants.dart';
import 'package:smartstay/core/constants/app_color.dart';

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
  static const int _pageSize = 8;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final FilterPropertiesUseCase _filterPropertiesUseCase =
      FilterPropertiesUseCase();
  final MapController _mapController = MapController();
  final ScrollController _resultsScrollController = ScrollController();

  late PropertyFilter _filter;
  bool _isRefreshing = false;
  bool _showMapView = false;
  bool _collapseHomeHeader = false;
  Property? _selectedMapProperty;
  LatLngBounds? _pendingMapBounds;
  bool _hasFittedMap = false;
  int _visibleCount = _pageSize;

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
    _searchController.text = widget.initialFilter.searchText;
    _resultsScrollController.addListener(_handleResultsScroll);
    _searchFocusNode.addListener(() {
      if (!mounted) return;
      setState(() {});
    });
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
      _visibleCount = _pageSize;
    }
  }

  List<Property> get filteredProduits {
    return _filterPropertiesUseCase(widget.produits, _filter);
  }

  @override
  void dispose() {
    _resultsScrollController
      ..removeListener(_handleResultsScroll)
      ..dispose();
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _handleResultsScroll() {
    if (!_resultsScrollController.hasClients || _showMapView) return;
    final position = _resultsScrollController.position;
    final shouldCollapse = position.pixels > 24;
    if (shouldCollapse != _collapseHomeHeader && mounted) {
      setState(() => _collapseHomeHeader = shouldCollapse);
    }
    if (position.pixels + 280 < position.maxScrollExtent) return;

    final total = filteredProduits.length;
    if (_visibleCount >= total) return;

    setState(() {
      _visibleCount = (_visibleCount + _pageSize).clamp(_pageSize, total);
    });
  }

  void _resetPagination() {
    _visibleCount = _pageSize;
  }

  void _resetMapForFilter(
    PropertyFilter filter, {
    bool showMapWhenPossible = false,
  }) {
    _hasFittedMap = false;
    _selectedMapProperty = null;
    _pendingMapBounds = null;

    if (!showMapWhenPossible) return;
    final hasMapResults = _filterPropertiesUseCase(widget.produits, filter).any(
      (property) => property.latitude != null && property.longitude != null,
    );
    if (hasMapResults) {
      _showMapView = true;
    }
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
        .where(
          (property) => property.latitude != null && property.longitude != null,
        )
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
            padding: const AppSpacingInsets.fromLTRB(48, 72, 48, 130),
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

    _mapController.move(LatLng(property.latitude!, property.longitude!), 13.8);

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
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: AppSpacingInsets.only(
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
                      style: AppTextStyles.style(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: PropertyUiConstants.textDark,
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Ville',
                      style: AppTextStyles.style(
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
                      style: AppTextStyles.style(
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
                      contentPadding: AppSpacingInsets.zero,
                      title: const Text(
                        'Disponible maintenant',
                        style: AppTextStyles.style(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      value: tempAvailableNowOnly,
                      activeThumbColor: PropertyUiConstants.primaryColor,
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
                      style: const AppTextStyles.style(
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
                      style: const AppTextStyles.style(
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
                      style: const AppTextStyles.style(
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
                      style: AppTextStyles.style(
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
                      style: AppTextStyles.style(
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
                      style: const AppTextStyles.style(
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
                      style: AppTextStyles.style(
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
                          onTap: () =>
                              setModalState(() => tempRoommateCount = null),
                        ),
                        ...[1, 2, 3, 4].map(
                          (count) => _buildFilterChoice(
                            label: '$count+ coloc',
                            isSelected: tempRoommateCount == count,
                            onTap: () =>
                                setModalState(() => tempRoommateCount = count),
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
                          onTap: () =>
                              setModalState(() => tempPreferredGender = 'any'),
                        ),
                        _buildFilterChoice(
                          label: 'Garcons',
                          isSelected: tempPreferredGender == 'male',
                          onTap: () =>
                              setModalState(() => tempPreferredGender = 'male'),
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
                      contentPadding: AppSpacingInsets.zero,
                      title: const Text(
                        'Non-fumeur uniquement',
                        style: AppTextStyles.style(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      value: tempNonSmokingOnly,
                      activeThumbColor: PropertyUiConstants.primaryColor,
                      onChanged: (value) {
                        setModalState(() => tempNonSmokingOnly = value);
                      },
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Trier par',
                      style: AppTextStyles.style(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children:
                          [
                            (PropertySort.relevance, 'Pertinence'),
                            (PropertySort.priceLowToHigh, 'Prix croissant'),
                            (PropertySort.priceHighToLow, 'Prix decroissant'),
                            (PropertySort.distanceToCampus, 'Distance'),
                            (PropertySort.topRated, 'Note'),
                          ].map((entry) {
                            return _buildFilterChoice(
                              label: entry.$2,
                              isSelected: tempSortBy == entry.$1,
                              onTap: () =>
                                  setModalState(() => tempSortBy = entry.$1),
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
                                _resetPagination();
                              });
                              widget.onApplyFilter?.call(
                                const PropertyFilter(),
                              );
                              Navigator.pop(context);
                            },
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                              shape: RoundedRectangleBorder(
                                borderRadius: AppRadius.circular(16),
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
                                _resetPagination();
                                _resetMapForFilter(
                                  nextFilter,
                                  showMapWhenPossible: true,
                                );
                              });
                              Navigator.pop(context);
                              await widget.onApplyFilter?.call(nextFilter);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: PropertyUiConstants.primaryColor,
                              minimumSize: const Size.fromHeight(52),
                              shape: RoundedRectangleBorder(
                                borderRadius: AppRadius.circular(16),
                              ),
                            ),
                            child: const Text(
                              'Appliquer',
                              style: AppTextStyles.style(
                                color: AppColors.white,
                              ),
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
        padding: const AppSpacingInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? PropertyUiConstants.primaryColor
              : AppColors.grey.shade100,
          borderRadius: AppRadius.circular(14),
        ),
        child: Text(
          label,
          style: AppTextStyles.style(
            color: isSelected ? AppColors.white : AppColors.black87,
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
      borderRadius: AppRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const AppSpacingInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.grey.shade50,
          borderRadius: AppRadius.circular(16),
          border: Border.all(color: AppColors.hexFFE1E8F7),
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
                    style: const AppTextStyles.style(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value == null ? 'Aucune date choisie' : _formatDate(value),
                    style: const AppTextStyles.style(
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
    final isKeyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;
    final compactForKeyboard = isKeyboardOpen || _searchFocusNode.hasFocus;

    if (compactForKeyboard) {
      return Scaffold(
        backgroundColor: AppColors.hexFFF6F8FC,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              const SizedBox(height: 2),
              _buildTopBar(),
              const SizedBox(height: 10),
              _buildSearchBar(),
              const SizedBox(height: 10),
              Expanded(
                child: suggestions.isEmpty
                    ? const SizedBox.shrink()
                    : SingleChildScrollView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const AppSpacingInsets.only(bottom: 12),
                        child: _buildSearchSuggestions(suggestions),
                      ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.hexFFF6F8FC,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 2),
            _buildTopBar(),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              child: compactForKeyboard
                  ? Column(
                      key: const ValueKey('keyboard_home_header'),
                      children: [
                        const SizedBox(height: 10),
                        _buildSearchBar(),
                        const SizedBox(height: 10),
                      ],
                    )
                  : _collapseHomeHeader
                  ? const SizedBox.shrink()
                  : Column(
                      key: const ValueKey('expanded_home_header'),
                      children: [
                        const SizedBox(height: 20),
                        _buildHeader(),
                        const SizedBox(height: 16),
                        _buildSearchBar(),
                        if (suggestions.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          _buildSearchSuggestions(suggestions),
                        ],
                        const SizedBox(height: 16),
                        _buildCategories(),
                        const SizedBox(height: 14),
                        _buildSortChips(),
                        const SizedBox(height: 14),
                      ],
                    ),
            ),
            if (!compactForKeyboard) ...[
              _buildSectionTitle(results.length),
              const SizedBox(height: 14),
            ],
            Expanded(
              child: Container(
                width: double.infinity,
                color: AppColors.hexFFF6F8FC,
                child: _isRefreshing && results.isEmpty
                    ? _buildSkeletonList()
                    : results.isEmpty
                    ? _buildEmptyState()
                    : _showMapView
                    ? _buildMapResults(results)
                    : _buildListResults(results),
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
      padding: const AppSpacingInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          const SizedBox(width: 48, height: 48),
          const Spacer(),
          const Text(
            'Accueil',
            style: AppTextStyles.style(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: PropertyUiConstants.textDark,
            ),
          ),
          const Spacer(),
          if (widget.onRefresh != null) ...[
            _iconBox(
              child: InkWell(
                borderRadius: AppRadius.circular(14),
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
              borderRadius: AppRadius.circular(14),
              child: Image.asset('assets/logo.jpeg', fit: BoxFit.cover),
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconBox({required Widget child}) {
    return SizedBox(height: 48, width: 48, child: child);
  }

  Widget _buildHeader() {
    return const Padding(
      padding: AppSpacingInsets.symmetric(horizontal: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Trouvez votre logement ideal',
            style: AppTextStyles.style(
              fontSize: 31,
              fontWeight: FontWeight.w900,
              color: PropertyUiConstants.textDark,
              height: 1.15,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Explorez des studios, appartements et colocations en quelques secondes.',
            style: AppTextStyles.style(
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
      padding: const AppSpacingInsets.symmetric(horizontal: 18),
      child: Container(
        height: 64,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: AppRadius.circular(20),
          boxShadow: [
            AppShadows.custom(
              color: AppColors.black.withValues(alpha: 0.05),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: TextField(
          focusNode: _searchFocusNode,
          controller: _searchController,
          onChanged: (value) {
            final nextFilter = _filter.copyWith(searchText: value);
            setState(() {
              _filter = nextFilter;
              _resetPagination();
              _resetMapForFilter(nextFilter);
            });
          },
          onSubmitted: (value) async {
            final query = value.trim();
            if (query.isNotEmpty) {
              await widget.onSearchCommitted?.call(query);
            }
          },
          decoration: InputDecoration(
            hintText: 'Rechercher ville, logement, quartier...',
            hintStyle: AppTextStyles.style(
              color: AppColors.grey.shade400,
              fontWeight: FontWeight.w500,
            ),
            prefixIcon: Icon(
              Icons.search_rounded,
              color: AppColors.grey.shade500,
            ),
            suffixIcon: Padding(
              padding: const AppSpacingInsets.only(right: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_searchController.text.isNotEmpty)
                    IconButton(
                      onPressed: () {
                        _searchController.clear();
                        final nextFilter = _filter.copyWith(searchText: '');
                        setState(() {
                          _filter = nextFilter;
                          _resetPagination();
                          _resetMapForFilter(nextFilter);
                        });
                      },
                      icon: Icon(
                        Icons.close_rounded,
                        color: AppColors.grey.shade500,
                      ),
                    ),
                  _buildSearchPillAction(
                    icon: Icons.tune_rounded,
                    label: 'Filtres',
                    selected: false,
                    onTap: _openFilterSheet,
                  ),
                  const SizedBox(width: 6),
                  _buildSearchPillAction(
                    icon: _showMapView
                        ? Icons.view_list_rounded
                        : Icons.map_outlined,
                    label: _showMapView ? 'Liste' : 'Carte',
                    selected: _showMapView,
                    onTap: () {
                      setState(() {
                        _showMapView = !_showMapView;
                        _selectedMapProperty = null;
                        if (_showMapView) {
                          _hasFittedMap = false;
                          _pendingMapBounds = null;
                        }
                      });
                    },
                  ),
                ],
              ),
            ),
            border: InputBorder.none,
            contentPadding: const AppSpacingInsets.symmetric(vertical: 20),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchSuggestions(List<String> suggestions) {
    return Padding(
      padding: const AppSpacingInsets.symmetric(horizontal: 18),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: AppRadius.circular(18),
          boxShadow: [
            AppShadows.custom(
              color: AppColors.black.withValues(alpha: 0.04),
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
                style: const AppTextStyles.style(fontWeight: FontWeight.w600),
              ),
              onTap: () {
                _searchController.text = suggestion;
                setState(() {
                  _filter = _filter.copyWith(searchText: suggestion);
                  _resetPagination();
                });
                widget.onSearchCommitted?.call(suggestion);
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildSearchPillAction({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: AppRadius.circular(999),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const AppSpacingInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? PropertyUiConstants.primaryColor
              : AppColors.hexFFF1F4FF,
          borderRadius: AppRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected
                  ? AppColors.white
                  : PropertyUiConstants.primaryColor,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: AppTextStyles.style(
                color: selected
                    ? AppColors.white
                    : PropertyUiConstants.primaryColor,
                fontWeight: FontWeight.w700,
                fontSize: 11.8,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSortChips() {
    final sorts = [
      (PropertySort.relevance, 'Pertinence'),
      (PropertySort.priceLowToHigh, 'Prix'),
      (PropertySort.distanceToCampus, 'Distance'),
      (PropertySort.topRated, 'Note'),
    ];

    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const AppSpacingInsets.symmetric(horizontal: 18),
        itemCount: sorts.length,
        separatorBuilder: (_, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final current = sorts[index];
          final selected = _filter.sortBy == current.$1;
          return GestureDetector(
            onTap: () {
              setState(() {
                _filter = _filter.copyWith(sortBy: current.$1);
                _resetPagination();
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const AppSpacingInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: selected ? AppColors.hexFFE8EFFF : AppColors.white,
                borderRadius: AppRadius.circular(999),
                border: Border.all(
                  color: selected
                      ? AppColors.hexFFBFD0FF
                      : AppColors.hexFFE3E8F3,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    current.$1 == PropertySort.priceLowToHigh
                        ? Icons.payments_outlined
                        : current.$1 == PropertySort.distanceToCampus
                        ? Icons.route_rounded
                        : current.$1 == PropertySort.topRated
                        ? Icons.star_rounded
                        : Icons.auto_awesome_rounded,
                    size: 15,
                    color: selected
                        ? PropertyUiConstants.primaryColor
                        : AppColors.hexFF64748B,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    current.$2,
                    style: AppTextStyles.style(
                      color: selected
                          ? PropertyUiConstants.primaryColor
                          : AppColors.hexFF475569,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCategories() {
    return SizedBox(
      height: 46,
      child: ListView.separated(
        padding: const AppSpacingInsets.symmetric(horizontal: 18),
        scrollDirection: Axis.horizontal,
        itemCount: PropertyUiConstants.categories.length,
        separatorBuilder: (context, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final category = PropertyUiConstants.categories[index];
          final isSelected = _filter.selectedCategory == category;

          return GestureDetector(
            onTap: () {
              _searchController.clear();
              final nextFilter = _filter.copyWith(
                searchText: '',
                selectedCategory: category,
                selectedFilterType: category == 'All' ? null : category,
                clearSelectedFilterType: category == 'All',
                selectedCity: null,
                clearSelectedCity: true,
                minPrice: 0,
                maxPrice: 1000,
                minRooms: 0,
                minRating: 0,
                availableNowOnly: false,
                clearStartDate: true,
                clearEndDate: true,
                clearMinLat: true,
                clearMaxLat: true,
                clearMinLng: true,
                clearMaxLng: true,
                clearMaxCampusDistanceKm: true,
                requiredAmenities: const [],
                roommateCount: null,
                clearRoommateCount: true,
                preferredGender: 'any',
                nonSmokingOnly: false,
              );
              setState(() {
                _filter = nextFilter;
                _resetPagination();
                _resetMapForFilter(nextFilter);
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: const AppSpacingInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(
                color: isSelected
                    ? PropertyUiConstants.primaryColor
                    : AppColors.white,
                borderRadius: AppRadius.circular(14),
                boxShadow: [
                  AppShadows.custom(
                    color: isSelected
                        ? PropertyUiConstants.primaryColor.withValues(
                            alpha: 0.22,
                          )
                        : AppColors.black.withValues(alpha: 0.03),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  category == 'All' ? 'Tous' : category,
                  style: AppTextStyles.style(
                    color: isSelected ? AppColors.white : AppColors.hexFF707070,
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
      padding: const AppSpacingInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          const Flexible(
            child: Text(
              'Logements populaires',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.style(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: PropertyUiConstants.textDark,
              ),
            ),
          ),
          const SizedBox(width: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$count logement(s)',
              textAlign: TextAlign.right,
              maxLines: 1,
              style: const AppTextStyles.style(
                color: PropertyUiConstants.textGrey,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListResults(List<Property> results) {
    final visible = results
        .take(_visibleCount.clamp(0, results.length))
        .toList();

    return ListView.separated(
      controller: _resultsScrollController,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const BouncingScrollPhysics(),
      padding: const AppSpacingInsets.fromLTRB(18, 0, 18, 20),
      itemCount: visible.length + (visible.length < results.length ? 1 : 0),
      separatorBuilder: (_, index) => const SizedBox(height: 14),
      itemBuilder: (context, index) {
        if (index >= visible.length) {
          return const Padding(
            padding: AppSpacingInsets.symmetric(vertical: 8),
            child: Center(
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              ),
            ),
          );
        }

        final property = visible[index];
        return PropertyCard(
          property: property,
          primaryColor: PropertyUiConstants.primaryColor,
          onFavoriteTap: () {
            widget.onFavoriteTap(property);
            setState(() {});
          },
          onTap: () {
            widget.onPropertyOpened?.call(property);
            final route =
                property.isColocationPost && property.colocationPostId != null
                ? MaterialPageRoute(
                    builder: (_) => ColocationDetailsPage(
                      postId: property.colocationPostId!,
                    ),
                  )
                : MaterialPageRoute(
                    builder: (_) => DetailsPage(property: property),
                  );
            Navigator.push(context, route).then((_) {
              setState(() {});
            });
          },
        );
      },
    );
  }

  Widget _buildSkeletonList() {
    return ListView.separated(
      padding: const AppSpacingInsets.fromLTRB(18, 0, 18, 20),
      itemCount: 4,
      separatorBuilder: (_, index) => const SizedBox(height: 14),
      itemBuilder: (_, index) {
        return Container(
          height: 316,
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: AppRadius.circular(20),
            boxShadow: [
              AppShadows.custom(
                color: AppColors.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                height: 220,
                decoration: BoxDecoration(
                  color: AppColors.hexFFE7EDF7,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const AppSpacingInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 180,
                        height: 12,
                        decoration: BoxDecoration(
                          color: AppColors.hexFFE7EDF7,
                          borderRadius: AppRadius.circular(8),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: 130,
                        height: 10,
                        decoration: BoxDecoration(
                          color: AppColors.hexFFE7EDF7,
                          borderRadius: AppRadius.circular(8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMapResults(List<Property> results) {
    final mapProperties = results
        .where(
          (property) => property.latitude != null && property.longitude != null,
        )
        .toList();

    _fitMapToProperties(mapProperties);

    if (mapProperties.isEmpty) {
      return Center(
        child: Padding(
          padding: const AppSpacingInsets.symmetric(horizontal: 28),
          child: Container(
            padding: const AppSpacingInsets.all(22),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: AppRadius.circular(22),
              boxShadow: [
                AppShadows.custom(
                  color: AppColors.black.withValues(alpha: 0.04),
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
                  style: AppTextStyles.style(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                    color: PropertyUiConstants.textDark,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Ajoute des coordonnees aux logements pour les voir sur la carte.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.style(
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
      padding: const AppSpacingInsets.fromLTRB(18, 0, 18, 16),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: AppRadius.circular(28),
          border: Border.all(color: AppColors.white),
          boxShadow: [
            AppShadows.custom(
              color: AppColors.black.withValues(alpha: 0.05),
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
                  color: AppColors.white,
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
                      onTap: (_, point) {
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
                  padding: const AppSpacingInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.white.withValues(alpha: 0.96),
                    borderRadius: AppRadius.circular(18),
                    boxShadow: [
                      AppShadows.custom(
                        color: AppColors.black.withValues(alpha: 0.07),
                        blurRadius: 16,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const AppSpacingInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.hexFFF1F4FF,
                          borderRadius: AppRadius.circular(12),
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
                            style: AppTextStyles.style(
                              fontWeight: FontWeight.w800,
                              fontSize: 15.5,
                              color: PropertyUiConstants.textDark,
                            ),
                          ),
                          Text(
                            '${mapProperties.length} logement(s)',
                            style: const AppTextStyles.style(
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
                        _resetPagination();
                        _resetMapForFilter(nextFilter);
                      });
                      await widget.onApplyFilter?.call(nextFilter);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.white,
                      foregroundColor: PropertyUiConstants.textDark,
                      elevation: 0,
                      side: const BorderSide(color: AppColors.hexFFE5EAF6),
                      padding: const AppSpacingInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: PropertyUiConstants.primaryColor,
                    ),
                    label: const Text(
                      'Chercher ici',
                      style: AppTextStyles.style(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              Positioned(
                top: 84,
                left: 16,
                child: Container(
                  padding: const AppSpacingInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.white.withValues(alpha: 0.96),
                    borderRadius: AppRadius.circular(14),
                    boxShadow: [
                      AppShadows.custom(
                        color: AppColors.black.withValues(alpha: 0.08),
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
                        style: AppTextStyles.style(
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxHeight < 190;

        return Center(
          child: Container(
            margin: const AppSpacingInsets.symmetric(horizontal: 30),
            padding: AppSpacingInsets.symmetric(
              horizontal: 20,
              vertical: isCompact ? 18 : 28,
            ),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: AppRadius.circular(22),
              boxShadow: [
                AppShadows.custom(
                  color: AppColors.black.withValues(alpha: 0.04),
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
                  size: isCompact ? 38 : 46,
                  color: AppColors.grey.shade400,
                ),
                SizedBox(height: isCompact ? 10 : 14),
                const Text(
                  'Aucun logement trouve',
                  style: AppTextStyles.style(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: PropertyUiConstants.textDark,
                  ),
                ),
                SizedBox(height: isCompact ? 6 : 8),
                const Text(
                  'Essayez un autre mot-cle ou une autre categorie.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.style(
                    fontSize: 13,
                    color: PropertyUiConstants.textGrey,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MapPricePin extends StatelessWidget {
  const _MapPricePin({required this.price, required this.selected});

  final String price;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const AppSpacingInsets.symmetric(
            horizontal: 12,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: selected
                ? PropertyUiConstants.primaryColor
                : AppColors.white,
            borderRadius: AppRadius.circular(999),
            boxShadow: [
              AppShadows.custom(
                color: AppColors.black.withValues(alpha: 0.14),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Text(
            price,
            style: AppTextStyles.style(
              color: selected ? AppColors.white : PropertyUiConstants.textDark,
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
                : AppColors.white,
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
  const _MapPropertyCard({required this.property, required this.onDetailsTap});

  final Property property;
  final VoidCallback onDetailsTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const AppSpacingInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(22),
        boxShadow: [
          AppShadows.custom(
            color: AppColors.black.withValues(alpha: 0.10),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: AppRadius.circular(16),
            child: property.imageUrl.trim().isNotEmpty
                ? Image.network(
                    property.imageUrl,
                    width: 88,
                    height: 88,
                    fit: BoxFit.cover,
                    errorBuilder: (_, error, stackTrace) => _fallbackImage(),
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
                  style: const AppTextStyles.style(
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
                  style: const AppTextStyles.style(
                    color: PropertyUiConstants.textGrey,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${property.prix} dt / mois',
                  style: const AppTextStyles.style(
                    color: PropertyUiConstants.primaryColor,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  property.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const AppTextStyles.style(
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
                        borderRadius: AppRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Voir details',
                      style: AppTextStyles.style(
                        color: AppColors.white,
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
      color: AppColors.hexFFF1F4FF,
      alignment: Alignment.center,
      child: const Icon(
        Icons.home_work_rounded,
        color: PropertyUiConstants.primaryColor,
      ),
    );
  }
}
