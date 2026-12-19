import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

const _distance = Distance();

/// Meters between two points.
double metersBetween(LatLng a, LatLng b) => _distance.as(LengthUnit.Meter, a, b);

/// US-style distance: feet under a tenth of a mile, otherwise miles.
String formatDistance(double meters) {
  final miles = meters / 1609.344;
  if (miles < 0.1) return '${(meters * 3.28084).round()} ft';
  if (miles < 10) return '${miles.toStringAsFixed(1)} mi';
  return '${miles.round()} mi';
}

String formatRating(double? r) => r == null ? '–' : r.toStringAsFixed(1);

String timeAgo(DateTime? t) {
  if (t == null) return '';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'just now';
  if (d.inHours < 1) return '${d.inMinutes}m ago';
  if (d.inDays < 1) return '${d.inHours}h ago';
  if (d.inDays < 30) return '${d.inDays}d ago';
  if (d.inDays < 365) return '${(d.inDays / 30).floor()}mo ago';
  return '${(d.inDays / 365).floor()}y ago';
}

/// Opens turn-by-turn directions in the device's maps app (or Google Maps on web).
Future<void> openDirections(LatLng to) async {
  final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${to.latitude},${to.longitude}');
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}
