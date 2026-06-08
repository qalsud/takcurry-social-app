import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/event_category.dart';
import '../../models/event_model.dart';
import '../../services/database_service.dart';
import '../event/event_detail_sheet.dart';

class MyEventsScreen extends StatefulWidget {
  const MyEventsScreen({super.key});

  @override
  State<MyEventsScreen> createState() => _MyEventsScreenState();
}

class _MyEventsScreenState extends State<MyEventsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _databaseService = DatabaseService();
  final String _uid = FirebaseAuth.instance.currentUser!.uid;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Widget _eventAvatarPlaceholder(ThemeData theme, EventModel event) {
    return Container(
      color: HSLColor.fromAHSL(
        0.2,
        event.category.gmapsHue,
        0.5,
        0.5,
      ).toColor(),
      child: Icon(Icons.event, color: theme.colorScheme.primary),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tickets'),
        centerTitle: true,
        leading: Padding(
          padding: const EdgeInsets.all(10),
          child: SizedBox(
            width: 32,
            height: 32,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset('assets/icons/app_icon.png',
                fit: BoxFit.cover),
            ),
          ),
        ),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Joined'),
            Tab(text: 'Hosting'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _eventList(theme, _databaseService.myEventsStream(_uid), 'No joined events yet'),
          _eventList(theme, _databaseService.hostedEventsStream(_uid), 'No hosted events yet'),
        ],
      ),
    );
  }

  Widget _eventList(
    ThemeData theme,
    Stream<List<EventModel>> stream,
    String emptyMessage,
  ) {
    return StreamBuilder<List<EventModel>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, size: 48, color: theme.colorScheme.error),
                  const SizedBox(height: 12),
                  Text(
                    'Error loading events',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    snapshot.error.toString(),
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }

        final events = snapshot.data ?? [];
        if (events.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.event_busy_outlined, size: 64, color: theme.colorScheme.outline),
                const SizedBox(height: 16),
                Text(
                  emptyMessage,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () => Future.delayed(const Duration(milliseconds: 500)),
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: events.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
            final event = events[index];
            return Card(
              child: ListTile(
                leading: ClipRRect(
            borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: event.imageUrl != null
                        ? CachedNetworkImage(
                            imageUrl: event.imageUrl!,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => Container(
                              color: theme.colorScheme.surfaceVariant,
                            ),
                            errorWidget: (_, __, ___) => _eventAvatarPlaceholder(theme, event),
                          )
                        : _eventAvatarPlaceholder(theme, event),
                  ),
                ),
                title: Text(
                  event.title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  event.price > 0
                      ? 'RM ${event.price.toStringAsFixed(2)}'
                      : 'Free entry',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  showModalBottomSheet<void>(
                    context: context,
                    showDragHandle: false,
                    isScrollControlled: true,
                    builder: (_) => EventDetailSheet(event: event),
                  );
                },
              ),
            );
          },
          ),
        );
      },
    );
  }
}
