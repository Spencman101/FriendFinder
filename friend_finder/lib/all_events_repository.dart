import 'package:cloud_functions/cloud_functions.dart';

class EventCity {
  const EventCity({
    required this.city,
    required this.country,
    required this.url,
    this.state,
    this.stateName,
  });

  final String city;
  final String country;
  final String url;
  final String? state;
  final String? stateName;

  factory EventCity.fromJson(Map<String, dynamic> json) {
    return EventCity(
      city: json['city'] as String,
      state: json['state'] as String?,
      stateName: json['state_name'] as String?,
      country: json['country'] as String,
      url: json['url'] as String,
    );
  }
}

class EventDetails {
  const EventDetails({
    required this.id,
    required this.name,
    required this.url,
    required this.startAt,
    required this.endAt,
    required this.startTimestamp,
    required this.endTimestamp,
    required this.displayDate,
    required this.venueName,
    required this.venueAddress,
    required this.categories,
    required this.imageUrl,
    required this.ticketUrl,
    this.description,
  });

  final String id;
  final String name;
  final String url;
  final String startAt;
  final String endAt;
  final int startTimestamp;
  final int endTimestamp;
  final String displayDate;
  final String? venueName;
  final String? venueAddress;
  final List<String> categories;
  final String imageUrl;
  final String ticketUrl;
  final String? description;

  factory EventDetails.fromJson(Map<String, dynamic> json) {
    final display = _asMap(json['display']);
    final venue = _asMap(json['venue']);
    final tickets = _asMap(json['tickets']);
    final description = json['description'] == null
        ? <String, dynamic>{}
        : _asMap(json['description']);

    return EventDetails(
      id: json['event_id'] as String,
      name: json['eventname'] as String,
      url: json['event_url'] as String,
      startAt: json['start_at'] as String,
      endAt: json['end_at'] as String,
      startTimestamp: json['start_ts'] as int,
      endTimestamp: json['end_ts'] as int,
      displayDate: display['full'] as String? ?? display['short'] as String? ?? '',
      venueName: venue['name'] as String?,
      venueAddress: venue['full_address'] as String?,
      categories: _stringList(json['categories']),
      imageUrl: json['thumb_url'] as String? ?? '',
      ticketUrl: tickets['ticket_url'] as String? ?? '',
      description: description['text'] as String? ??
          description['short'] as String?,
    );
  }
}

class EventPage {
  const EventPage({
    required this.events,
    this.code,
    this.message,
  });

  final List<EventDetails> events;
  final String? code;
  final String? message;
}

class AllEventsRepository {
  AllEventsRepository({FirebaseFunctions? functions})
      : _functions =
            functions ?? FirebaseFunctions.instanceFor(region: 'us-central1');

  static const _cacheDuration = Duration(hours: 1);
  static const _detailsCacheDuration = Duration(minutes: 10);
  final FirebaseFunctions _functions;
  final Map<String, _CacheEntry<List<EventCity>>> _cityCache = {};
  final Map<String, _CacheEntry<EventPage>> _pageCache = {};
  final Map<String, _CacheEntry<EventDetails>> _detailsCache = {};

  Future<List<EventCity>> suggestCities(String partialCity) async {
    final key = partialCity.trim().toLowerCase();
    final cached = _getCached(_cityCache, key, _cacheDuration);
    if (cached != null) {
      return cached;
    }

    final result =
        await _functions.httpsCallable('suggestCities').call({'city': key});
    final response = _asMap(result.data);
    final cities = _asList(response['data'])
        .map((item) => EventCity.fromJson(_asMap(item)))
        .toList();
    if (cities.isNotEmpty) {
      _cityCache[key] = _CacheEntry(cities, DateTime.now());
    }
    return cities;
  }

  Future<EventPage> listCityEvents({
    required EventCity city,
    required int page,
    List<String> interests = const [],
  }) async {
    final normalizedInterests =
        interests.map((value) => value.toLowerCase()).toList()..sort();
    final key = [
      city.city,
      city.state ?? '',
      city.country,
      normalizedInterests.join(','),
      page,
    ].join('|');
    final cached = _getCached(_pageCache, key, _cacheDuration);
    if (cached != null) {
      return cached;
    }

    final result = await _functions.httpsCallable('listCityEvents').call({
      'city': city.city,
      if (city.state != null) 'state': city.state,
      'country': city.country,
      'interests': normalizedInterests,
      'page': page,
    });
    final response = _asMap(result.data);
    final events = _asList(response['data'])
        .map((item) => EventDetails.fromJson(_asMap(item)))
        .toList();
    final eventPage = EventPage(
      events: events,
      code: response['code'] as String?,
      message: response['message'] as String?,
    );
    if (events.isNotEmpty) {
      _pageCache[key] = _CacheEntry(eventPage, DateTime.now());
    }
    return eventPage;
  }

  Future<EventDetails> getEventDetails(String eventId) async {
    final cached = _getCached(
      _detailsCache,
      eventId,
      _detailsCacheDuration,
    );
    if (cached != null) {
      return cached;
    }

    final result = await _functions
        .httpsCallable('getEventDetails')
        .call({'eventId': eventId});
    final details = EventDetails.fromJson(_asMap(result.data));
    _detailsCache[eventId] = _CacheEntry(details, DateTime.now());
    return details;
  }

  T? _getCached<T>(
    Map<String, _CacheEntry<T>> cache,
    String key,
    Duration duration,
  ) {
    final entry = cache[key];
    if (entry == null) {
      return null;
    }
    if (DateTime.now().difference(entry.createdAt) >= duration) {
      cache.remove(key);
      return null;
    }
    return entry.value;
  }
}

class _CacheEntry<T> {
  const _CacheEntry(this.value, this.createdAt);

  final T value;
  final DateTime createdAt;
}

Map<String, dynamic> _asMap(Object? value) {
  if (value is Map) {
    return value.map((key, value) => MapEntry(key.toString(), value));
  }
  throw const FormatException('The events function returned an invalid object.');
}

List<Object?> _asList(Object? value) {
  if (value is List) {
    return value.cast<Object?>();
  }
  throw const FormatException('The events function returned an invalid list.');
}

List<String> _stringList(Object? value) {
  if (value is! List) {
    return const [];
  }
  return value.whereType<String>().toList();
}
