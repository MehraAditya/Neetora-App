import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/models.dart';
import '../../theme/colors.dart';
import '../../util/format.dart';
import '../../widgets/common.dart';

/// News, new mock tests and declared results. Opening the screen marks everything as read.
class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Alerts')),
        body: Loader<AlertsData>(
          load: (app) async {
            final data = await app.repo.alerts();
            // Told to the server without waiting; the list still shows what was new this time.
            if (data.unread > 0) app.repo.markAlertsSeen().catchError((_) {});
            return data;
          },
          builder: (context, data, reload) => RefreshIndicator(
            color: BrandColors.brand700,
            onRefresh: reload,
            child: ListView(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 28 + navBarInset(context)),
              children: [
                if (data.alerts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 40),
                    child: EmptyState(
                      icon: Icons.notifications_none_rounded,
                      title: 'No alerts yet',
                      body: 'You’ll be told here about new mock tests, your results and news from Neetora.',
                    ),
                  ),
                for (final a in data.alerts) ...[_AlertCard(a), const SizedBox(height: 12)],
              ],
            ),
          ),
        ),
      );
}

class _AlertCard extends StatelessWidget {
  const _AlertCard(this.alert);
  final AppAlert alert;

  @override
  Widget build(BuildContext context) {
    final (label, tone) = switch (alert.kind) {
      'result' => ('Result declared', Tone.green),
      'mock' => ('New mock test', Tone.red),
      _ => ('News', Tone.brand),
    };
    return AppCard(
      color: alert.unread ? BrandColors.cream50 : Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Pill(label, tone: tone),
              const SizedBox(width: 8),
              Expanded(child: Text(fmtDateTime(alert.createdAt), style: const TextStyle(fontSize: 12, color: BrandColors.muted))),
              if (alert.unread) const Text('New', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: BrandColors.brand700)),
            ],
          ),
          const SizedBox(height: 10),
          Text(alert.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: BrandColors.brand900)),
          const SizedBox(height: 4),
          Text(alert.body, style: const TextStyle(height: 1.5, fontSize: 14)),
          if (alert.link == '/tests')
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 36), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                onPressed: () => context.go('/mocks'),
                child: Text(alert.kind == 'result' ? 'See your result  →' : 'Open mock tests  →'),
              ),
            ),
        ],
      ),
    );
  }
}
