import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/api_client.dart';
import '../../../core/theme.dart';
import '../../../data/models/faq.dart';
import '../../../data/repositories/faq_repository.dart';
import '../../widgets/async_view.dart';

class FaqScreen extends StatefulWidget {
  const FaqScreen({super.key});

  @override
  State<FaqScreen> createState() => _FaqScreenState();
}

class _FaqScreenState extends State<FaqScreen> {
  late final FaqRepository _repository;
  late Future<List<Faq>> _future;

  @override
  void initState() {
    super.initState();
    _repository = FaqRepository(context.read<ApiClient>());
    _future = _repository.getAllActive();
  }

  void _retry() {
    setState(() {
      _future = _repository.getAllActive();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('FAQ')),
      body: AsyncView<List<Faq>>(
        future: _future,
        onRetry: _retry,
        builder: (context, faqs) {
          if (faqs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.help_outline, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: AppTheme.spaceMD),
                  Text('Belum ada FAQ', style: AppText.subtitle.copyWith(color: Colors.grey)),
                ],
              ),
            );
          }

          final grouped = <String, List<Faq>>{};
          for (final faq in faqs) {
            grouped.putIfAbsent(faq.category, () => []).add(faq);
          }

          return ListView(
            padding: const EdgeInsets.all(AppTheme.spaceMD),
            children: [
              for (final category in grouped.keys)
                _CategorySection(category: category, faqs: grouped[category]!),
            ],
          );
        },
      ),
    );
  }
}

class _CategorySection extends StatelessWidget {
  const _CategorySection({required this.category, required this.faqs});

  final String category;
  final List<Faq> faqs;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceSM),
          child: Text(category, style: AppText.headline),
        ),
        ...faqs.map((faq) => _FaqTile(faq: faq)),
        const SizedBox(height: AppTheme.spaceMD),
      ],
    );
  }
}

class _FaqTile extends StatefulWidget {
  const _FaqTile({required this.faq});

  final Faq faq;

  @override
  State<_FaqTile> createState() => _FaqTileState();
}

class _FaqTileState extends State<_FaqTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppTheme.spaceSM),
      child: InkWell(
        onTap: () => setState(() => _expanded = !_expanded),
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.spaceMD),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(widget.faq.question, style: AppText.title),
                  ),
                  Icon(_expanded ? Icons.expand_less : Icons.expand_more),
                ],
              ),
              if (_expanded) ...[
                const SizedBox(height: AppTheme.spaceSM),
                Text(widget.faq.answer, style: AppText.body),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
