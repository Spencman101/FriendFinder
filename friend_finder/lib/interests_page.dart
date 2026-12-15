import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class InterestsPage extends StatefulWidget {
  const InterestsPage({super.key});

  @override
  State<InterestsPage> createState() => _InterestsPageState();
}

class _InterestsPageState extends State<InterestsPage> {
  static const _suggestedInterests = [
    'music',
    'outdoor',
    'food-drinks',
    'sports',
    'workshops',
    'art',
  ];

  final _interestController = TextEditingController();
  final _interests = <String>{};
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;

  User? get _user => FirebaseAuth.instance.currentUser;

  @override
  void initState() {
    super.initState();
    _loadInterests();
  }

  @override
  void dispose() {
    _interestController.dispose();
    super.dispose();
  }

  Future<void> _loadInterests() async {
    final user = _user;
    try {
      if (user == null) {
        final preferences = await SharedPreferences.getInstance();
        _interests
          ..clear()
          ..addAll(preferences.getStringList('user_interests') ?? const []);
      } else {
        final snapshot = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        final saved = snapshot.data()?['interests'];
        if (saved is List) {
          _interests
            ..clear()
            ..addAll(saved.whereType<String>());
        }
      }
    } on FirebaseException catch (error) {
      _errorMessage = error.message ?? error.code;
    } on PlatformException catch (error) {
      _errorMessage = error.message ?? error.code;
    } on MissingPluginException catch (error) {
      _errorMessage = error.message;
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _addInterest(String input) {
    final value = _normalizeInterest(input);
    if (value == null) {
      return;
    }
    setState(() {
      _interests.add(value);
      _interestController.clear();
      _errorMessage = null;
    });
  }

  String? _normalizeInterest(String input) {
    final value = input.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '-');
    if (value.isEmpty) {
      return null;
    }
    if (!RegExp(r'^[a-z0-9-]{1,40}$').hasMatch(value)) {
      setState(() => _errorMessage = 'Use letters, numbers, and hyphens only.');
      return null;
    }
    return value;
  }

  Future<void> _saveInterests() async {
    final user = _user;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      final interests = _interests.toList()..sort();
      if (user == null) {
        final preferences = await SharedPreferences.getInstance();
        await preferences.setStringList('user_interests', interests);
      } else {
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
          {'interests': interests},
          SetOptions(merge: true),
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              user == null
                  ? 'Interests saved on this device.'
                  : 'Interests saved.',
            ),
          ),
        );
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.message ?? error.code);
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.message ?? error.code);
      }
    } on MissingPluginException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Your Interests')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Choose AllEvents category slugs to filter your event results.',
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: _suggestedInterests.map((interest) {
                    final selected = _interests.contains(interest);
                    return FilterChip(
                      label: Text(interest),
                      selected: selected,
                      onSelected: (value) {
                        setState(() {
                          if (value) {
                            _interests.add(interest);
                          } else {
                            _interests.remove(interest);
                          }
                          _errorMessage = null;
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _interestController,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: 'Add a category slug',
                    hintText: 'for example, live-music',
                    suffixIcon: IconButton(
                      tooltip: 'Add interest',
                      onPressed: () => _addInterest(_interestController.text),
                      icon: const Icon(Icons.add),
                    ),
                  ),
                  onSubmitted: _addInterest,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: _interests
                      .map(
                        (interest) => InputChip(
                          label: Text(interest),
                          onDeleted: () =>
                              setState(() => _interests.remove(interest)),
                        ),
                      )
                      .toList(),
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _errorMessage!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ],
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _isSaving ? null : _saveInterests,
                  child: Text(_isSaving ? 'Saving...' : 'Save Interests'),
                ),
              ],
            ),
    );
  }
}
