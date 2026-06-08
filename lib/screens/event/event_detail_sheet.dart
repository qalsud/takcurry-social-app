import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../models/event_category.dart';
import '../../models/event_model.dart';
import '../../services/analytics_service.dart';
import '../../services/database_service.dart';
import '../../services/payment_service.dart';
import '../chat/chat_screen.dart';
import 'host_event_screen.dart';

class EventDetailSheet extends StatefulWidget {
  const EventDetailSheet({super.key, required this.event});

  final EventModel event;

  @override
  State<EventDetailSheet> createState() => _EventDetailSheetState();
}

class _EventDetailSheetState extends State<EventDetailSheet> {
  bool _paymentComplete = false;
  String? _statusMessage;

  bool _isParticipant(EventModel event) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return false;
    return event.participants.any((p) => p['uid'] == uid);
  }

  Future<void> _openChat() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You must be logged in to chat')),
      );
      return;
    }

    final currentUserId = currentUser.uid;
    final hostId = widget.event.hostId;

    // Create a deterministic chatRoomId by sorting UIDs alphabetically
    final chatRoomId = currentUserId.compareTo(hostId) < 0
        ? '${currentUserId}_$hostId'
        : '${hostId}_$currentUserId';

    try {
      // Initialize or update the chat room document
      await FirebaseFirestore.instance.collection('chats').doc(chatRoomId).set(
        {
          'chatId': chatRoomId,
          'participants': [currentUserId, hostId],
          'lastMessage': 'Chat started...',
          'lastMessageTime': FieldValue.serverTimestamp(),
          'eventTitle': widget.event.title,
          'createdAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      if (!mounted) return;
      AnalyticsService.instance.logChatOpened(eventId: widget.event.id);

      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            chatRoomId: chatRoomId,
            hostName: widget.event.hostName,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error opening chat: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  String _formatDate(DateTime date) {
    return DateFormat('EEE d MMM, h:mm a').format(date);
  }

  void _startPayment() {
    final user = FirebaseAuth.instance.currentUser;
    // Ensure a valid amount (Razorpay requires a minimum of 1 rupee)
    final double checkoutAmount =
        (widget.event.price > 0) ? widget.event.price : 1.0;
    PaymentService.instance.openCheckout(
      amount: checkoutAmount,
      eventTitle: widget.event.title,
      hostName: widget.event.hostName,
      userEmail: user?.email ?? 'guest@takcurry.local',
      userPhone: (user?.phoneNumber
              ?.replaceAll('+', '')
              .replaceAll(RegExp(r'[^0-9]'), '')
              .padLeft(10, '9')) ??
          '9999999999',
      onPaymentSuccess: (response) async {
        if (!mounted) {
          return;
        }
        setState(() {
          _paymentComplete = true;
          _statusMessage =
              'Payment complete. Payment ID: ${response.paymentId ?? 'received'}';
        });
        AnalyticsService.instance.logPaymentSuccess(
          eventId: widget.event.id,
          amount: checkoutAmount,
        );

        // Automatically add user with their display name
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          await DatabaseService().joinEvent(
            widget.event.id,
            user.uid,
            user.displayName ?? 'Anonymous',
          );
        }
      },
      onPaymentFailure: (response) {
        if (!mounted) {
          return;
        }
        setState(() {
          _statusMessage =
              'Payment failed (${response.code}): ${response.message ?? 'Please try again.'}';
        });
      },
      onExternalWallet: (response) {
        if (!mounted) {
          return;
        }
        setState(() {
          _statusMessage =
              'External wallet selected: ${response.walletName ?? 'wallet'}.';
        });
      },
    );
  }

  Future<void> _joinFreeEvent() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await DatabaseService().joinEvent(
        widget.event.id,
        user.uid,
        user.displayName ?? 'Anonymous',
      );
      if (!mounted) return;
      setState(() => _paymentComplete = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You have joined the event')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error joining event: $e')),
      );
    }
  }

  Future<void> _leaveEvent() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave Event?'),
        content: const Text('Are you sure you want to leave this event?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Leave', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await DatabaseService().leaveEvent(
          widget.event.id,
          user.uid,
          user.displayName ?? 'Anonymous',
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You have left the event')),
        );
        Navigator.of(context).pop();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error leaving event: $e')),
        );
      }
    }
  }

  Future<void> _deleteEvent() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Event?'),
        content: const Text(
          'Are you sure you want to cancel and delete this event? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      return;
    }

    try {
      setState(() => _statusMessage = 'Deleting event...');

      // Delete the event from Firestore
      await FirebaseFirestore.instance
          .collection('events')
          .doc(widget.event.id)
          .delete();

      if (!mounted) {
        return;
      }

      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Event deleted successfully'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );

      // Close the modal bottom sheet
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error deleting event: ${e.toString()}'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
      setState(() => _statusMessage = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final event = widget.event;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Event image banner
            if (event.imageUrl != null && event.imageUrl!.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(
                  children: [
                    CachedNetworkImage(
                      imageUrl: event.imageUrl!,
                      height: 200,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(
                    height: 200,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceVariant,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Center(
                      child: CircularProgressIndicator(),
                    ),
                  ),
                  errorWidget: (context, url, error) => Container(
                    height: 200,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Icon(
                        Icons.image_not_supported_outlined,
                        size: 48,
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
                ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: IconButton(
                        icon: const Icon(Icons.share, color: Colors.white),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black26,
                        ),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(
                            text: 'Check out "${event.title}" on takCurry!',
                          ));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Link copied')),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              )
            else
              Container(
                height: 180,
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Icon(
                    Icons.event_outlined,
                    size: 48,
                    color: theme.colorScheme.outline,
                  ),
                ),
              ),
            const SizedBox(height: 20),
            Text(
              event.title,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Text(event.description, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                Chip(
                  avatar: const Icon(Icons.payments_outlined),
                  label: Text(
                    event.price > 0
                        ? 'RM ${event.price.toStringAsFixed(2)}'
                        : 'Free entry',
                  ),
                ),
                Chip(
                  avatar: const Icon(Icons.person_outline),
                  label: Text(event.hostName),
                ),
                if (event.eventDate != null)
                  Chip(
                    avatar: const Icon(Icons.calendar_today_outlined),
                    label: Text(_formatDate(event.eventDate!)),
                  ),
                Chip(
                  avatar: const Icon(Icons.category_outlined),
                  label: Text(event.category.label),
                ),
                if (event.maxAttendees != null)
                  Chip(
                    avatar: const Icon(Icons.group_outlined),
                    label: Text(
                      '${event.participants.length} / ${event.maxAttendees} spots',
                    ),
                  ),
              ],
            ),
            // Participants list
            if (event.participants.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                'Event Attendees',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: event.participants
                    .map((p) => InputChip(
                          label: Text(p['name'] ?? ''),
                          // No delete action required
                        ))
                    .toList(),
              ),
            ],
            if (_statusMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _statusMessage!,
                style: TextStyle(
                  color: _paymentComplete
                      ? theme.colorScheme.primary
                      : theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 18),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: event.price > 0 && !_paymentComplete
                  ? FilledButton.icon(
                      key: const ValueKey('pay'),
                      onPressed: _startPayment,
                      icon: const Icon(Icons.credit_card_rounded),
                      label: const Text('Pay Entry via Razorpay'),
                    )
                  : event.price > 0 && _paymentComplete
                      ? Chip(
                          key: const ValueKey('paid'),
                          avatar: const Icon(Icons.check_circle, size: 18),
                          label: const Text('Entry Paid'),
                          backgroundColor: Colors.green.shade50,
                        )
                      : event.price == 0 && !_isParticipant(event)
                          ? FilledButton.icon(
                              key: const ValueKey('join'),
                              onPressed: _joinFreeEvent,
                              icon: const Icon(Icons.how_to_reg_rounded),
                              label: const Text('Join Free'),
                            )
                          : event.price == 0 && _isParticipant(event)
                              ? const Chip(
                                  key: ValueKey('joined'),
                                  avatar: Icon(Icons.check_circle, size: 18),
                                  label: Text('Joined'),
                                )
                              : const SizedBox.shrink(key: ValueKey('none')),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _openChat,
              icon: const Icon(Icons.chat_outlined),
              label: const Text('Chat with Host'),
            ),
            // Unjoin button (visible to participants who are not the host)
            if (_isParticipant(event) &&
                FirebaseAuth.instance.currentUser?.uid != event.hostId) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _leaveEvent,
                icon: const Icon(Icons.logout),
                label: const Text('Leave Event'),
              ),
            ],
            // Host-only buttons: Edit + Delete
            if (FirebaseAuth.instance.currentUser?.uid == event.hostId) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(
                      builder: (_) => HostEventScreen(
                        eventToEdit: widget.event,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit Event'),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _deleteEvent,
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Cancel & Delete Event'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.red,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
