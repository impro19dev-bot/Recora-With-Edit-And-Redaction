import 'dart:convert';

/// Normalized rectangle (0–1) relative to the video frame.
/// Optional [startTimeFraction]/[endTimeFraction] limit when the cover is active.
class BlurRegion {
  const BlurRegion({
    required this.id,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    this.startTimeFraction,
    this.endTimeFraction,
  });

  final String id;
  final double left;
  final double top;
  final double width;
  final double height;

  /// Inclusive start of cover window (0–1). Null = entire video.
  final double? startTimeFraction;

  /// Exclusive/end of cover window (0–1). Null = entire video.
  final double? endTimeFraction;

  bool get isTimed =>
      startTimeFraction != null &&
      endTimeFraction != null &&
      endTimeFraction! > startTimeFraction!;

  bool isActiveAt(double timeFraction) {
    if (!isTimed) return true;
    return timeFraction >= startTimeFraction! &&
        timeFraction <= endTimeFraction!;
  }

  BlurRegion copyWith({
    String? id,
    double? left,
    double? top,
    double? width,
    double? height,
    double? startTimeFraction,
    double? endTimeFraction,
    bool clearTiming = false,
  }) {
    return BlurRegion(
      id: id ?? this.id,
      left: left ?? this.left,
      top: top ?? this.top,
      width: width ?? this.width,
      height: height ?? this.height,
      startTimeFraction:
          clearTiming ? null : (startTimeFraction ?? this.startTimeFraction),
      endTimeFraction:
          clearTiming ? null : (endTimeFraction ?? this.endTimeFraction),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'left': left,
        'top': top,
        'width': width,
        'height': height,
        if (startTimeFraction != null) 'startTimeFraction': startTimeFraction,
        if (endTimeFraction != null) 'endTimeFraction': endTimeFraction,
      };

  factory BlurRegion.fromJson(Map<String, dynamic> json) {
    return BlurRegion(
      id: json['id'] as String,
      left: (json['left'] as num).toDouble(),
      top: (json['top'] as num).toDouble(),
      width: (json['width'] as num).toDouble(),
      height: (json['height'] as num).toDouble(),
      startTimeFraction: (json['startTimeFraction'] as num?)?.toDouble(),
      endTimeFraction: (json['endTimeFraction'] as num?)?.toDouble(),
    );
  }

  static List<BlurRegion> listFromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((e) => BlurRegion.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static String listToJsonString(List<BlurRegion> regions) {
    return jsonEncode(regions.map((r) => r.toJson()).toList());
  }
}
