import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'all_events_repository.dart';

class EventDetailsPage extends StatefulWidget {
  const EventDetailsPage({
    required this.event,
    required this.repository,
    super.key,
  });

  final EventDetails event;
  final AllEventsRepository repository;

  @override
  State<EventDetailsPage> createState() => _EventDetailsPageState();
}

class _EventDetailsPageState extends State<EventDetailsPage> {
  late Future<EventDetails> _details;

  @override
  void initState() {
    super.initState();
    _details = widget.repository.getEventDetails(widget.event.id);
  }

  Future<void> _openLink(String url) async {
    try {
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open this link.')),
        );
      }
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message ?? error.code)),
        );
      }
    } on MissingPluginException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message ?? 'Could not open this link.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Event Details')),
      body: FutureBuilder<EventDetails>(
        future: _details,
        builder: (context, snapshot) {
          final event = snapshot.data ?? widget.event;
          if (snapshot.hasError) {
            return _buildDetails(
              event,
              error: snapshot.error.toString(),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return _buildDetails(event, isLoading: true);
          }
          return _buildDetails(event);
        },
      ),
    );
  }

  Widget _buildDetails(
    EventDetails event, {
    bool isLoading = false,
    String? error,
  }) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (event.imageUrl.isNotEmpty)
          Image.network(
            event.imageUrl,
            height: 220,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) =>
                const SizedBox(height: 12),
          ),
        const SizedBox(height: 16),
        Text(event.name, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text(event.displayDate),
        if (event.venueName != null) ...[
          const SizedBox(height: 8),
          Text(event.venueName!),
        ],
        if (event.venueAddress != null) ...[
          const SizedBox(height: 4),
          Text(event.venueAddress!),
        ],
        if (event.categories.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: event.categories.map((category) {
              return Chip(label: Text(category));
            }).toList(),
          ),
        ],
        if (isLoading) ...[
          const SizedBox(height: 16),
          const Center(child: CircularProgressIndicator()),
        ],
        if (error != null) ...[
          const SizedBox(height: 16),
          Text(
            'Could not load full event details: $error',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        if (event.description != null) ...[
          const SizedBox(height: 16),
          Text(event.description!),
        ],
        const SizedBox(height: 20),
        if (event.ticketUrl.isNotEmpty)
          ElevatedButton(
            onPressed: () => _openLink(event.ticketUrl),
            child: const Text('Tickets / Event page'),
          ),
      ],
    );
  }
}
