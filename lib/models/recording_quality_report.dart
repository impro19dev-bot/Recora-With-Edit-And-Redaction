class RecordingQualityReport {
  const RecordingQualityReport({
    this.width,
    this.height,
    this.bitrate,
    this.requestedBitrate,
    this.codec,
    this.fps,
    this.fileSize,
    this.duration,
    this.preset,
    this.maxLongEdge,
    this.hevcAvailable = false,
    this.selectedPreset,
  });

  final int? width;
  final int? height;
  final int? bitrate;
  final int? requestedBitrate;
  final String? codec;
  final double? fps;
  final int? fileSize;
  final double? duration;
  final String? preset;
  final int? maxLongEdge;
  final bool hevcAvailable;
  final String? selectedPreset;

  bool get hasMetrics =>
      width != null || height != null || bitrate != null || codec != null;

  String get resolutionLabel {
    if (width == null || height == null) return '—';
    return '${width!} × ${height!}';
  }

  String get bitrateLabel {
    if (bitrate == null || bitrate! <= 0) return '—';
    final mbps = bitrate! / 1000000;
    final measured = '${mbps.toStringAsFixed(mbps >= 10 ? 0 : 1)} Mbps';
    if (requestedBitrate == null || requestedBitrate! <= 0) return measured;
    final req = requestedBitrate! / 1000000;
    return '$measured (target ${req.toStringAsFixed(req >= 10 ? 0 : 1)})';
  }

  String get fpsLabel {
    if (fps == null || fps! <= 0) return '—';
    return '${fps!.toStringAsFixed(1)} fps';
  }

  String get fileSizeLabel {
    if (fileSize == null || fileSize! <= 0) return '—';
    final mb = fileSize! / (1024 * 1024);
    if (mb >= 1) return '${mb.toStringAsFixed(1)} MB';
    final kb = fileSize! / 1024;
    return '${kb.toStringAsFixed(0)} KB';
  }

  String get durationLabel {
    if (duration == null || duration! <= 0) return '—';
    final total = duration!.round();
    final m = total ~/ 60;
    final s = total % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  factory RecordingQualityReport.fromMap(Map<Object?, Object?> map) {
    int? asInt(Object? v) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse(v?.toString() ?? '');
    }

    double? asDouble(Object? v) {
      if (v is double) return v;
      if (v is num) return v.toDouble();
      return double.tryParse(v?.toString() ?? '');
    }

    return RecordingQualityReport(
      width: asInt(map['width']),
      height: asInt(map['height']),
      bitrate: asInt(map['bitrate']),
      requestedBitrate: asInt(map['requestedBitrate']),
      codec: map['codec']?.toString(),
      fps: asDouble(map['fps']),
      fileSize: asInt(map['fileSize']),
      duration: asDouble(map['duration']),
      preset: map['preset']?.toString(),
      maxLongEdge: asInt(map['maxLongEdge']),
      hevcAvailable: map['hevcAvailable'] == true,
      selectedPreset: map['selectedPreset']?.toString(),
    );
  }
}
