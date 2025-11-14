// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ar_project.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ARProject _$ARProjectFromJson(Map<String, dynamic> json) => ARProject(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      targetImage:
          TargetImage.fromJson(json['targetImage'] as Map<String, dynamic>),
      content: ARContent.fromJson(json['content'] as Map<String, dynamic>),
      settings: ARSettings.fromJson(json['settings'] as Map<String, dynamic>),
    );

Map<String, dynamic> _$ARProjectToJson(ARProject instance) => <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'description': instance.description,
      'targetImage': instance.targetImage,
      'content': instance.content,
      'settings': instance.settings,
    };

TargetImage _$TargetImageFromJson(Map<String, dynamic> json) => TargetImage(
      url: json['url'] as String,
      hash: json['hash'] as String,
      size: (json['size'] as num).toInt(),
      width: (json['width'] as num?)?.toInt(),
      height: (json['height'] as num?)?.toInt(),
    );

Map<String, dynamic> _$TargetImageToJson(TargetImage instance) =>
    <String, dynamic>{
      'url': instance.url,
      'hash': instance.hash,
      'size': instance.size,
      'width': instance.width,
      'height': instance.height,
    };

ARContent _$ARContentFromJson(Map<String, dynamic> json) => ARContent(
      url: json['url'] as String,
      type: json['type'] as String,
      size: (json['size'] as num).toInt(),
      mimeType: json['mimeType'] as String?,
      duration: (json['duration'] as num?)?.toInt(),
      thumbnailUrl: json['thumbnailUrl'] as String?,
    );

Map<String, dynamic> _$ARContentToJson(ARContent instance) => <String, dynamic>{
      'url': instance.url,
      'type': instance.type,
      'size': instance.size,
      'mimeType': instance.mimeType,
      'duration': instance.duration,
      'thumbnailUrl': instance.thumbnailUrl,
    };

ARSettings _$ARSettingsFromJson(Map<String, dynamic> json) => ARSettings(
      trackingQuality: json['trackingQuality'] as String,
      autoPlay: json['autoPlay'] as bool,
      loopContent: json['loopContent'] as bool,
      contentScale: (json['contentScale'] as num?)?.toDouble() ?? 1.0,
    );

Map<String, dynamic> _$ARSettingsToJson(ARSettings instance) =>
    <String, dynamic>{
      'trackingQuality': instance.trackingQuality,
      'autoPlay': instance.autoPlay,
      'loopContent': instance.loopContent,
      'contentScale': instance.contentScale,
    };
