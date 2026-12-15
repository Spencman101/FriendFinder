import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_navigation.dart';
import 'all_events_repository.dart';
import 'event_details_page.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF4C6085),
      primary: const Color(0xFF4C6085),
      secondary: const Color(0xFFCF995F),
      tertiary: const Color(0xFF6D9F71),
    );

    return MaterialApp(
      title: 'FriendFinder',
      theme: ThemeData(
        colorScheme: colorScheme,
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            foregroundColor: Colors.black,
            backgroundColor: colorScheme.secondary,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ).copyWith(
            backgroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.pressed)) {
                return colorScheme.tertiary;
              }
              return colorScheme.secondary;
            }),
          ),
        ),
      ),
      home: const MyHomePage(title: 'FriendFinder'),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  final _cityController = TextEditingController();
  late final _eventsRepository = AllEventsRepository();
  final _events = <EventDetails>[];
  List<String> _interests = [];
  EventCity? _selectedCity;
  bool _isSearching = false;
  bool _isLoadingMore = false;
  bool _isLoadingInterests = true;
  bool _filterByInterests = false;
  bool _hasMore = false;
  int _nextPage = 0;
  String? _errorMessage;
  String? _emptyMessage;

  @override
  void initState() {
    super.initState();
    _loadInterests();
  }

  @override
  void dispose() {
    _cityController.dispose();
    super.dispose();
  }

  Future<void> _loadInterests() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        final preferences = await SharedPreferences.getInstance();
        _interests = preferences.getStringList('user_interests') ?? [];
      } else {
        final snapshot = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        final saved = snapshot.data()?['interests'];
        _interests = saved is List ? saved.whereType<String>().toList() : [];
      }
    } on FirebaseException catch (error) {
      _errorMessage = error.message ?? error.code;
    } on PlatformException catch (error) {
      _errorMessage = error.message ?? error.code;
    } on MissingPluginException catch (error) {
      _errorMessage = error.message;
    } finally {
      if (mounted) {
        setState(() => _isLoadingInterests = false);
      }
    }
  }

  Future<void> _searchCity() async {
    final query = _cityController.text.trim();
    if (query.isEmpty || _isSearching || _isLoadingInterests) {
      if (query.isEmpty) {
        _showMessage('Enter a city to search.');
      } else if (_isLoadingInterests) {
        _showMessage('Loading your interests. Please try again shortly.');
      }
      return;
    }

    setState(() {
      _isSearching = true;
      _errorMessage = null;
      _emptyMessage = null;
      _events.clear();
      _selectedCity = null;
      _hasMore = false;
      _nextPage = 0;
    });

    try {
      final suggestions = await _eventsRepository.suggestCities(query);
      if (suggestions.isEmpty) {
        setState(() => _emptyMessage = 'No matching cities found.');
        return;
      }

      final city = suggestions.length == 1
          ? suggestions.single
          : await _chooseCity(suggestions);
      if (city == null || !mounted) {
        return;
      }
      setState(() => _selectedCity = city);
      await _loadEventsPage(city, 0, replace: true);
    } on FirebaseFunctionsException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = _formatFunctionsError(error));
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.message ?? error.code);
      }
    } on FormatException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _isSearching = false);
      }
    }
  }

  Future<EventCity?> _chooseCity(List<EventCity> cities) {
    return showDialog<EventCity>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Choose a city'),
        children: cities.map((city) {
          final region = city.stateName ?? city.state;
          final subtitle = [
            if (region != null && region.isNotEmpty) region,
            city.country,
          ].join(', ');
          return SimpleDialogOption(
            onPressed: () => Navigator.pop(context, city),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(city.city),
                Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Future<void> _loadEventsPage(
    EventCity city,
    int page, {
    required bool replace,
  }) async {
    try {
      final result = await _eventsRepository.listCityEvents(
        city: city,
        interests: _filterByInterests ? _interests : const [],
        page: page,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        if (replace) {
          _events
            ..clear()
            ..addAll(result.events);
        } else {
          final existingIds = _events.map((event) => event.id).toSet();
          _events.addAll(
            result.events.where((event) => !existingIds.contains(event.id)),
          );
        }
        _nextPage = page + 1;
        _hasMore = result.events.isNotEmpty;
        _emptyMessage = _events.isEmpty
            ? result.code == null
                ? 'No events found.'
                : '${result.message ?? 'No events found.'} (${result.code})'
            : null;
        _errorMessage = null;
      });
    } on FirebaseFunctionsException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = _formatFunctionsError(error));
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.message ?? error.code);
      }
    } on FormatException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.message);
      }
    }
  }

  Future<void> _loadMore() async {
    final city = _selectedCity;
    if (city == null || !_hasMore || _isLoadingMore) {
      return;
    }

    setState(() {
      _isLoadingMore = true;
      _errorMessage = null;
    });
    await _loadEventsPage(city, _nextPage, replace: false);
    if (mounted) {
      setState(() => _isLoadingMore = false);
    }
  }

  Future<void> _toggleInterestFilter() async {
    if (_isSearching || _isLoadingMore) {
      _showMessage('Please wait for the current event request to finish.');
      return;
    }
    if (_isLoadingInterests) {
      _showMessage('Loading your interests. Please try again shortly.');
      return;
    }
    if (!_filterByInterests && _interests.isEmpty) {
      _showMessage('Add interests from Account > Interests first.');
      return;
    }

    final enabled = !_filterByInterests;
    setState(() {
      _filterByInterests = enabled;
      _errorMessage = null;
    });
    final city = _selectedCity;
    if (city != null) {
      setState(() {
        _events.clear();
        _hasMore = false;
        _nextPage = 0;
        _emptyMessage = null;
        _isSearching = true;
      });
      await _loadEventsPage(city, 0, replace: true);
      if (mounted) {
        setState(() => _isSearching = false);
      }
    }
  }

  Future<void> _openAccount() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => const AccountNavigation(),
      ),
    );
    if (!mounted) {
      return;
    }
    setState(() => _isLoadingInterests = true);
    await _loadInterests();
    final city = _selectedCity;
    if (_filterByInterests && city != null && mounted) {
      setState(() {
        _events.clear();
        _nextPage = 0;
        _hasMore = false;
        _emptyMessage = null;
        _isSearching = true;
      });
      await _loadEventsPage(city, 0, replace: true);
      if (mounted) {
        setState(() => _isSearching = false);
      }
    }
  }

  Future<void> _openEvent(EventDetails event) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => EventDetailsPage(
          event: event,
          repository: _eventsRepository,
        ),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _formatFunctionsError(FirebaseFunctionsException error) {
    final details = error.details;
    final apiCode = details is Map ? details['code'] : null;
    final message = error.message ?? error.code;
    if (apiCode is String && !message.startsWith('$apiCode:')) {
      return '$apiCode: $message';
    }
    return message;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.primary,
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Account',
            onPressed: _openAccount,
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _cityController,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _searchCity(),
            decoration: InputDecoration(
              hintText: 'Enter city',
              suffixIcon: IconButton(
                tooltip: 'Search events',
                onPressed: _isSearching ? null : _searchCity,
                icon: const Icon(Icons.search),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: _toggleInterestFilter,
              style: ElevatedButton.styleFrom(
                backgroundColor: _filterByInterests
                    ? Theme.of(context).colorScheme.tertiary
                    : Theme.of(context).colorScheme.secondary,
              ),
              icon: const Icon(Icons.filter_list),
              label: Text(
                _filterByInterests
                    ? 'Interests filter on'
                    : 'Filter by interests',
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _selectedCity == null
                ? 'Events near you'
                : 'Events in ${_selectedCity!.city}',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          if (_filterByInterests && _interests.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('Matching: ${_interests.join(', ')}'),
          ],
          if (_isSearching && _events.isEmpty) ...[
            const SizedBox(height: 24),
            const Center(child: CircularProgressIndicator()),
          ],
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          if (_emptyMessage != null && !_isSearching) ...[
            const SizedBox(height: 12),
            Text(_emptyMessage!),
          ],
          if (_events.isNotEmpty) ...[
            const SizedBox(height: 8),
            ..._events.map(_eventCard),
          ],
          if (_hasMore && !_isSearching) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _isLoadingMore ? null : _loadMore,
              child: _isLoadingMore
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Load more events'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _eventCard(EventDetails event) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openEvent(event),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              height: 150,
              child: Image.network(
                event.imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Image.asset(
                  'assets/images/placeholder-image.png',
                  fit: BoxFit.cover,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(event.displayDate),
                  if (event.venueName != null) ...[
                    const SizedBox(height: 4),
                    Text(event.venueName!),
                  ],
                  if (event.venueAddress != null) ...[
                    const SizedBox(height: 4),
                    Text(event.venueAddress!),
                  ],
                  if (event.categories.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      children: event.categories
                          .map((category) => Chip(label: Text(category)))
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
