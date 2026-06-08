import 'package:flutter/material.dart';

import '../../services/chat_unread_service.dart';
import '../chat/chats_list_screen.dart';
import '../events/my_events_screen.dart';
import '../home/map_home_screen.dart';
import '../profile/profile_screen.dart';
import '../event/host_event_screen.dart';

class HomeTabScreen extends StatefulWidget {
  const HomeTabScreen({super.key});

  @override
  State<HomeTabScreen> createState() => _HomeTabScreenState();
}

class _HomeTabScreenState extends State<HomeTabScreen> {
  int _selectedIndex = 0;

  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    ChatUnreadService.instance.start();
    _screens = const [
      MapHomeScreen(),
      MyEventsScreen(),
      ChatsListScreen(),
      HostEventScreen(),
      ProfileScreen(),
    ];
  }

  void _onTabSelected(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: _screens,
      ),
      bottomNavigationBar: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          color: Theme.of(context).colorScheme.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: _onTabSelected,
          elevation: 0,
          backgroundColor: Colors.transparent,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.map_outlined),
              selectedIcon: Icon(Icons.map),
              label: 'Map',
            ),
            const NavigationDestination(
              icon: Icon(Icons.confirmation_number_outlined),
              selectedIcon: Icon(Icons.confirmation_number),
              label: 'Tickets',
            ),
            ValueListenableBuilder<int>(
              valueListenable: ChatUnreadService.instance.unreadCount,
              builder: (context, count, _) => NavigationDestination(
                icon: count > 0
                    ? Badge(
                        label: Text(count.toString()),
                        child: const Icon(Icons.chat_outlined),
                      )
                    : const Icon(Icons.chat_outlined),
                selectedIcon: count > 0
                    ? Badge(
                        label: Text(count.toString()),
                        child: const Icon(Icons.chat),
                      )
                    : const Icon(Icons.chat),
                label: 'Messages',
              ),
            ),
            const NavigationDestination(
              icon: Icon(Icons.add_location_alt_outlined),
              selectedIcon: Icon(Icons.add_location_alt),
              label: 'Host',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outlined),
              selectedIcon: Icon(Icons.person),
              label: 'Profile',
            ),
          ],
      ),
      ),
    );
  }
}
