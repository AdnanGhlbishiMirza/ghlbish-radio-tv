enum Kind { tv, radio }

/// One channel or radio station. [urls] are tried in order until one plays.
///
/// [country] and [language] hold ISO codes, [category] one of [categoryKeys] and
/// [city] the English city name, so they can be shown in any interface language.
/// Text the app does not recognise is kept as the user wrote it. Empty means unknown.
class Station {
  const Station({
    required this.id,
    required this.name,
    required this.kind,
    required this.urls,
    this.latin = '',
    this.country = '',
    this.city = '',
    this.language = '',
    this.category = '',
    this.logo = '',
    this.hls = false,
    this.headers = const {},
  });

  factory Station.fromJson(Map<String, dynamic> j) {
    final urls = (j['urls'] as List).cast<String>();
    return Station(
      id: j['id'] as String? ?? urls.first,
      name: j['name'] as String,
      latin: j['latin'] as String? ?? '',
      kind: Kind.values.byName(j['kind'] as String),
      urls: urls,
      country: j['country'] as String? ?? '',
      city: j['city'] as String? ?? '',
      language: j['language'] as String? ?? '',
      category: j['category'] as String? ?? '',
      logo: j['logo'] as String? ?? '',
      hls: j['hls'] as bool? ?? false,
      headers: (j['headers'] as Map?)?.cast<String, String>() ?? const {},
    );
  }

  final String id;
  final String name;

  /// The name in Latin letters, for interface languages written in them.
  final String latin;
  final Kind kind;
  final List<String> urls;
  final String country;
  final String city;
  final String language;
  final String category;

  /// A picture shipped with the app (assets/…) or a web address.
  final String logo;

  /// The stream is HLS even though its address does not end in .m3u8.
  final bool hls;

  /// Request headers some streams insist on (User-Agent, Referer).
  final Map<String, String> headers;

  Station withLogo(String logo) => Station(
    id: id,
    name: name,
    latin: latin,
    kind: kind,
    urls: urls,
    country: country,
    city: city,
    language: language,
    category: category,
    logo: logo,
    hls: hls,
    headers: headers,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    if (latin.isNotEmpty) 'latin': latin,
    'kind': kind.name,
    'urls': urls,
    'country': country,
    'city': city,
    'language': language,
    'category': category,
    if (logo.isNotEmpty) 'logo': logo,
    if (hls) 'hls': true,
    if (headers.isNotEmpty) 'headers': headers,
  };
}

const categoryKeys = [
  'general', 'news', 'entertainment', 'quran', 'religious', 'sports', 'kids', //
  'movies', 'documentary', 'music', 'culture', 'education', 'business',
];
