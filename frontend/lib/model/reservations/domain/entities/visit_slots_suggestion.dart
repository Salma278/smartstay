class VisitSlotsSuggestion {
  const VisitSlotsSuggestion({
    required this.availableSlots,
    required this.recommendedSlot,
    required this.recommendationReason,
  });

  final List<String> availableSlots;
  final String? recommendedSlot;
  final String recommendationReason;
}
