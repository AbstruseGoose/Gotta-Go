import 'package:material_ui/material_ui.dart';

import '../data/repository.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/player.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  String _period = 'week';
  List<LeaderboardEntry> _rows = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await Repository.leaderboard(_period);
      if (mounted) setState(() => _rows = rows);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final myId = AppScope.of(context).user?.id;
    const medals = ['🥇', '🥈', '🥉'];

    return Scaffold(
      appBar: AppBar(title: const Text('Leaderboard')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'week', label: Text('This week')),
                ButtonSegment(value: 'month', label: Text('This month')),
                ButtonSegment(value: 'all', label: Text('All time')),
              ],
              selected: {_period},
              onSelectionChanged: (s) {
                setState(() => _period = s.first);
                _load();
              },
            ),
          ),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null) ListTile(title: Text(_error!)),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: _rows.isEmpty && !_loading
                  ? ListView(children: const [
                      SizedBox(height: 100),
                      Center(child: Text('Nobody on the board yet.\nAdd a bathroom to take the top spot!',
                          textAlign: TextAlign.center)),
                    ])
                  : ListView.builder(
                      itemCount: _rows.length,
                      itemBuilder: (context, i) {
                        final r = _rows[i];
                        final me = r.player.id == myId;
                        return ListTile(
                          tileColor: me ? theme.colorScheme.primaryContainer.withValues(alpha: 0.5) : null,
                          leading: SizedBox(
                            width: 96,
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 36,
                                  child: Text(
                                    r.rank <= 3 ? medals[r.rank - 1] : '#${r.rank}',
                                    style: r.rank <= 3
                                        ? const TextStyle(fontSize: 22)
                                        : theme.textTheme.titleSmall,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                AvatarView(
                                  avatar: r.player.avatar,
                                  size: 44,
                                  ring: me ? theme.colorScheme.primary : null,
                                ),
                              ],
                            ),
                          ),
                          title: Row(children: [
                            Flexible(
                              child: Text(me ? '${r.player.username} (you)' : r.player.username,
                                  overflow: TextOverflow.ellipsis),
                            ),
                            RoleBadge(role: r.player.role),
                          ]),
                          trailing: Text('${r.points} pts',
                              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
