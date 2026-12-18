import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/repository.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, required this.bathroomId});
  final String bathroomId;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  final Map<RatingCategory, int> _ratings = {};
  final _comment = TextEditingController();
  String? _bathroomName;
  bool _existing = false;
  bool _loading = true;
  bool _saving = false;

  static const _hints = {
    RatingCategory.overall: 'Would you go again?',
    RatingCategory.cleanliness: 'Floors, seats, sinks',
    RatingCategory.smell: '5 = smells fine',
    RatingCategory.safety: 'Lighting, locks, area',
    RatingCategory.supplies: 'Paper, soap, towels',
    RatingCategory.accessibility: 'Easy to get to and use',
    RatingCategory.crowding: '5 = never a line',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        Repository.bathroom(widget.bathroomId),
        Repository.myReview(widget.bathroomId),
      ]);
      final b = results[0] as Bathroom?;
      final mine = results[1] as Review?;
      if (!mounted) return;
      setState(() {
        _bathroomName = b?.name;
        if (mine != null) {
          _existing = true;
          _ratings.addAll(mine.ratings);
          _comment.text = mine.comment ?? '';
        }
      });
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if ((_ratings[RatingCategory.overall] ?? 0) == 0) {
      showSnack(context, 'Give it an overall rating first.');
      return;
    }
    setState(() => _saving = true);
    final app = AppScope.read(context);
    try {
      await Repository.saveReview(
        bathroomId: widget.bathroomId,
        ratings: {
          for (final e in _ratings.entries)
            if (e.value > 0) e.key: e.value,
        },
        comment: _comment.text,
      );
      await app.refreshUser();
      if (!mounted) return;
      showSnack(context, _existing ? 'Review updated' : 'Review posted · +5 points');
      context.pop(true);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_existing ? 'Edit your review' : 'Write a review'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(
              onPressed: _saving || _loading ? null : _save,
              child: const Text('Post'),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
              children: [
                if (_bathroomName != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(_bathroomName!, style: theme.textTheme.titleLarge),
                  ),
                Text('Only “Overall” is required — rate whatever you noticed.',
                    style: theme.textTheme.bodySmall),
                const SizedBox(height: 8),
                for (final c in RatingCategory.values)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c == RatingCategory.overall ? 'Overall *' : c.label,
                                style: c == RatingCategory.overall
                                    ? theme.textTheme.titleMedium
                                    : theme.textTheme.bodyLarge,
                              ),
                              Text(_hints[c]!, style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ),
                        StarInput(
                          value: _ratings[c] ?? 0,
                          size: c == RatingCategory.overall ? 34 : 26,
                          onChanged: (v) => setState(() => _ratings[c] = v),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                TextField(
                  controller: _comment,
                  maxLength: 1000,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Anything others should know?',
                    hintText: 'Out of soap, ask for the key at the counter…',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
    );
  }
}
