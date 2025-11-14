// ============================================
// FILE: lib/models/ar_project.dart
// AR Project data model
// ============================================
import 'package:json_annotation/json_annotation.dart';

part 'ar_project.g.dart';

@JsonSerializable()
class ARProject {
  final String id;
  final String name;
  final String? description;
  final TargetImage targetImage;
  final ARContent content;
  final ARSettings settings;

  ARProject({
    required this.id,
    required this.name,
    this.description,
    required this.targetImage,
    required this.content,
    required this.settings,
  });

  factory ARProject.fromJson(Map<String, dynamic> json) =>
      _$ARProjectFromJson(json);

  Map<String, dynamic> toJson() => _$ARProjectToJson(this);
}

@JsonSerializable()
class TargetImage {
  final String url;
  final String hash;
  final int size;
  final int? width;
  final int? height;

  TargetImage({
    required this.url,
    required this.hash,
    required this.size,
    this.width,
    this.height,
  });

  factory TargetImage.fromJson(Map<String, dynamic> json) =>
      _$TargetImageFromJson(json);

  Map<String, dynamic> toJson() => _$TargetImageToJson(this);
}

@JsonSerializable()
class ARContent {
  final String url;
  final String type; // 'image', 'video', '3d_model'
  final int size;
  final String? mimeType;
  final int? duration;
  final String? thumbnailUrl;

  ARContent({
    required this.url,
    required this.type,
    required this.size,
    this.mimeType,
    this.duration,
    this.thumbnailUrl,
  });

  factory ARContent.fromJson(Map<String, dynamic> json) =>
      _$ARContentFromJson(json);

  Map<String, dynamic> toJson() => _$ARContentToJson(this);
}

@JsonSerializable()
class ARSettings {
  final String trackingQuality; // 'low', 'medium', 'high'
  final bool autoPlay;
  final bool loopContent;
  final double contentScale;

  ARSettings({
    required this.trackingQuality,
    required this.autoPlay,
    required this.loopContent,
    this.contentScale = 1.0,
  });

  factory ARSettings.fromJson(Map<String, dynamic> json) =>
      _$ARSettingsFromJson(json);

  Map<String, dynamic> toJson() => _$ARSettingsToJson(this);
}
