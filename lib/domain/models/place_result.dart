class PlaceSearchResult {
  const PlaceSearchResult({
    required this.name,
    required this.subtitle,
    required this.latitude,
    required this.longitude,
    this.isOfflineMatch = false,
  });

  final String name;
  final String subtitle;
  final double latitude;
  final double longitude;
  final bool isOfflineMatch;
}
