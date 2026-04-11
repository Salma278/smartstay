import 'package:flutter/material.dart';
import 'package:smartstay/widgets/buttons/primary_button.dart';
import 'package:smartstay/widgets/cards/section_card.dart';
import 'package:smartstay/widgets/inputs/app_text_field.dart';
import 'package:smartstay/widgets/lists/radio_option_list.dart';


class LanguagePage extends StatefulWidget {
  const LanguagePage({super.key});

  @override
  State<LanguagePage> createState() => _LanguagePageState();
}

class _LanguagePageState extends State<LanguagePage> {
  static const Color _bgColor = Color(0xFFF6F6F6);
  static const Color _textDark = Color(0xFF202020);

  String? selectedLanguage;
  final TextEditingController autreController = TextEditingController();

  @override
  void dispose() {
    autreController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final languages = ["English", "Français", "العربية", "Italiano", "Autre"];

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
                            "Choose your language",
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: _textDark,
                            ),
                          ),
                          const SizedBox(height: 15),
                          RadioOptionList(
                            options: languages,
                            groupValue: selectedLanguage,
                            onChanged: (value) {
                              setState(() {
                                selectedLanguage = value;
                                if (selectedLanguage != "Autre") {
                                  autreController.clear();
                                }
                              });
                            },
                          ),
                          if (selectedLanguage == "Autre") ...[
                            const SizedBox(height: 10),
                            AppTextField(
                              controller: autreController,
                              hint: "Write your language",
                            ),
                          ],
                          const SizedBox(height: 20),
                          PrimaryButton(
                            text: "Save",
                            onPressed: () {
                              String language;

                              if (selectedLanguage == "Autre") {
                                language = autreController.text;
                              } else {
                                language = selectedLanguage ?? "";
                              }

                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text("Language saved: $language"),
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
            "Language",
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: _textDark,
            ),
          ),
          const Spacer(),
          _iconBox(child: const Icon(Icons.language_rounded, color: _textDark)),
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
