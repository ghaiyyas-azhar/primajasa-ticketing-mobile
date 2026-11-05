/// FAQ (table `faqs`, primary key `faq_id`).
class Faq {
  const Faq({
    required this.faqId,
    required this.category,
    required this.question,
    required this.answer,
    required this.isActive,
    required this.sortOrder,
    this.createdAt,
    this.updatedAt,
  });

  final int faqId;

  final String category;

  final String question;

  final String answer;

  final bool isActive;

  final int sortOrder;

  final DateTime? createdAt;

  final DateTime? updatedAt;

  factory Faq.fromJson(Map<String, dynamic> json) {
    return Faq(
      faqId: json['faq_id'] as int? ?? 0,
      category: json['category'] as String? ?? 'Umum',
      question: json['question'] as String? ?? '',
      answer: json['answer'] as String? ?? '',
      isActive: json['is_active'] as bool? ?? true,
      sortOrder: json['sort_order'] as int? ?? 0,
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse('$value')?.toLocal();
  }
}
