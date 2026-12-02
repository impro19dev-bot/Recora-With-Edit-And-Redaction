import 'package:flutter/material.dart';

import '../models/recording_quality_report.dart';
import '../theme/app_design.dart';
import '../theme/context_extensions.dart';

enum RecordingSessionAction { done, openClips, reviewPrivacy }

Future<RecordingSessionAction?> showRecordingSessionSummary(
  BuildContext context, {
  required RecordingQualityReport report,
  required bool offerPrivacyReview,
}) {
  return showModalBottomSheet<RecordingSessionAction>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      final palette = context.palette;
      final maxHeight = MediaQuery.sizeOf(context).height * 0.9;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Recording saved',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Actual export metrics from this session',
                  style:
                      TextStyle(color: palette.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: AppDesign.accentBarCard(
                    background: palette.card,
                    accent: palette.accent,
                    border: palette.divider,
                  ),
                  child: Column(
                    children: [
                      _MetricRow(
                        label: 'Resolution',
                        value: report.resolutionLabel,
                      ),
                      _MetricRow(label: 'Codec', value: report.codec ?? '—'),
                      _MetricRow(label: 'Bitrate', value: report.bitrateLabel),
                      _MetricRow(
                        label: 'Frame rate',
                        value: report.fpsLabel,
                      ),
                      _MetricRow(
                        label: 'Duration',
                        value: report.durationLabel,
                      ),
                      _MetricRow(
                        label: 'File size',
                        value: report.fileSizeLabel,
                      ),
                      _MetricRow(
                        label: 'Preset',
                        value: (report.preset ?? report.selectedPreset ?? '—')
                            .toUpperCase(),
                      ),
                    ],
                  ),
                ),
                if (!report.hasMetrics) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Detailed metrics were unavailable for this file. '
                    'The clip was still saved to Photos when import succeeded.',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                if (offerPrivacyReview)
                  FilledButton.icon(
                    onPressed: () => Navigator.pop(
                      context,
                      RecordingSessionAction.reviewPrivacy,
                    ),
                    icon: const Icon(Icons.security_rounded),
                    label: const Text('Review privacy (optional)'),
                  ),
                if (offerPrivacyReview) const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () => Navigator.pop(
                    context,
                    RecordingSessionAction.openClips,
                  ),
                  child: const Text('Open Clips'),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () =>
                      Navigator.pop(context, RecordingSessionAction.done),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: palette.textSecondary, fontSize: 13),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: palette.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
