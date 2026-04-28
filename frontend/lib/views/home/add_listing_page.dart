import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/auth_flow.dart';
import 'package:smartstay/core/utils/image_picker_service.dart';
import 'package:smartstay/core/utils/picked_image_data.dart';
import 'package:smartstay/views/navigation/navigator_screen.dart';

import '../../core/constants/app_color.dart';

class AddListingPage extends StatefulWidget {
  const AddListingPage({super.key});

  @override
  State<AddListingPage> createState() => _AddListingPageState();
}

class _AddListingPageState extends State<AddListingPage> {
  static const int _totalSteps = 5;
  static const List<String> _stepLabels = [
    'Principales',
    'Localisation',
    'Details',
    'Regles',
    'Photos',
  ];

  final _createOwnerListingUseCase =
      InjectionContainer.I.ownerListing.createOwnerListingUseCase;
  final MapController _mapController = MapController();

  bool _loading = false;
  int _currentStep = 0;

  final _titleCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _roomsCtrl = TextEditingController();
  final _roommatesCtrl = TextEditingController();
  final _distanceCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _ruleCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _availableFromCtrl = TextEditingController();
  final _availableToCtrl = TextEditingController();

  bool _availableNow = true;
  bool _smokingAllowed = false;
  bool _petsAllowed = false;

  String _housingType = 'Studio';
  String _preferredGender = 'any';

  String? _selectedWilaya;
  String? _selectedCity;
  double? _latitude;
  double? _longitude;

  final List<PickedImageData> _pickedImages = [];
  final Set<String> _selectedEquipments = {'WiFi', 'Climatisation'};
  final Set<String> _selectedRules = {'Non fumeur'};
  final Set<String> _selectedInterests = {'Universite / Faculte'};
  final List<String> _customRules = [];

  final List<_AddressSuggestion> _addressSuggestions = [];
  Timer? _addressDebounce;
  bool _searchingAddress = false;

  static const List<String> _equipmentsCatalog = [
    'WiFi',
    'Parking',
    'Ascenseur',
    'Balcon',
    'Meuble',
    'Cuisine equipee',
    'Climatisation',
    'Chauffage',
    'Machine a laver',
    'Securite',
  ];

  static const List<String> _rulesCatalog = [
    'Non fumeur',
    'Pas danimaux',
    'Heures calmes',
  ];

  static const List<String> _nearbyCatalog = [
    'Universite / Faculte',
    'Transport',
    'Supermarche',
    'Cafe / Restaurant',
    'Salle de sport',
    'Pharmacie',
  ];

  static const Map<String, List<String>> _tunisiaCities = {
    'Ariana': ['Ariana Ville', 'Raoued', 'Sidi Thabet', 'Soukra', 'Mnihla'],
    'Beja': ['Beja', 'Testour', 'Medjez El Bab', 'Nefza', 'Teboursouk'],
    'Ben Arous': ['Ben Arous', 'Hammam Lif', 'Mourouj', 'Rades', 'Ezzahra'],
    'Bizerte': [
      'Bizerte',
      'Menzel Bourguiba',
      'Mateur',
      'Ras Jebel',
      'Sejnane',
    ],
    'Gabes': ['Gabes', 'Mareth', 'Metouia', 'El Hamma', 'Ghannouche'],
    'Gafsa': ['Gafsa', 'Metlaoui', 'Redeyef', 'Mdhilla', 'El Ksar'],
    'Jendouba': ['Jendouba', 'Tabarka', 'Ain Draham', 'Fernana', 'Bou Salem'],
    'Kairouan': ['Kairouan', 'Haffouz', 'Sbikha', 'Oueslatia', 'Chebika'],
    'Kasserine': ['Kasserine', 'Sbeitla', 'Ferianna', 'Thala', 'Ezzouhour'],
    'Kebili': ['Kebili', 'Douz', 'Souk Lahad', 'El Faouar'],
    'Kef': ['Le Kef', 'Dahmani', 'Jerissa', 'Sakiet Sidi Youssef', 'Touiref'],
    'Mahdia': ['Mahdia', 'El Jem', 'Ksour Essef', 'Chebba', 'Ouled Chamekh'],
    'Manouba': ['Manouba', 'Douar Hicher', 'Den Den', 'Oued Ellil', 'Tebourba'],
    'Medenine': [
      'Medenine',
      'Djerba Houmt Souk',
      'Zarzis',
      'Ben Guerdane',
      'Djerba Midoun',
    ],
    'Monastir': ['Monastir', 'Beni Hassen', 'Jammel', 'Ksar Hellal', 'Moknine'],
    'Nabeul': ['Nabeul', 'Hammamet', 'Kelibia', 'Korba', 'Menzel Temime'],
    'Sfax': ['Sfax Ville', 'Sakiet Ezzit', 'Sakiet Eddaier', 'Thyna', 'Mahrès'],
    'Sidi Bouzid': ['Sidi Bouzid', 'Regueb', 'Meknassy', 'Jilma', 'Cebbala'],
    'Siliana': ['Siliana', 'Makthar', 'Bou Arada', 'Gaafour', 'Le Krib'],
    'Sousse': ['Sousse Ville', 'Akouda', 'Hammam Sousse', 'Msaken', 'Enfidha'],
    'Tataouine': ['Tataouine', 'Ghomrassen', 'Remada', 'Bir Lahmar'],
    'Tozeur': ['Tozeur', 'Nefta', 'Degache', 'Hazoua'],
    'Tunis': [
      'Bab Souika',
      'El Menzah',
      'Lac 1',
      'Lac 2',
      'La Marsa',
      'Carthage',
    ],
    'Zaghouan': ['Zaghouan', 'El Fahs', 'Nadhour', 'Bir Mcherga', 'Zriba'],
  };

  @override
  void dispose() {
    _titleCtrl.dispose();
    _priceCtrl.dispose();
    _roomsCtrl.dispose();
    _roommatesCtrl.dispose();
    _distanceCtrl.dispose();
    _descCtrl.dispose();
    _ruleCtrl.dispose();
    _addressCtrl.dispose();
    _availableFromCtrl.dispose();
    _availableToCtrl.dispose();
    _addressDebounce?.cancel();
    super.dispose();
  }

  void _snack(String msg) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.circular(14)),
      ),
    );
  }

  String _formatDate(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }

  Future<void> _pickDate(TextEditingController controller) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
      locale: const Locale('fr', 'FR'),
    );

    if (picked == null || !mounted) return;
    setState(() {
      controller.text = _formatDate(picked);
    });
  }

  Future<void> _pickListingImages() async {
    if (_loading) return;

    final picked = await pickMultipleImages();
    if (picked.isEmpty || !mounted) return;

    setState(() {
      for (final image in picked) {
        final alreadyExists = _pickedImages.any(
          (existing) =>
              existing.fileName == image.fileName &&
              existing.bytes.length == image.bytes.length,
        );

        if (!alreadyExists && _pickedImages.length < 12) {
          _pickedImages.add(image);
        }
      }
    });

    if (_pickedImages.length >= 12) {
      _snack('Maximum 12 photos par annonce');
    }
  }

  void _onAddressChanged(String value) {
    _addressDebounce?.cancel();
    final query = value.trim();
    if (query.length < 3) {
      setState(() {
        _addressSuggestions.clear();
        _searchingAddress = false;
      });
      return;
    }

    _addressDebounce = Timer(const Duration(milliseconds: 350), () {
      _searchAddressSuggestions(query);
    });
  }

  Future<void> _searchAddressSuggestions(String query) async {
    setState(() => _searchingAddress = true);

    try {
      final wilaya = _selectedWilaya?.trim();
      final city = _selectedCity?.trim();
      final fullQuery = [
        query,
        if (city != null && city.isNotEmpty) city,
        if (wilaya != null && wilaya.isNotEmpty) wilaya,
        'Tunisie',
      ].join(', ');

      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'format': 'jsonv2',
        'limit': '5',
        'q': fullQuery,
      });

      final response = await http.get(
        uri,
        headers: const {
          'Accept': 'application/json',
          'User-Agent': 'smartstay-app/1.0 (contact@smartstay.local)',
        },
      );

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Erreur de recherche adresse');
      }

      final decoded = jsonDecode(response.body);
      final list = decoded is List ? decoded : const [];
      final suggestions = list
          .map((item) => _AddressSuggestion.fromJson(item))
          .where((item) => item.lat != null && item.lng != null)
          .toList();

      if (!mounted) return;
      setState(() {
        _addressSuggestions
          ..clear()
          ..addAll(suggestions);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _addressSuggestions.clear());
    } finally {
      if (mounted) {
        setState(() => _searchingAddress = false);
      }
    }
  }

  void _applyAddressSuggestion(_AddressSuggestion suggestion) {
    final lat = suggestion.lat;
    final lng = suggestion.lng;
    if (lat == null || lng == null) return;

    setState(() {
      _addressCtrl.text = suggestion.label;
      _latitude = lat;
      _longitude = lng;
      _addressSuggestions.clear();
    });

    _mapController.move(LatLng(lat, lng), 14);
  }

  void _onMapTap(TapPosition tapPosition, LatLng point) {
    setState(() {
      _latitude = point.latitude;
      _longitude = point.longitude;
    });
  }

  bool _validateStep(int step, {bool showMessage = true}) {
    switch (step) {
      case 0:
        final title = _titleCtrl.text.trim();
        final price = int.tryParse(_priceCtrl.text.trim());
        if (title.isEmpty) {
          if (showMessage) {
            _snack('Le titre est obligatoire');
          }
          return false;
        }
        if (title.length < 6) {
          if (showMessage) {
            _snack('Le titre doit contenir au moins 6 caracteres');
          }
          return false;
        }
        if (price == null || price <= 0) {
          if (showMessage) {
            _snack('Le prix doit etre un nombre positif');
          }
          return false;
        }
        return true;
      case 1:
        if (_selectedWilaya == null || _selectedWilaya!.isEmpty) {
          if (showMessage) {
            _snack('Selectionne une wilaya');
          }
          return false;
        }
        if (_selectedCity == null || _selectedCity!.isEmpty) {
          if (showMessage) {
            _snack('Selectionne une ville');
          }
          return false;
        }
        if (_addressCtrl.text.trim().isEmpty) {
          if (showMessage) {
            _snack('Adresse obligatoire');
          }
          return false;
        }
        if (_latitude == null || _longitude == null) {
          if (showMessage) {
            _snack('Selectionne la position sur la carte');
          }
          return false;
        }
        return true;
      case 2:
        final roomsText = _roomsCtrl.text.trim();
        final roommatesText = _roommatesCtrl.text.trim();
        final distanceText = _distanceCtrl.text.trim();

        final rooms = roomsText.isEmpty ? null : int.tryParse(roomsText);
        final roommates = roommatesText.isEmpty
            ? null
            : int.tryParse(roommatesText);
        final distance = distanceText.isEmpty
            ? null
            : double.tryParse(distanceText);

        if (rooms != null && rooms < 0) {
          if (showMessage) {
            _snack('Le nombre de chambres est invalide');
          }
          return false;
        }
        if (roommates != null && roommates < 0) {
          if (showMessage) {
            _snack('Le nombre de colocataires est invalide');
          }
          return false;
        }
        if (distance != null && distance < 0) {
          if (showMessage) {
            _snack('La distance universite est invalide');
          }
          return false;
        }
        if (!_availableNow && _availableFromCtrl.text.trim().isEmpty) {
          if (showMessage) {
            _snack('La date de debut est obligatoire');
          }
          return false;
        }
        return true;
      case 3:
        if (_selectedEquipments.isEmpty) {
          if (showMessage) {
            _snack('Ajoute au moins 1 equipement');
          }
          return false;
        }
        if (_descCtrl.text.trim().length < 20) {
          if (showMessage) {
            _snack('La description doit contenir au moins 20 caracteres');
          }
          return false;
        }
        return true;
      case 4:
        if (_pickedImages.isEmpty) {
          if (showMessage) {
            _snack('Ajoute au moins 1 photo');
          }
          return false;
        }
        return true;
      default:
        return true;
    }
  }

  void _nextStep() {
    if (_loading) return;
    if (!_validateStep(_currentStep)) return;
    if (_currentStep >= _totalSteps - 1) return;
    setState(() => _currentStep += 1);
  }

  void _previousStep() {
    if (_loading) return;
    if (_currentStep == 0) return;
    setState(() => _currentStep -= 1);
  }

  void _addCustomRule() {
    final value = _ruleCtrl.text.trim();
    if (value.isEmpty) return;

    final existsInDefault = _selectedRules.any(
      (e) => e.toLowerCase() == value.toLowerCase(),
    );
    final existsInCustom = _customRules.any(
      (e) => e.toLowerCase() == value.toLowerCase(),
    );
    if (existsInDefault || existsInCustom) {
      _snack('Cette regle existe deja');
      return;
    }

    setState(() {
      _customRules.add(value);
      _ruleCtrl.clear();
    });
  }

  void _reorderImages(int oldIndex, int newIndex) {
    if (oldIndex == newIndex) return;
    setState(() {
      final item = _pickedImages.removeAt(oldIndex);
      _pickedImages.insert(newIndex, item);
    });
  }

  Future<void> _submitListing() async {
    if (_loading) return;
    final allowed = await AuthFlow.ensureAuthenticated(
      context,
      requestedRoute: '/add-listing',
    );
    if (!allowed) return;

    for (var step = 0; step < _totalSteps; step += 1) {
      if (!_validateStep(step, showMessage: true)) {
        setState(() => _currentStep = step);
        return;
      }
    }

    setState(() => _loading = true);

    try {
      final city = _selectedCity!.trim();
      final wilaya = _selectedWilaya!.trim();
      final location = '$city, $wilaya, Tunisie';

      final allRules = [..._selectedRules, ..._customRules];

      final enhancedDescription = StringBuffer(_descCtrl.text.trim())
        ..write('\n\nA proximite: ${_selectedInterests.join(', ')}');

      final result = await _createOwnerListingUseCase(
        title: _titleCtrl.text.trim(),
        city: city,
        wilaya: wilaya,
        type: _housingType,
        price: int.parse(_priceCtrl.text.trim()),
        description: enhancedDescription.toString(),
        rooms: int.tryParse(_roomsCtrl.text.trim()),
        location: location,
        address: _addressCtrl.text.trim(),
        campusDistanceKm: double.tryParse(_distanceCtrl.text.trim()),
        latitude: _latitude,
        longitude: _longitude,
        roommateCount: int.tryParse(_roommatesCtrl.text.trim()),
        preferredGender: _preferredGender,
        availableNow: _availableNow,
        availableFrom: _availableFromCtrl.text.trim().isEmpty
            ? null
            : _availableFromCtrl.text.trim(),
        availableTo: _availableToCtrl.text.trim().isEmpty
            ? null
            : _availableToCtrl.text.trim(),
        smokingAllowed: _smokingAllowed,
        petsAllowed: _petsAllowed,
        amenities: _selectedEquipments.toList(),
        houseRules: allRules,
        images: _pickedImages,
      );

      if (!mounted) return;

      final structuredPayload = {
        'title': _titleCtrl.text.trim(),
        'type': _housingType,
        'price': int.parse(_priceCtrl.text.trim()),
        'preferredGender': _preferredGender,
        'wilaya': _selectedWilaya,
        'city': _selectedCity,
        'address': _addressCtrl.text.trim(),
        'latitude': _latitude,
        'longitude': _longitude,
        'rooms': int.tryParse(_roomsCtrl.text.trim()),
        'roommates': int.tryParse(_roommatesCtrl.text.trim()),
        'distanceUniversityKm': double.tryParse(_distanceCtrl.text.trim()),
        'availableNow': _availableNow,
        'availableFrom': _availableFromCtrl.text.trim(),
        'availableTo': _availableToCtrl.text.trim(),
        'smokingAllowed': _smokingAllowed,
        'petsAllowed': _petsAllowed,
        'equipements': _selectedEquipments.toList(),
        'regles': [..._selectedRules, ..._customRules],
        'aProximite': _selectedInterests.toList(),
        'description': _descCtrl.text.trim(),
        'uploadedImageUrls': _extractImageUrls(result),
        'backendData': result,
      };

      _snack('Annonce envoyee pour validation admin');
      Navigator.pop(context, structuredPayload);
    } catch (error) {
      if (AuthFlow.isSessionExpiredError(error)) {
        if (!mounted) return;
        await AuthFlow.logoutAndRedirectToLogin(
          context,
          message: 'Session expirée. Reconnecte-toi pour continuer.',
        );
        return;
      }
      if (!mounted) return;
      _snack(error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  List<String> _extractImageUrls(Map<String, dynamic> result) {
    final images = result['images'];
    if (images is! List) return const [];

    return images
        .map((item) {
          if (item is Map<String, dynamic>) {
            final url = item['url']?.toString();
            return (url == null || url.isEmpty) ? null : url;
          }
          return null;
        })
        .whereType<String>()
        .toList();
  }

  InputDecoration _fieldDecoration(
    String label,
    IconData icon, {
    String? helper,
    Widget? suffix,
  }) {
    return InputDecoration(
      labelText: label,
      helperText: helper,
      prefixIcon: Icon(icon, color: AppColors.hexFF4A5C8A),
      suffixIcon: suffix,
      filled: true,
      fillColor: AppColors.white,
      labelStyle: const AppTextStyles.style(
        color: AppColors.hexFF425680,
        fontWeight: FontWeight.w600,
      ),
      helperStyle: const AppTextStyles.style(color: AppColors.textGrey),
      enabledBorder: OutlineInputBorder(
        borderRadius: AppRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.hexFFD5E0FA),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
      ),
      contentPadding: const AppSpacingInsets.symmetric(
        horizontal: 14,
        vertical: 14,
      ),
    );
  }

  List<String> _requiredFieldsForStep(int step) {
    switch (step) {
      case 0:
        return const ['Titre', 'Prix mensuel'];
      case 1:
        return const ['Wilaya', 'Ville', 'Adresse', 'Position sur carte'];
      case 2:
        return _availableNow ? const [] : const ['Disponible a partir du'];
      case 3:
        return const [
          'Au moins 1 equipement',
          'Description (min 20 caracteres)',
        ];
      case 4:
        return const ['Au moins 1 photo'];
      default:
        return const [];
    }
  }

  Widget _requiredHintCard(int step) {
    final required = _requiredFieldsForStep(step);
    final text = required.isEmpty
        ? 'Aucun champ obligatoire sur cette etape.'
        : 'Champs obligatoires: ${required.join(', ')}';

    return Container(
      width: double.infinity,
      margin: const AppSpacingInsets.only(top: 12),
      padding: const AppSpacingInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.hexFFF2F7FF,
        borderRadius: AppRadius.circular(12),
        border: Border.all(color: AppColors.hexFFD4E2FF),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: AppSpacingInsets.only(top: 1),
            child: Icon(
              Icons.task_alt_rounded,
              size: 18,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const AppTextStyles.style(
                color: AppColors.hexFF2A477A,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepTimeline() {
    return Row(
      children: List.generate(_stepLabels.length, (index) {
        final done = index < _currentStep;
        final active = index == _currentStep;

        return Expanded(
          child: Container(
            margin: AppSpacingInsets.only(
              right: index == _stepLabels.length - 1 ? 0 : 6,
            ),
            padding: const AppSpacingInsets.symmetric(
              horizontal: 6,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: active
                  ? AppColors.hexFFE9F1FF
                  : done
                  ? AppColors.hexFFEEFAF2
                  : AppColors.hexFFF4F6FB,
              borderRadius: AppRadius.circular(10),
              border: Border.all(
                color: active
                    ? AppColors.hexFFC6D8FF
                    : done
                    ? AppColors.hexFFC7EBD2
                    : AppColors.hexFFE2E7F2,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  done
                      ? Icons.check_circle_rounded
                      : active
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 14,
                  color: done
                      ? AppColors.hexFF1F9A49
                      : active
                      ? AppColors.primary
                      : AppColors.hexFF9BA8C4,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    _stepLabels[index],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.style(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: active
                          ? AppColors.primary
                          : done
                          ? AppColors.hexFF1F9A49
                          : AppColors.hexFF7A859C,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_currentStep + 1) / _totalSteps;

    return Scaffold(
      backgroundColor: AppColors.hexFFF3F6FF,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 8),
            _topBar(),
            const SizedBox(height: 12),
            Padding(
              padding: const AppSpacingInsets.symmetric(horizontal: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Etape ${_currentStep + 1}/$_totalSteps',
                    style: const AppTextStyles.style(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: AppRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 8,
                      backgroundColor: AppColors.hexFFDEE8FF,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _stepTimeline(),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(
                padding: const AppSpacingInsets.fromLTRB(18, 0, 18, 20),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0.05, 0),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: _stepCard(
                    key: ValueKey(_currentStep),
                    child: _buildCurrentStep(),
                  ),
                ),
              ),
            ),
            _navigationBar(),
          ],
        ),
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const AppSpacingInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          _iconBtn(
            icon: Icons.arrow_back_ios_new_rounded,
            onTap: _loading
                ? null
                : () {
                    final navigatorScreen = NavigatorScreen.of(context);
                    Navigator.pop(context);
                    if (navigatorScreen != null) {
                      navigatorScreen.goToHome();
                    }
                  },
          ),
          const Spacer(),
          const Text(
            'Nouvelle annonce',
            style: AppTextStyles.style(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: AppColors.textDark,
            ),
          ),
          const Spacer(),
          _iconBtn(icon: Icons.campaign_rounded, onTap: null),
        ],
      ),
    );
  }

  Widget _iconBtn({required IconData icon, required VoidCallback? onTap}) {
    return InkWell(
      borderRadius: AppRadius.circular(14),
      onTap: onTap,
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: AppRadius.circular(14),
          border: Border.all(color: AppColors.hexFFD8E3FF),
          boxShadow: [
            AppShadows.custom(
              color: AppColors.black.withValues(alpha: 0.05),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Icon(icon, color: AppColors.textDark),
      ),
    );
  }

  Widget _stepCard({required Widget child, Key? key}) {
    return Container(
      key: key,
      width: double.infinity,
      padding: const AppSpacingInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(22),
        border: Border.all(color: AppColors.hexFFD9E4FF),
        boxShadow: [
          AppShadows.custom(
            color: AppColors.black.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _navigationBar() {
    final isLastStep = _currentStep == _totalSteps - 1;

    return Container(
      padding: const AppSpacingInsets.fromLTRB(18, 10, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: AppSpacingInsets.only(bottom: 8),
            child: Text(
              'Les champs avec * sont obligatoires.',
              style: AppTextStyles.style(
                color: AppColors.textGrey,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
          ),
          Row(
            children: [
              if (_currentStep > 0)
                Expanded(
                  child: OutlinedButton(
                    onPressed: _loading ? null : _previousStep,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadius.circular(14),
                      ),
                      side: const BorderSide(color: AppColors.hexFFBDCCF2),
                    ),
                    child: const Text('Retour'),
                  ),
                )
              else
                const Spacer(),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: AppRadius.circular(14),
                    gradient: isLastStep
                        ? const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppColors.hexFF1F9A49,
                              AppColors.hexFF0F7D38,
                            ],
                          )
                        : const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppColors.hexFF2A64FF,
                              AppColors.hexFF1D4ED8,
                            ],
                          ),
                  ),
                  child: ElevatedButton.icon(
                    onPressed: _loading
                        ? null
                        : (isLastStep ? _submitListing : _nextStep),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: AppColors.transparent,
                      shadowColor: AppColors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadius.circular(14),
                      ),
                    ),
                    icon: _loading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.white,
                            ),
                          )
                        : Icon(
                            isLastStep
                                ? Icons.cloud_upload_rounded
                                : Icons.arrow_forward_rounded,
                          ),
                    label: Text(isLastStep ? 'Publier l\'annonce' : 'Suivant'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentStep() {
    switch (_currentStep) {
      case 0:
        return _stepMainInfo();
      case 1:
        return _stepLocation();
      case 2:
        return _stepHousingDetails();
      case 3:
        return _stepRulesAndAmenities();
      case 4:
        return _stepPhotos();
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _sectionHeader(String title, String subtitle, IconData icon) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.hexFFE8F0FF,
                borderRadius: AppRadius.circular(10),
              ),
              child: Icon(icon, size: 19, color: AppColors.primary),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const AppTextStyles.style(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textDark,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: const AppTextStyles.style(
            color: AppColors.textGrey,
            height: 1.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _stepMainInfo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Informations principales',
          'Renseigne les informations essentielles de ton logement.',
          Icons.apartment_rounded,
        ),
        _requiredHintCard(0),
        const SizedBox(height: 16),
        TextField(
          controller: _titleCtrl,
          decoration: _fieldDecoration('Titre *', Icons.title_rounded),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _housingType,
          decoration: _fieldDecoration(
            'Type de logement',
            Icons.home_work_rounded,
          ),
          items: const [
            DropdownMenuItem(value: 'Studio', child: Text('Studio')),
            DropdownMenuItem(value: 'Appartement', child: Text('Appartement')),
            DropdownMenuItem(value: 'Chambre', child: Text('Chambre')),
          ],
          onChanged: (value) =>
              setState(() => _housingType = value ?? 'Studio'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _priceCtrl,
          keyboardType: TextInputType.number,
          decoration: _fieldDecoration(
            'Prix mensuel (DT) *',
            Icons.payments_rounded,
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Genre prefere du colocataire',
          style: AppTextStyles.style(
            fontWeight: FontWeight.w700,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildChoicePill(
              'Homme',
              _preferredGender == 'male',
              () => setState(() => _preferredGender = 'male'),
            ),
            _buildChoicePill(
              'Femme',
              _preferredGender == 'female',
              () => setState(() => _preferredGender = 'female'),
            ),
            _buildChoicePill(
              'Peu importe',
              _preferredGender == 'any',
              () => setState(() => _preferredGender = 'any'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _stepLocation() {
    final cities = _tunisiaCities[_selectedWilaya] ?? const <String>[];
    final markerPoint = (_latitude != null && _longitude != null)
        ? LatLng(_latitude!, _longitude!)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Localisation intelligente',
          'Selectionne wilaya/ville, puis confirme la position sur la carte.',
          Icons.location_on_rounded,
        ),
        _requiredHintCard(1),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: _selectedWilaya,
          decoration: _fieldDecoration('Wilaya *', Icons.map_rounded),
          items: _tunisiaCities.keys
              .map(
                (value) => DropdownMenuItem(value: value, child: Text(value)),
              )
              .toList(),
          onChanged: (value) {
            setState(() {
              _selectedWilaya = value;
              _selectedCity = null;
            });
          },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _selectedCity,
          decoration: _fieldDecoration(
            'Ville * (selon wilaya)',
            Icons.location_city_rounded,
          ),
          items: cities
              .map(
                (value) => DropdownMenuItem(value: value, child: Text(value)),
              )
              .toList(),
          onChanged: cities.isEmpty
              ? null
              : (value) => setState(() => _selectedCity = value),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _addressCtrl,
          onChanged: _onAddressChanged,
          decoration: _fieldDecoration(
            'Adresse *',
            Icons.place_rounded,
            helper: 'Autocomplete adresse active',
            suffix: _searchingAddress
                ? const Padding(
                    padding: AppSpacingInsets.all(12),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : null,
          ),
        ),
        if (_addressSuggestions.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: AppColors.hexFFF7FAFF,
              borderRadius: AppRadius.circular(12),
              border: Border.all(color: AppColors.hexFFD9E5FF),
            ),
            child: Column(
              children: _addressSuggestions
                  .map(
                    (item) => ListTile(
                      dense: true,
                      leading: const Icon(
                        Icons.pin_drop_rounded,
                        color: AppColors.primary,
                      ),
                      title: Text(
                        item.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => _applyAddressSuggestion(item),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: AppRadius.circular(16),
          child: SizedBox(
            height: 230,
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: markerPoint ?? const LatLng(36.8065, 10.1815),
                initialZoom: markerPoint == null ? 7.4 : 14,
                onTap: _onMapTap,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.smartstay.app',
                ),
                if (markerPoint != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: markerPoint,
                        width: 44,
                        height: 44,
                        child: const Icon(
                          Icons.location_pin,
                          color: AppColors.red,
                          size: 42,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          markerPoint == null
              ? 'Astuce: tape sur la carte pour definir exactement la position.'
              : 'Position enregistree. Latitude/longitude stockees en interne.',
          style: const AppTextStyles.style(
            color: AppColors.textGrey,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _stepHousingDetails() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Details logement',
          'Ajoute les details pratiques pour les etudiants.',
          Icons.description_rounded,
        ),
        _requiredHintCard(2),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _roomsCtrl,
                keyboardType: TextInputType.number,
                decoration: _fieldDecoration('Nb chambres', Icons.bed_rounded),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _roommatesCtrl,
                keyboardType: TextInputType.number,
                decoration: _fieldDecoration(
                  'Nb colocataires',
                  Icons.groups_rounded,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _distanceCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: _fieldDecoration(
            'Distance universite (km)',
            Icons.route_rounded,
          ),
        ),
        const SizedBox(height: 14),
        _modernSwitch(
          title: 'Disponible maintenant',
          subtitle: 'Desactive si tu veux indiquer une date de debut.',
          value: _availableNow,
          onChanged: (value) => setState(() => _availableNow = value),
        ),
        _modernSwitch(
          title: 'Fumeur autorise',
          subtitle: 'Autoriser les fumeurs dans ce logement.',
          value: _smokingAllowed,
          onChanged: (value) => setState(() => _smokingAllowed = value),
        ),
        _modernSwitch(
          title: 'Animaux autorises',
          subtitle: 'Accepter les animaux de compagnie.',
          value: _petsAllowed,
          onChanged: (value) => setState(() => _petsAllowed = value),
        ),
        if (!_availableNow) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _availableFromCtrl,
                  readOnly: true,
                  onTap: () => _pickDate(_availableFromCtrl),
                  decoration: _fieldDecoration(
                    'Disponible a partir du *',
                    Icons.event_available_rounded,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _availableToCtrl,
                  readOnly: true,
                  onTap: () => _pickDate(_availableToCtrl),
                  decoration: _fieldDecoration(
                    'Disponible jusqu au',
                    Icons.event_busy_rounded,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _stepRulesAndAmenities() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Regles, equipements & interets',
          'Rends ton annonce plus claire et plus attractive.',
          Icons.tune_rounded,
        ),
        _requiredHintCard(3),
        const SizedBox(height: 16),
        _chipsBlock(
          title: 'Equipements *',
          items: _equipmentsCatalog,
          selected: _selectedEquipments,
          selectedColor: AppColors.hexFFEAF1FF,
        ),
        const SizedBox(height: 14),
        _chipsBlock(
          title: 'Regles',
          items: _rulesCatalog,
          selected: _selectedRules,
          selectedColor: AppColors.hexFFFFF0F0,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _ruleCtrl,
                decoration: _fieldDecoration(
                  'Regle personnalisee',
                  Icons.add_task_rounded,
                ),
                onSubmitted: (_) => _addCustomRule(),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: _addCustomRule,
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
        if (_customRules.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _customRules
                .map(
                  (rule) => Chip(
                    label: Text(rule),
                    onDeleted: () => setState(() => _customRules.remove(rule)),
                  ),
                )
                .toList(),
          ),
        ],
        const SizedBox(height: 14),
        _chipsBlock(
          title: 'A proximite',
          items: _nearbyCatalog,
          selected: _selectedInterests,
          selectedColor: AppColors.hexFFEFFCF4,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _descCtrl,
          minLines: 5,
          maxLines: 7,
          decoration: _fieldDecoration(
            'Description *',
            Icons.notes_rounded,
            helper: 'Minimum 20 caracteres.',
          ),
        ),
      ],
    );
  }

  Widget _chipsBlock({
    required String title,
    required List<String> items,
    required Set<String> selected,
    required Color selectedColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const AppTextStyles.style(
            fontWeight: FontWeight.w800,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: items
              .map(
                (item) => FilterChip(
                  selected: selected.contains(item),
                  label: Text(item),
                  selectedColor: selectedColor,
                  checkmarkColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.circular(12),
                    side: const BorderSide(color: AppColors.hexFFD5E1FA),
                  ),
                  onSelected: (value) {
                    setState(() {
                      if (value) {
                        selected.add(item);
                      } else {
                        selected.remove(item);
                      }
                    });
                  },
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  Widget _stepPhotos() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Photos',
          'Ajoute des photos de qualite. Minimum 1 image obligatoire.',
          Icons.photo_library_rounded,
        ),
        _requiredHintCard(4),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const AppSpacingInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.hexFFF7FAFF,
            borderRadius: AppRadius.circular(14),
            border: Border.all(color: AppColors.hexFFD6E4FF),
          ),
          child: Column(
            children: [
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _loading ? null : _pickListingImages,
                  icon: const Icon(Icons.upload_file_rounded),
                  label: const Text('Ajouter des photos'),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _pickedImages.isEmpty
                    ? 'Aucune photo selectionnee'
                    : '${_pickedImages.length} photo(s) - glisse une photo sur une autre pour reordonner',
                style: const AppTextStyles.style(
                  color: AppColors.textGrey,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_pickedImages.isEmpty)
          Container(
            width: double.infinity,
            padding: const AppSpacingInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.hexFFF9FBFF,
              borderRadius: AppRadius.circular(14),
              border: Border.all(color: AppColors.hexFFDCE6FF),
            ),
            child: const Column(
              children: [
                Icon(
                  Icons.collections_outlined,
                  size: 34,
                  color: AppColors.textGrey,
                ),
                SizedBox(height: 8),
                Text('Ajoute au moins une photo pour publier.'),
              ],
            ),
          )
        else
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: List.generate(_pickedImages.length, (index) {
              final image = _pickedImages[index];
              return DragTarget<int>(
                onWillAcceptWithDetails: (details) => details.data != index,
                onAcceptWithDetails: (details) =>
                    _reorderImages(details.data, index),
                builder: (context, candidateData, rejectedData) {
                  final isTarget = candidateData.isNotEmpty;
                  return LongPressDraggable<int>(
                    data: index,
                    feedback: _photoTile(image, index, dragging: true),
                    childWhenDragging: Opacity(
                      opacity: 0.35,
                      child: _photoTile(image, index),
                    ),
                    child: AnimatedScale(
                      duration: const Duration(milliseconds: 120),
                      scale: isTarget ? 1.03 : 1,
                      child: _photoTile(image, index),
                    ),
                  );
                },
              );
            }),
          ),
      ],
    );
  }

  Widget _photoTile(PickedImageData image, int index, {bool dragging = false}) {
    return Stack(
      children: [
        Container(
          width: 102,
          height: 102,
          decoration: BoxDecoration(
            borderRadius: AppRadius.circular(14),
            border: Border.all(
              color: dragging ? AppColors.primary : AppColors.hexFFD4E0FA,
              width: 1.2,
            ),
          ),
          child: ClipRRect(
            borderRadius: AppRadius.circular(13),
            child: Image.memory(image.bytes, fit: BoxFit.cover),
          ),
        ),
        Positioned(
          top: 4,
          left: 4,
          child: Container(
            padding: const AppSpacingInsets.symmetric(
              horizontal: 6,
              vertical: 2,
            ),
            decoration: BoxDecoration(
              color: AppColors.black.withValues(alpha: 0.55),
              borderRadius: AppRadius.circular(20),
            ),
            child: Text(
              '#${index + 1}',
              style: const AppTextStyles.style(
                color: AppColors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: InkWell(
            onTap: _loading
                ? null
                : () => setState(() => _pickedImages.removeAt(index)),
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: AppColors.black.withValues(alpha: 0.56),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.close_rounded,
                color: AppColors.white,
                size: 16,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _modernSwitch({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      margin: const AppSpacingInsets.only(bottom: 10),
      padding: const AppSpacingInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.hexFFF8FAFF,
        borderRadius: AppRadius.circular(12),
        border: Border.all(color: AppColors.hexFFDDE6FF),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const AppTextStyles.style(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const AppTextStyles.style(
                    color: AppColors.textGrey,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _buildChoicePill(String label, bool selected, VoidCallback onTap) {
    return InkWell(
      borderRadius: AppRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const AppSpacingInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.hexFFE9F0FF : AppColors.hexFFF7F9FF,
          borderRadius: AppRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.hexFFD6E2FF,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.style(
            color: selected ? AppColors.primary : AppColors.hexFF425680,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _AddressSuggestion {
  const _AddressSuggestion({required this.label, this.lat, this.lng});

  final String label;
  final double? lat;
  final double? lng;

  factory _AddressSuggestion.fromJson(dynamic value) {
    if (value is! Map) return const _AddressSuggestion(label: '');

    final map = value.map((key, val) => MapEntry(key.toString(), val));
    return _AddressSuggestion(
      label: map['display_name']?.toString() ?? '',
      lat: double.tryParse(map['lat']?.toString() ?? ''),
      lng: double.tryParse(map['lon']?.toString() ?? ''),
    );
  }
}
