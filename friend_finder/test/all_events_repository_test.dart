import 'package:flutter_test/flutter_test.dart';
import 'package:friend_finder/all_events_repository.dart';

void main() {
  test('parses list events without optional descriptions and keeps IDs as strings', () {
    final event = EventDetails.fromJson({
      'event_id': '8000001234509',
      'eventname': 'Outdoor Music',
      'event_url': 'https://allevents.in/austin/outdoor-music',
      'start_at': '2026-12-05T19:00:00-06:00',
      'end_at': '2026-12-05T22:00:00-06:00',
      'start_ts': 1796518800,
      'end_ts': 1796529600,
      'timezone': '-06:00',
      'label': 'upcoming',
      'display': {
        'short': 'Sat, 5 Dec • 7:00PM to 10:00PM',
        'full': 'Sat, 5 Dec 2026 • 7:00 PM to 10:00 PM (CST)',
      },
      'venue': {
        'name': 'Riverside Music Hall',
        'full_address': 'Austin, TX',
        'city': 'Austin',
        'state': 'TX',
        'country': 'United States',
      },
      'categories': ['outdoor', 'music'],
      'thumb_url': 'https://example.com/image.jpg',
      'banner_url': 'https://example.com/banner.jpg',
      'tickets': {
        'ticket_url': 'https://allevents.in/austin/outdoor-music',
        'provider': 'Organizer',
      },
    });

    expect(event.id, '8000001234509');
    expect(event.startAt, '2026-12-05T19:00:00-06:00');
    expect(event.startTimestamp, 1796518800);
    expect(event.displayDate, 'Sat, 5 Dec 2026 • 7:00 PM to 10:00 PM (CST)');
    expect(event.categories, ['outdoor', 'music']);
    expect(event.description, isNull);
  });
}
