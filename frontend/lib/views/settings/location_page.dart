import 'package:flutter/material.dart';
import 'package:smartstay/widgets/buttons/primary_button.dart';
import 'package:smartstay/widgets/cards/section_card.dart';
import 'package:smartstay/widgets/inputs/app_text_field.dart';


class LocationPage extends StatefulWidget {
  const LocationPage({super.key});

  @override
  State<LocationPage> createState() => _LocationPageState();
}

class _LocationPageState extends State<LocationPage> {
  static const Color _bgColor = Color(0xFFF6F6F6);
  static const Color _textDark = Color(0xFF202020);

  final TextEditingController locationController = TextEditingController();

  @override
  void dispose() {
    locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            _buildTopBar(context),
            const SizedBox(height: 20),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                child: Column(
                  children: [
                    SectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Set your location",
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: _textDark,
                            ),
                          ),
                          const SizedBox(height: 15),
                          AppTextField(
                            controller: locationController,
                            hint: "Enter your location",
                            prefixIcon: Icons.location_on_rounded,
                          ),
                          const SizedBox(height: 20),
                          PrimaryButton(
                            text: "Save",
                            onPressed: () {
                              final location = locationController.text.trim();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text("Location saved: $location"),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          _iconBox(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => Navigator.pop(context),
              child: const Center(
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: _textDark,
                  size: 20,
                ),
              ),
            ),
          ),
          const Spacer(),
          const Text(
            "Location",
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: _textDark,
            ),
          ),
          const Spacer(),
          _iconBox(
            child: const Icon(Icons.location_on_outlined, color: _textDark),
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
      child: Center(child: child),
    );
  }
}
