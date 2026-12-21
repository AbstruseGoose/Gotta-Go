import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../util/updates.dart';
import '../widgets/pixel.dart';

/// "Update available" strip at the top of the home screen.
class UpdateBanner extends StatelessWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UpdateInfo?>(
      valueListenable: Updates.available,
      builder: (context, info, _) {
        if (info == null || info.required) return const SizedBox.shrink();
        final p = Palette.of(context);
        return Material(
          color: p.surfaceAlt,
          child: Container(
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.border, width: 3))),
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
            child: Row(
              children: [
                const PixelToilet(size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('UPDATE READY · v${info.latest}',
                          style: const TextStyle(fontFamily: pixelDisplay, fontSize: 9, color: Palette.gold)),
                      const SizedBox(height: 3),
                      Text(
                        info.message.isNotEmpty ? info.message : 'You have v${info.current}.',
                        style: Theme.of(context).textTheme.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                TextButton(onPressed: () => showUpdateDialog(context, info), child: const Text("WHAT'S NEW")),
                FilledButton(onPressed: Updates.open, child: const Text('GET IT')),
                IconButton(
                  tooltip: 'Later',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: Updates.dismiss,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

Future<void> showUpdateDialog(BuildContext context, UpdateInfo info) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('v${info.latest}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('You have v${info.current}.'),
            if (info.message.isNotEmpty) ...[const SizedBox(height: 8), Text(info.message)],
            if (info.notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(info.notes, style: Theme.of(context).textTheme.bodySmall),
            ],
            const SizedBox(height: 12),
            Text(
              Updates.updateUrl.contains('play.google')
                  ? 'Opens the Play Store.'
                  : 'Downloads the new APK. Open it and tap Install; it updates over this one and keeps you signed in.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: Updates.openReleaseNotes, child: const Text('ALL RELEASES')),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('LATER')),
        FilledButton(
          onPressed: () {
            Navigator.pop(context);
            Updates.open();
          },
          child: const Text('GET IT'),
        ),
      ],
    ),
  );
}

/// Covers the whole app when this version is below the minimum an admin set.
class UpdateGate extends StatelessWidget {
  const UpdateGate({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UpdateInfo?>(
      valueListenable: Updates.available,
      builder: (context, info, _) {
        if (info == null || !info.required) return child;
        final theme = Theme.of(context);
        return Material(
          color: Palette.of(context).background,
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const PixelToilet(size: 72),
                    const SizedBox(height: 20),
                    const Text('TIME TO UPDATE',
                        style: TextStyle(fontFamily: pixelDisplay, fontSize: 16, color: Palette.gold)),
                    const SizedBox(height: 14),
                    Text(
                      info.message.isNotEmpty
                          ? info.message
                          : 'This version (v${info.current}) is too old to keep working. '
                              'Get v${info.latest} to carry on — you\'ll stay signed in.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 24),
                    FilledButton(onPressed: Updates.open, child: const Text('GET THE UPDATE')),
                    const SizedBox(height: 8),
                    TextButton(onPressed: () => Updates.check(manual: true), child: const Text('CHECK AGAIN')),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
