import 'dart:convert';
import 'dart:html' as html;
import 'dart:math';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

const _dfwCenter = LatLng(32.7767, -96.7970);

final _appState = AppState();

final _navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: 'AIzaSyCGhhHJJUvuFpAv0A-9FVNVX3ycC7uOFc8',
      authDomain: 'dayt-1.firebaseapp.com',
      projectId: 'dayt-1',
      storageBucket: 'dayt-1.firebasestorage.app',
      messagingSenderId: '253746979762',
      appId: '1:253746979762:web:cfc38e8499d62fd4dabaab',
      measurementId: 'G-G0Q1PWRGRN',
    ),
  );
  runApp(const DaytApp());
}

class DaytApp extends StatelessWidget {
  const DaytApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AppStateScope(
      notifier: _appState,
      child: MaterialApp(
        title: 'Dayt',
        debugShowCheckedModeBanner: false,
        navigatorKey: _navigatorKey,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.pinkAccent),
          useMaterial3: true,
          scaffoldBackgroundColor: const Color(0xFFF9F7FB),
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.white,
            foregroundColor: Colors.black,
            elevation: 0,
          ),
          cardTheme: CardTheme(
            color: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        home: const DaytHome(),
      ),
    );
  }
}

class DaytHome extends StatefulWidget {
  const DaytHome({super.key});

  @override
  State<DaytHome> createState() => _DaytHomeState();
}

class _DaytHomeState extends State<DaytHome> {
  int _selectedIndex = 0;
  bool _randomBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeShowWelcome();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isCompact = _isCompact(context);
    final pages = [
      const MapPage(),
      const IdeasPage(),
      const CheckoutPage(),
    ];

    final isWide = MediaQuery.of(context).size.width >= 980;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dayt'),
        actions: [
          if (isCompact)
            TextButton(
              onPressed: () => _showAvailabilitySheet(context),
              child: const Text('When are you free?'),
            )
          else
            TextButton.icon(
              onPressed: () => _showAvailabilitySheet(context),
              icon: const Icon(Icons.calendar_today_outlined),
              label: const Text('When are you free?'),
            ),
          IconButton(
            tooltip: 'Surprise me',
            onPressed: _randomBusy ? null : () => _chooseRandomIdea(context),
            icon: const Icon(Icons.casino, size: 18),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Row(
        children: [
          if (isWide)
            NavigationRail(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (value) {
                setState(() => _selectedIndex = value);
              },
              labelType: NavigationRailLabelType.all,
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(Icons.map_outlined),
                  selectedIcon: Icon(Icons.map),
                  label: Text('Map'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.place_outlined),
                  selectedIcon: Icon(Icons.place),
                  label: Text('Ideas'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.shopping_bag_outlined),
                  selectedIcon: Icon(Icons.shopping_bag),
                  label: Text('Checkout'),
                ),
              ],
            ),
          Expanded(child: pages[_selectedIndex]),
        ],
      ),
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (value) {
                setState(() => _selectedIndex = value);
              },
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.map_outlined),
                  selectedIcon: Icon(Icons.map),
                  label: 'Map',
                ),
                NavigationDestination(
                  icon: Icon(Icons.place_outlined),
                  selectedIcon: Icon(Icons.place),
                  label: 'Ideas',
                ),
                NavigationDestination(
                  icon: Icon(Icons.shopping_bag_outlined),
                  selectedIcon: Icon(Icons.shopping_bag),
                  label: 'Checkout',
                ),
              ],
            ),
    );
  }

  Future<void> _chooseRandomIdea(BuildContext context) async {
    setState(() => _randomBusy = true);
    try {
      final snapshot =
          await FirebaseFirestore.instance.collection('date_ideas').get();
      final ideas = snapshot.docs.map(DateIdea.fromDoc).toList();
      if (ideas.isEmpty) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No ideas yet to choose from.')),
          );
        }
        return;
      }
      final randomIdea = ideas[Random().nextInt(ideas.length)];
      if (context.mounted) {
        await _showIdeaDetails(context, randomIdea);
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to pick a random idea: $error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _randomBusy = false);
      }
    }
  }

  Future<void> _maybeShowWelcome() async {
    if (!kIsWeb) return;
    const storageKey = 'daytWelcomeShown';
    final storage = html.window.localStorage;
    if (storage[storageKey] == 'true') return;
    storage[storageKey] = 'true';
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Welcome'),
        content: const Text(
          'hi Reagan, I made this for you so you can choose effortlessly :) '
          "If you cant decide, the dice at the top will choose for you :) "
          'hope you like it!',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }
}

class MapPage extends StatefulWidget {
  const MapPage({super.key});

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  String _selectedCategory = 'All';

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final isCompact = _isCompact(context);
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('date_ideas')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        final ideas = snapshot.data?.docs
                .map((doc) => DateIdea.fromDoc(doc))
                .toList() ??
            [];
        final filtered = _selectedCategory == 'All'
            ? ideas
            : ideas.where((idea) => idea.category == _selectedCategory).toList();
        final chips = [
          _CategoryChip(
            label: 'All',
            isSelected: _selectedCategory == 'All',
            onTap: () => setState(() => _selectedCategory = 'All'),
          ),
          for (final category in DateIdeaCategories.values)
            _CategoryChip(
              label: category,
              isSelected: _selectedCategory == category,
              onTap: () => setState(() => _selectedCategory = category),
            ),
        ];

        return AnimatedBuilder(
          animation: appState,
          builder: (context, _) {
            return Stack(
              children: [
                FlutterMap(
                  options: MapOptions(
                    initialCenter: _dfwCenter,
                    initialZoom: 10,
                    minZoom: 9,
                    maxZoom: 16,
                    onTap: (_, point) =>
                        _maybeUpdateLocation(appState, point, context),
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.drag |
                          InteractiveFlag.pinchZoom |
                          InteractiveFlag.doubleTapZoom |
                          InteractiveFlag.scrollWheelZoom,
                    ),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://{s}.basemaps.cartocdn.com/light_nolabels/{z}/{x}/{y}{r}.png',
                      subdomains: const ['a', 'b', 'c', 'd'],
                      userAgentPackageName: 'dayt',
                    ),
                    TileLayer(
                      urlTemplate:
                          'https://{s}.basemaps.cartocdn.com/light_only_labels/{z}/{x}/{y}{r}.png',
                      subdomains: const ['a', 'b', 'c', 'd'],
                      userAgentPackageName: 'dayt',
                    ),
                    MarkerLayer(
                      markers: filtered.map(_buildMarker).toList(),
                    ),
                  ],
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  top: 16,
                  child: SafeArea(
                    bottom: false,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: isCompact
                            ? SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: chips
                                      .map(
                                        (chip) => Padding(
                                          padding:
                                              const EdgeInsets.only(right: 8),
                                          child: chip,
                                        ),
                                      )
                                      .toList(),
                                ),
                              )
                            : Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: chips,
                              ),
                      ),
                    ),
                  ),
                ),
                if (appState.pendingLocationIdea != null)
                  Positioned(
                    left: 16,
                    right: 16,
                    top: 78,
                    child: SafeArea(
                      bottom: false,
                      child: Card(
                        color: const Color(0xFFFCEEF3),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              const Icon(Icons.place, color: Colors.pinkAccent),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Tap on the map to set the correct location.',
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                              ),
                              TextButton(
                                onPressed: appState.clearLocationPick,
                                child: const Text('Cancel'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  right: 24,
                  bottom: 24,
                  child: FilledButton.icon(
                    onPressed: () => _showAddIdeaSheet(context),
                    icon: const Icon(Icons.add_location_alt_outlined),
                    label: const Text('Add idea'),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Marker _buildMarker(DateIdea idea) {
    return Marker(
      width: 44,
      height: 44,
      point: LatLng(idea.lat, idea.lng),
      child: GestureDetector(
        onTap: () => _showIdeaDetails(context, idea),
        child: Container(
          decoration: BoxDecoration(
            color: idea.categoryColor.withOpacity(0.9),
            shape: BoxShape.circle,
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Icon(idea.categoryIcon, color: Colors.white),
        ),
      ),
    );
  }

  Future<void> _maybeUpdateLocation(
    AppState appState,
    LatLng point,
    BuildContext context,
  ) async {
    final idea = appState.pendingLocationIdea;
    if (idea == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('date_ideas')
          .doc(idea.id)
          .update({
        'lat': point.latitude,
        'lng': point.longitude,
      });
      appState.clearLocationPick();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location updated.')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to update location: $error')),
        );
      }
    }
  }
}

class IdeasPage extends StatefulWidget {
  const IdeasPage({super.key});

  @override
  State<IdeasPage> createState() => _IdeasPageState();
}

class _IdeasPageState extends State<IdeasPage> {
  String _selectedCategory = 'All';

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('date_ideas')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        final ideas = snapshot.data?.docs
                .map((doc) => DateIdea.fromDoc(doc))
                .toList() ??
            [];
        final filtered = _selectedCategory == 'All'
            ? ideas
            : ideas.where((idea) => idea.category == _selectedCategory).toList();

        return ListView(
          padding: _pagePadding(context),
          children: [
            const Text(
              'Browse date ideas',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            const Text(
              'Pick a category and add favorites to your plan.',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _CategoryChip(
                  label: 'All',
                  isSelected: _selectedCategory == 'All',
                  onTap: () => setState(() => _selectedCategory = 'All'),
                ),
                for (final category in DateIdeaCategories.values)
                  _CategoryChip(
                    label: category,
                    isSelected: _selectedCategory == category,
                    onTap: () => setState(() => _selectedCategory = category),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (filtered.isEmpty)
              const _EmptyState(
                title: 'No ideas yet',
                subtitle: 'Add the first DFW date idea to get started.',
              ),
            for (final idea in filtered)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _IdeaCard(
                  idea: idea,
                  onTap: () => _showIdeaDetails(context, idea),
                  onAdd: () => appState.addToPlan(idea),
                ),
              ),
          ],
        );
      },
    );
  }
}

class CheckoutPage extends StatelessWidget {
  const CheckoutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) {
        final items = appState.planItems;
        final dateText = appState.date == null
            ? 'Select date'
            : DateFormat.yMMMMd().format(appState.date!);

        return ListView(
          padding: _pagePadding(context),
          children: [
            const Text(
              'Checkout',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            const Text(
              'Finalize your plan and set the best times for the date.',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 20),
            if (items.isEmpty)
              const _EmptyState(
                title: 'No items in your plan',
                subtitle: 'Add date ideas from the map or ideas list.',
              ),
            if (items.isNotEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Your plan',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final idea in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: idea.categoryColor,
                                child: Icon(
                                  idea.categoryIcon,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      idea.title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      idea.address,
                                      style: const TextStyle(
                                        color: Colors.black54,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () => appState.removeFromPlan(idea.id),
                                icon: const Icon(Icons.close),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Date timing',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Date day'),
                      subtitle: Text(dateText),
                      trailing: const Icon(Icons.calendar_today_outlined),
                      onTap: () => _pickDate(context, appState),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Best start time'),
                      subtitle: Text(appState.startTimeLabel),
                      trailing: const Icon(Icons.schedule),
                      onTap: () => _pickStartTime(context, appState),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Best end time'),
                      subtitle: Text(appState.endTimeLabel),
                      trailing: const Icon(Icons.schedule),
                      onTap: () => _pickEndTime(context, appState),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: items.isEmpty
                  ? null
                  : () async {
                      await appState.submitPlan();
                      if (context.mounted) {
                        showDialog<void>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('Plan confirmed'),
                            content: const Text(
                              'Your Dayt plan is saved. No payment was processed.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('Close'),
                              ),
                            ],
                          ),
                        );
                      }
                    },
              child: const Text('Confirm plan'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _pickDate(BuildContext context, AppState appState) async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 1),
      initialDate: appState.date ?? now,
    );
    if (selected != null) {
      appState.updateDate(selected);
    }
  }

  Future<void> _pickStartTime(BuildContext context, AppState appState) async {
    final selected = await showTimePicker(
      context: context,
      initialTime: appState.startTime ?? const TimeOfDay(hour: 18, minute: 0),
    );
    if (selected != null) {
      appState.updateStartTime(selected);
    }
  }

  Future<void> _pickEndTime(BuildContext context, AppState appState) async {
    final selected = await showTimePicker(
      context: context,
      initialTime: appState.endTime ?? const TimeOfDay(hour: 22, minute: 0),
    );
    if (selected != null) {
      appState.updateEndTime(selected);
    }
  }
}

class _IdeaCard extends StatelessWidget {
  const _IdeaCard({
    required this.idea,
    required this.onTap,
    required this.onAdd,
  });

  final DateIdea idea;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: idea.categoryColor,
          child: Icon(idea.categoryIcon, color: Colors.white),
        ),
        title: Text(idea.title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${idea.address} • ${idea.bestTimeLabel}'),
            if (idea.link.isNotEmpty) ...[
              const SizedBox(height: 6),
              InkWell(
                onTap: () => _openLink(context, idea.link),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(Icons.link, size: 14, color: Colors.black54),
                    SizedBox(width: 4),
                    Text(
                      'View link',
                      style: TextStyle(
                        color: Colors.black54,
                        decoration: TextDecoration.underline,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        trailing: FilledButton(
          onPressed: onAdd,
          child: const Text('Add to plan'),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(subtitle, style: const TextStyle(color: Colors.black54)),
          ],
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onTap(),
    );
  }
}

bool _isCompact(BuildContext context) =>
    MediaQuery.of(context).size.width < 600;

EdgeInsets _pagePadding(BuildContext context) {
  final inset = _isCompact(context) ? 16.0 : 24.0;
  return EdgeInsets.all(inset);
}

class AppState extends ChangeNotifier {
  final List<DateIdea> _planItems = [];
  DateTime? _date;
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  DateIdea? _pendingLocationIdea;

  List<DateIdea> get planItems => List.unmodifiable(_planItems);
  DateTime? get date => _date;
  TimeOfDay? get startTime => _startTime;
  TimeOfDay? get endTime => _endTime;
  DateIdea? get pendingLocationIdea => _pendingLocationIdea;

  String get startTimeLabel =>
      _formatTime(_startTime, fallback: 'Choose a start time');

  String get endTimeLabel =>
      _formatTime(_endTime, fallback: 'Choose an end time');

  void addToPlan(DateIdea idea) {
    if (_planItems.any((item) => item.id == idea.id)) return;
    _planItems.add(idea);
    notifyListeners();
  }

  void removeFromPlan(String id) {
    _planItems.removeWhere((item) => item.id == id);
    notifyListeners();
  }

  void updateDate(DateTime date) {
    _date = date;
    notifyListeners();
  }

  void updateStartTime(TimeOfDay time) {
    _startTime = time;
    notifyListeners();
  }

  void updateEndTime(TimeOfDay time) {
    _endTime = time;
    notifyListeners();
  }

  void startLocationPick(DateIdea idea) {
    _pendingLocationIdea = idea;
    notifyListeners();
  }

  void clearLocationPick() {
    _pendingLocationIdea = null;
    notifyListeners();
  }

  Future<void> submitPlan() async {
    if (_planItems.isEmpty) return;
    await FirebaseFirestore.instance.collection('plans').add({
      'createdAt': FieldValue.serverTimestamp(),
      'date': _date?.toIso8601String(),
      'bestStartTime':
          _formatTime(_startTime, fallback: 'Not specified'),
      'bestEndTime':
          _formatTime(_endTime, fallback: 'Not specified'),
      'items': _planItems.map((idea) => idea.toPlanMap()).toList(),
    });
    _planItems.clear();
    notifyListeners();
  }

  String _formatTime(TimeOfDay? time, {required String fallback}) {
    if (time == null) return fallback;
    final context = _navigatorKey.currentContext;
    if (context == null) {
      final hour = time.hour.toString().padLeft(2, '0');
      final minute = time.minute.toString().padLeft(2, '0');
      return '$hour:$minute';
    }
    return time.format(context);
  }
}

class AppStateScope extends InheritedNotifier<AppState> {
  const AppStateScope({
    super.key,
    required AppState notifier,
    required super.child,
  }) : super(notifier: notifier);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppStateScope>();
    return scope!.notifier!;
  }
}

class DateIdea {
  DateIdea({
    required this.id,
    required this.title,
    required this.category,
    required this.address,
    required this.lat,
    required this.lng,
    required this.bestTime,
    required this.link,
  });

  final String id;
  final String title;
  final String category;
  final String address;
  final double lat;
  final double lng;
  final String bestTime;
  final String link;

  String get bestTimeLabel => bestTime.isEmpty ? 'Flexible' : bestTime;

  IconData get categoryIcon => DateIdeaCategories.iconFor(category);

  Color get categoryColor => DateIdeaCategories.colorFor(category);

  Map<String, dynamic> toMap() => {
        'title': title,
        'category': category,
        'address': address,
        'lat': lat,
        'lng': lng,
        'bestTime': bestTime,
        'link': link,
        'createdAt': FieldValue.serverTimestamp(),
      };

  Map<String, dynamic> toPlanMap() => {
        'id': id,
        'title': title,
        'category': category,
        'address': address,
        'link': link,
      };

  factory DateIdea.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final resolved = resolveLatLng(
      address: data['address'] ?? '',
      lat: (data['lat'] as num?)?.toDouble(),
      lng: (data['lng'] as num?)?.toDouble(),
    );
    return DateIdea(
      id: doc.id,
      title: data['title'] ?? 'Untitled idea',
      category: data['category'] ?? 'Other',
      address: data['address'] ?? 'DFW',
      lat: resolved.latitude,
      lng: resolved.longitude,
      bestTime: data['bestTime'] ?? '',
      link: data['link'] ?? '',
    );
  }
}

class DateIdeaCategories {
  static const values = [
    'Food',
    'Adventure',
    'Arts',
    'Outdoors',
    'Nightlife',
    'Relax',
    'Shopping',
  ];

  static IconData iconFor(String category) {
    switch (category) {
      case 'Food':
        return Icons.restaurant;
      case 'Adventure':
        return Icons.park;
      case 'Arts':
        return Icons.palette;
      case 'Outdoors':
        return Icons.terrain;
      case 'Nightlife':
        return Icons.nightlife;
      case 'Relax':
        return Icons.spa;
      case 'Shopping':
        return Icons.shopping_bag;
      default:
        return Icons.place;
    }
  }

  static Color colorFor(String category) {
    switch (category) {
      case 'Food':
        return Colors.deepOrange;
      case 'Adventure':
        return Colors.teal;
      case 'Arts':
        return Colors.purple;
      case 'Outdoors':
        return Colors.green;
      case 'Nightlife':
        return Colors.indigo;
      case 'Relax':
        return Colors.pink;
      case 'Shopping':
        return Colors.blueGrey;
      default:
        return Colors.blueGrey;
    }
  }
}

LatLng resolveLatLng({
  required String address,
  double? lat,
  double? lng,
}) {
  if (lat != null && lng != null) {
    return LatLng(lat, lng);
  }

  final normalized = address.toLowerCase();
  final cityMatches = {
    'dallas': const LatLng(32.7767, -96.7970),
    'fort worth': const LatLng(32.7555, -97.3308),
    'arlington': const LatLng(32.7357, -97.1081),
    'plano': const LatLng(33.0198, -96.6989),
    'frisco': const LatLng(33.1507, -96.8236),
    'irving': const LatLng(32.8140, -96.9489),
    'grand prairie': const LatLng(32.7459, -96.9978),
    'garland': const LatLng(32.9126, -96.6389),
  };

  for (final entry in cityMatches.entries) {
    if (normalized.contains(entry.key)) {
      return entry.value;
    }
  }

  return _dfwCenter;
}

Future<LatLng?> geocodeAddress(String address) async {
  try {
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'format': 'json',
      'q': address,
      'limit': '1',
    });
    final response = await http
        .get(uri, headers: {'User-Agent': 'dayt-app/1.0'})
        .timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) return null;
    final data = jsonDecode(response.body);
    if (data is! List || data.isEmpty) return null;
    final item = data.first as Map<String, dynamic>;
    final lat = double.tryParse(item['lat']?.toString() ?? '');
    final lon = double.tryParse(item['lon']?.toString() ?? '');
    if (lat == null || lon == null) return null;
    return LatLng(lat, lon);
  } catch (_) {
    return null;
  }
}

Uri? _normalizeLink(String rawLink) {
  final trimmed = rawLink.trim();
  if (trimmed.isEmpty) return null;
  final uri = Uri.tryParse(trimmed);
  return (uri != null && uri.hasScheme)
      ? uri
      : Uri.tryParse('https://$trimmed');
}

Future<void> _openLink(BuildContext context, String rawLink) async {
  final resolved = _normalizeLink(rawLink);
  if (resolved == null || !await canLaunchUrl(resolved)) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to open link.')),
      );
    }
    return;
  }
  await launchUrl(resolved, mode: LaunchMode.externalApplication);
}

Widget _linkPreview(String link) {
  final resolved = _normalizeLink(link);
  if (resolved == null) return const SizedBox.shrink();
  if (!kIsWeb) {
    return const SizedBox.shrink();
  }
  final viewType = 'link-preview-${resolved.toString().hashCode}';
  _previewRegistry.putIfAbsent(viewType, () {
    // ignore: undefined_prefixed_name
    ui.platformViewRegistry.registerViewFactory(
      viewType,
      (int viewId) => html.IFrameElement()
        ..src = resolved.toString()
        ..style.border = '0'
        ..style.width = '100%'
        ..style.height = '100%'
        ..allow = 'fullscreen',
    );
    return viewType;
  });
  return ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: Container(
      height: 180,
      color: const Color(0xFFF2EEF2),
      child: HtmlElementView(viewType: viewType),
    ),
  );
}

final Map<String, String> _previewRegistry = {};

void _debugLog(String message) {
  // ignore: avoid_print
  print('[Dayt] $message');
}

Future<void> _showIdeaDetails(BuildContext context, DateIdea idea) async {
  final appState = AppStateScope.of(context);
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 20,
        right: 20,
        top: 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: idea.categoryColor,
                child: Icon(idea.categoryIcon, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      idea.title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      idea.category,
                      style: const TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.place_outlined, size: 18),
              const SizedBox(width: 6),
              Expanded(child: Text(idea.address)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.schedule, size: 18),
              const SizedBox(width: 6),
              Text(idea.bestTimeLabel),
            ],
          ),
          if (idea.link.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.link, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    idea.link,
                    style: const TextStyle(color: Colors.black54),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _linkPreview(idea.link),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _openLink(context, idea.link),
                icon: const Icon(Icons.open_in_new),
                label: const Text('Open in new tab'),
              ),
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () {
                appState.addToPlan(idea);
                Navigator.pop(context);
              },
              child: const Text('Add to plan'),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _showEditIdeaSheet(context, idea),
              icon: const Icon(Icons.edit),
              label: const Text('Edit idea'),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    ),
  );
}

Future<void> _showAddIdeaSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => const AddIdeaSheet(),
  );
}

Future<void> _showAvailabilitySheet(BuildContext context) async {
  final selectedCategories = <String>{};
  TimeOfDay? selectedTime;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
              left: 20,
              right: 20,
              top: 16,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'When are you free?',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Preferred time'),
                    subtitle: Text(
                      selectedTime == null
                          ? 'Select a time'
                          : selectedTime!.format(context),
                    ),
                    trailing: const Icon(Icons.schedule),
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime:
                            selectedTime ?? const TimeOfDay(hour: 19, minute: 0),
                      );
                      if (picked != null) {
                        setState(() => selectedTime = picked);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'What would you like to do?',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final category in DateIdeaCategories.values)
                        FilterChip(
                          label: Text(category),
                          selected: selectedCategories.contains(category),
                          onSelected: (value) {
                            setState(() {
                              if (value) {
                                selectedCategories.add(category);
                              } else {
                                selectedCategories.remove(category);
                              }
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () async {
                        Navigator.pop(context);
                        await _showSuggestions(
                          context,
                          selectedCategories: selectedCategories.toList(),
                          preferredTime: selectedTime,
                        );
                      },
                      child: const Text('Show suggestions'),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

Future<void> _showSuggestions(
  BuildContext context, {
  required List<String> selectedCategories,
  required TimeOfDay? preferredTime,
}) async {
  final snapshot = await FirebaseFirestore.instance.collection('date_ideas').get();
  var ideas = snapshot.docs.map(DateIdea.fromDoc).toList();
  if (selectedCategories.isNotEmpty) {
    ideas = ideas
        .where((idea) => selectedCategories.contains(idea.category))
        .toList();
  }

  if (!context.mounted) return;
  final timeLabel = preferredTime == null
      ? 'Any time'
      : preferredTime.format(context);
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 20,
          right: 20,
          top: 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Your suggestions',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                'Preferred time: $timeLabel',
                style: const TextStyle(color: Colors.black54),
              ),
              if (selectedCategories.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Categories: ${selectedCategories.join(', ')}',
                  style: const TextStyle(color: Colors.black54),
                ),
              ],
              const SizedBox(height: 12),
              if (ideas.isEmpty)
                const _EmptyState(
                  title: 'No matches yet',
                  subtitle: 'Try different categories or add more ideas.',
                ),
              for (final idea in ideas)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _IdeaCard(
                    idea: idea,
                    onTap: () => _showIdeaDetails(context, idea),
                    onAdd: () => AppStateScope.of(context).addToPlan(idea),
                  ),
                ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> _showEditIdeaSheet(BuildContext context, DateIdea idea) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => EditIdeaSheet(idea: idea),
  );
}

class EditIdeaSheet extends StatefulWidget {
  const EditIdeaSheet({super.key, required this.idea});

  final DateIdea idea;

  @override
  State<EditIdeaSheet> createState() => _EditIdeaSheetState();
}

class _EditIdeaSheetState extends State<EditIdeaSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _addressController;
  late final TextEditingController _bestTimeController;
  late final TextEditingController _linkController;
  late final TextEditingController _latController;
  late final TextEditingController _lngController;
  late String _selectedCategory;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.idea.title);
    _addressController = TextEditingController(text: widget.idea.address);
    _bestTimeController = TextEditingController(text: widget.idea.bestTime);
    _linkController = TextEditingController(text: widget.idea.link);
    _latController = TextEditingController(text: widget.idea.lat.toString());
    _lngController = TextEditingController(text: widget.idea.lng.toString());
    _selectedCategory = widget.idea.category;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _addressController.dispose();
    _bestTimeController.dispose();
    _linkController.dispose();
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
  }

  Future<void> _updateIdea() async {
    final title = _titleController.text.trim();
    final address = _addressController.text.trim();
    if (title.isEmpty || address.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Name and address are required.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final lat = double.tryParse(_latController.text.trim());
      final lng = double.tryParse(_lngController.text.trim());
      LatLng resolved;
      if (lat != null && lng != null) {
        resolved = LatLng(lat, lng);
      } else {
        final geocoded = await geocodeAddress(address);
        resolved = geocoded ??
            resolveLatLng(
              address: address,
              lat: null,
              lng: null,
            );
      }
      await FirebaseFirestore.instance
          .collection('date_ideas')
          .doc(widget.idea.id)
          .update({
        'title': title,
        'category': _selectedCategory,
        'address': address,
        'bestTime': _bestTimeController.text.trim(),
        'link': _linkController.text.trim(),
        'lat': resolved.latitude,
        'lng': resolved.longitude,
      });
      if (!mounted) return;
      Navigator.pop(context);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to update idea: $error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 20,
          right: 20,
          top: 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Edit idea',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Name',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _selectedCategory,
                items: DateIdeaCategories.values
                    .map(
                      (value) => DropdownMenuItem(
                        value: value,
                        child: Text(value),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _selectedCategory = value);
                },
                decoration: const InputDecoration(labelText: 'Category'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _addressController,
                decoration: const InputDecoration(
                  labelText: 'Address',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _bestTimeController,
                decoration: const InputDecoration(
                  labelText: 'Best time to go',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _linkController,
                decoration: const InputDecoration(
                  labelText: 'Link',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _latController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Latitude',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _lngController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Longitude',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    AppStateScope.of(context).startLocationPick(widget.idea);
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.place),
                  label: const Text('Pick on map'),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _isSaving ? null : _updateIdea,
                  child: _isSaving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save changes'),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
class AddIdeaSheet extends StatefulWidget {
  const AddIdeaSheet({super.key});

  @override
  State<AddIdeaSheet> createState() => _AddIdeaSheetState();
}

class _AddIdeaSheetState extends State<AddIdeaSheet> {
  final _titleController = TextEditingController();
  final _addressController = TextEditingController();
  final _bestTimeController = TextEditingController();
  final _linkController = TextEditingController();

  String _selectedCategory = DateIdeaCategories.values.first;
  bool _isSaving = false;

  @override
  void dispose() {
    _titleController.dispose();
    _addressController.dispose();
    _bestTimeController.dispose();
    _linkController.dispose();
    super.dispose();
  }

  Future<void> _saveIdea() async {
    final title = _titleController.text.trim();
    final address = _addressController.text.trim();
    final link = _linkController.text.trim();
    if (title.isEmpty || address.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Name and address are required.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final geocoded = await geocodeAddress(address);
      _debugLog(
        'Geocode result for "$address": '
        '${geocoded?.latitude}, ${geocoded?.longitude}',
      );
      final resolved = geocoded ??
          resolveLatLng(
            address: address,
            lat: null,
            lng: null,
          );
      final idea = DateIdea(
        id: '',
        title: title,
        category: _selectedCategory,
        address: address,
        lat: resolved.latitude,
        lng: resolved.longitude,
        bestTime: _bestTimeController.text.trim(),
        link: link,
      );

      await FirebaseFirestore.instance
          .collection('date_ideas')
          .add(idea.toMap());
      _debugLog('Saved date idea "${idea.title}" to Firestore.');
      if (!mounted) return;
      Navigator.pop(context);
      if (geocoded == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Address matched to DFW region.'),
          ),
        );
      }
    } catch (error) {
      _debugLog('Failed to save date idea: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to save: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 20,
          right: 20,
          top: 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Add a date idea',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  hintText: 'Klyde Warren picnic',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _selectedCategory,
                items: DateIdeaCategories.values
                    .map(
                      (value) => DropdownMenuItem(
                        value: value,
                        child: Text(value),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _selectedCategory = value);
                },
                decoration: const InputDecoration(labelText: 'Category'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _addressController,
                decoration: const InputDecoration(
                  labelText: 'Address',
                  hintText: '2012 Woodall Rodgers Fwy, Dallas, TX',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _bestTimeController,
                decoration: const InputDecoration(
                  labelText: 'Best time to go',
                  hintText: '7:00 PM - 9:30 PM',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _linkController,
                decoration: const InputDecoration(
                  labelText: 'Link',
                  hintText: 'https://maps.google.com/...',
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _isSaving ? null : _saveIdea,
                  child: _isSaving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save idea'),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
