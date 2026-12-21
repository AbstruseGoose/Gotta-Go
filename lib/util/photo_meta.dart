/// Reads the details a phone stores inside a photo (EXIF): when it was taken,
/// the camera, where, and its size. Anything missing is just null; photos from
/// the web picker usually have none of it.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:exif/exif.dart';
import 'package:flutter/foundation.dart' show debugPrint;

class PhotoMeta {
  const PhotoMeta({this.takenAt, this.camera, this.lat, this.lng, this.width, this.height});

  final DateTime? takenAt;
  final String? camera;
  final double? lat;
  final double? lng;
  final int? width;
  final int? height;

  Map<String, dynamic> toRow() => {
        if (takenAt != null) 'taken_at': takenAt!.toUtc().toIso8601String(),
        if (camera != null) 'camera': camera,
        if (lat != null && lng != null) ...{'photo_lat': lat, 'photo_lng': lng},
        if (width != null) 'width': width,
        if (height != null) 'height': height,
      };
}

Future<PhotoMeta> readPhotoMeta(Uint8List bytes) async {
  DateTime? takenAt;
  String? camera;
  double? lat, lng;
  int? width, height;

  try {
    final tags = await readExifFromBytes(bytes);
    String? tag(String name) {
      final v = tags[name]?.printable.trim();
      return (v == null || v.isEmpty) ? null : v;
    }

    takenAt = parseExifDate(tag('EXIF DateTimeOriginal') ?? tag('EXIF DateTimeDigitized') ?? tag('Image DateTime'),
        offset: tag('EXIF OffsetTimeOriginal'));

    final make = tag('Image Make');
    final model = tag('Image Model');
    if (model != null) {
      camera = (make != null && !model.toLowerCase().startsWith(make.toLowerCase().split(' ').first))
          ? '$make $model'
          : model;
      if (camera.length > 80) camera = camera.substring(0, 80);
    }

    lat = parseGpsCoordinate(tag('GPS GPSLatitude'), tag('GPS GPSLatitudeRef'));
    lng = parseGpsCoordinate(tag('GPS GPSLongitude'), tag('GPS GPSLongitudeRef'));
    if (lat == null || lng == null || (lat == 0 && lng == 0)) lat = lng = null;
  } catch (e) {
    debugPrint('no EXIF: $e');
  }

  try {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    width = descriptor.width;
    height = descriptor.height;
    descriptor.dispose();
    buffer.dispose();
  } catch (_) {}

  return PhotoMeta(takenAt: takenAt, camera: camera, lat: lat, lng: lng, width: width, height: height);
}

/// "2026:12:20 14:03:11" (camera's local time), with an optional "-05:00".
DateTime? parseExifDate(String? raw, {String? offset}) {
  if (raw == null) return null;
  final m = RegExp(r'^(\d{4}):(\d{2}):(\d{2})[ T](\d{2}):(\d{2}):(\d{2})').firstMatch(raw);
  if (m == null) return null;
  final p = [for (var i = 1; i <= 6; i++) int.parse(m.group(i)!)];
  if (p[0] < 1990 || p[1] < 1 || p[1] > 12 || p[2] < 1 || p[2] > 31) return null;
  final o = offset == null ? null : RegExp(r'^([+-])(\d{2}):(\d{2})').firstMatch(offset);
  if (o != null) {
    final sign = o.group(1) == '-' ? -1 : 1;
    final shift = Duration(hours: int.parse(o.group(2)!), minutes: int.parse(o.group(3)!)) * sign;
    return DateTime.utc(p[0], p[1], p[2], p[3], p[4], p[5]).subtract(shift);
  }
  return DateTime(p[0], p[1], p[2], p[3], p[4], p[5]);
}

/// "[36, 7, 4521/100]" + "N" → 36.12589…
double? parseGpsCoordinate(String? raw, String? ref) {
  if (raw == null) return null;
  final parts = raw.replaceAll(RegExp(r'[\[\]]'), '').split(',').map((s) => s.trim()).toList();
  if (parts.length != 3) return null;
  double? num(String s) {
    if (s.contains('/')) {
      final f = s.split('/');
      final a = double.tryParse(f[0]), b = double.tryParse(f[1]);
      return (a == null || b == null || b == 0) ? null : a / b;
    }
    return double.tryParse(s);
  }

  final d = num(parts[0]), m = num(parts[1]), s = num(parts[2]);
  if (d == null || m == null || s == null) return null;
  var v = d + m / 60 + s / 3600;
  if (ref != null && (ref.toUpperCase().startsWith('S') || ref.toUpperCase().startsWith('W'))) v = -v;
  return v;
}
