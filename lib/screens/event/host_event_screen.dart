import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/event_category.dart';
import '../../models/event_model.dart';
import '../../services/analytics_service.dart';
import '../../services/database_service.dart';
import 'location_picker_screen.dart';

class HostEventScreen extends StatefulWidget {
  const HostEventScreen({super.key, this.eventToEdit});

  final EventModel? eventToEdit;

  @override
  State<HostEventScreen> createState() => _HostEventScreenState();
}

class _HostEventScreenState extends State<HostEventScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController(text: '0');
  final _maxAttendeesController = TextEditingController();
  final _databaseService = DatabaseService();

  bool _isSaving = false;
  bool _isUploading = false;
  XFile? _pickedImage;
  LatLng? _selectedLatLng;
  DateTime? _selectedDateTime;
  EventCategory _selectedCategory = EventCategory.other;
  String? _errorMessage;

  bool get _isEditing => widget.eventToEdit != null;

  @override
  void initState() {
    super.initState();
    final event = widget.eventToEdit;
    if (event != null) {
      _titleController.text = event.title;
      _descriptionController.text = event.description;
      _priceController.text = event.price.toStringAsFixed(2);
      _selectedCategory = event.category;
      _selectedLatLng = LatLng(event.latitude, event.longitude);
      _selectedDateTime = event.eventDate;
      if (event.maxAttendees != null) {
        _maxAttendeesController.text = event.maxAttendees.toString();
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _maxAttendeesController.dispose();
    super.dispose();
  }

  // ---------------------------------
  // Helper: compress image before upload
  // ---------------------------------
  Future<XFile?> _compressImage(XFile image) async {
    try {
      final dir = Directory.systemTemp.path;
      final targetPath = '${dir}/${DateTime.now().millisecondsSinceEpoch}.jpg';
      final result = await FlutterImageCompress.compressAndGetFile(
        image.path,
        targetPath,
        minWidth: 1080,
        minHeight: 1080,
        quality: 80,
      );
      if (result != null) return XFile(result.path);
    } catch (_) {}
    return image;
  }

  // ---------------------------------
  // Helper: pick an image from gallery
  // ---------------------------------
  Future<void> _pickImage() async {
    try {
      final imagePicker = ImagePicker();
      final pickedFile =
          await imagePicker.pickImage(source: ImageSource.gallery);
      if (pickedFile != null) {
        final compressed = await _compressImage(pickedFile);
        setState(() => _pickedImage = compressed);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error picking image: $e')),
      );
    }
  }

  // ---------------------------------
  // Helper: pick a location on map
  // ---------------------------------
  Future<void> _pickLocation() async {
    final result = await Navigator.of(context).push<LatLng?>(
      MaterialPageRoute(builder: (_) => const LocationPickerScreen()),
    );
    if (result != null) {
      setState(() => _selectedLatLng = result);
    }
  }

  // ---------------------------------
  // Helper: pick date & time
  // ---------------------------------
  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
    );
    if (date == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (time == null) return;
    setState(() => _selectedDateTime =
        DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  // ---------------------------------
  // Upload image to Firebase Storage
  // ---------------------------------
  Future<String?> _uploadImage() async {
    if (_pickedImage == null) return null;

    try {
      setState(() => _isUploading = true);

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final filename = 'event_images/$timestamp.jpg';
      final ref = FirebaseStorage.instance.ref().child(filename);

      await ref.putFile(File(_pickedImage!.path));
      final downloadUrl = await ref.getDownloadURL();

      setState(() => _isUploading = false);
      return downloadUrl;
    } catch (e) {
      if (!mounted) return null;
      setState(() => _isUploading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error uploading image: $e'),
          backgroundColor: Colors.red,
        ),
      );
      return null;
    }
  }

  // ---------------------------------
  // Submit event with image
  // ---------------------------------
  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => _errorMessage = 'You must be signed in to host an event.');
      return;
    }

    if (_selectedLatLng == null) {
      setState(() => _errorMessage = 'Please select an event location.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      // Upload image first if one was selected
      String? imageUrl;
      if (_pickedImage != null) {
        imageUrl = await _uploadImage();
      }

      if (!mounted) {
        return;
      }

      final price = double.parse(_priceController.text.trim());
      final maxAttendees = int.tryParse(_maxAttendeesController.text.trim());
      final cat = _selectedCategory;
      final eventTitle = _titleController.text.trim();

      if (_isEditing) {
        await _databaseService.updateEvent(
          eventId: widget.eventToEdit!.id,
          title: eventTitle,
          description: _descriptionController.text.trim(),
          price: price,
          maxAttendees: maxAttendees,
          category: cat,
          eventDateTime: _selectedDateTime,
        );
      } else {
        await _databaseService.saveEvent(
          title: eventTitle,
          description: _descriptionController.text.trim(),
          hostId: user.uid,
          hostName: user.displayName ?? user.email ?? 'takCurry Host',
          price: price,
          latitude: _selectedLatLng!.latitude,
          longitude: _selectedLatLng!.longitude,
          eventDateTime: _selectedDateTime,
          imageUrl: imageUrl,
          category: cat,
          maxAttendees: maxAttendees,
        );
      }

      if (!mounted) {
        return;
      }
      setState(() => _isSaving = false);

      AnalyticsService.instance.logEventCreated(
        eventId: widget.eventToEdit?.id ?? '',
        category: cat.label,
      );

      // Show the animated success dialog, then either pop or reset.
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const _AnimatedSuccessDialog(),
      );

      if (!mounted) {
        return;
      }

      if (_isEditing) {
        Navigator.of(context).pop();
      } else {
        _titleController.clear();
        _descriptionController.clear();
        _priceController.text = '0';
        _maxAttendeesController.clear();
        setState(() {
          _pickedImage = null;
          _selectedLatLng = null;
          _selectedDateTime = null;
          _selectedCategory = EventCategory.other;
          _errorMessage = null;
        });
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSaving = false;
        _errorMessage = 'Unable to host event: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    if (_isSaving) {
      return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(
                _isUploading ? 'Uploading image...' : 'Publishing event...',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Event' : 'Host an Event'),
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
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_errorMessage != null) ...[
                  Material(
                    color: colorScheme.errorContainer,
            borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(color: colorScheme.onErrorContainer),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                // Image picker section
                GestureDetector(
                  onTap: _pickImage,
                  child: Container(
                    height: 180,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: colorScheme.outlineVariant,
                        width: 2,
                        strokeAlign: BorderSide.strokeAlignOutside,
                      ),
                      color: colorScheme.surfaceVariant.withValues(alpha: 0.5),
                    ),
                    child: _pickedImage != null
                        ? Stack(
                            fit: StackFit.expand,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.file(
                                  File(_pickedImage!.path),
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                ),
                              ),
                              Positioned(
                                top: 4,
                                right: 4,
                                child: IconButton(
                                  icon: const Icon(Icons.close, size: 20),
                                  style: IconButton.styleFrom(
                                    backgroundColor: Colors.black26,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.all(4),
                                    minimumSize: const Size(28, 28),
                                  ),
                                  onPressed: () => setState(() => _pickedImage = null),
                                ),
                              ),
                            ],
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.camera_alt_outlined,
                                size: 48,
                                color: colorScheme.primary,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Tap to add event photo',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Gallery image',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color: colorScheme.outline,
                                    ),
                              ),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _titleController,
                  textInputAction: TextInputAction.next,
                  maxLength: 60,
                  decoration: const InputDecoration(
                    labelText: 'Title',
                    prefixIcon: Icon(Icons.event_outlined),
                  ),
                  validator: (value) {
                    if ((value ?? '').trim().length < 3) {
                      return 'Add an event title.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _descriptionController,
                  minLines: 4,
                  maxLines: 6,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    alignLabelWithHint: true,
                    prefixIcon: Icon(Icons.notes_outlined),
                  ),
                  validator: (value) {
                    if ((value ?? '').trim().length < 10) {
                      return 'Add a richer event description.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _priceController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Price',
                    prefixIcon: Icon(Icons.payments_outlined),
                    prefixText: 'RM ',
                  ),
                  validator: (value) {
                    final price = double.tryParse((value ?? '').trim());
                    if (price == null || price < 0) {
                      return 'Enter a valid price.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                Text('Category', style: Theme.of(context).textTheme.labelSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: EventCategory.values.map((cat) {
                    final selected = _selectedCategory == cat;
                    return FilterChip(
                      label: Text(cat.label),
                      selected: selected,
                      onSelected: (_) => setState(() => _selectedCategory = cat),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _maxAttendeesController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Max attendees (optional)',
                    prefixIcon: Icon(Icons.group_outlined),
                  ),
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: _isEditing ? null : _pickLocation,
                  icon: const Icon(Icons.map),
                  label: Text(_selectedLatLng == null
                      ? 'Pick Event Location'
                      : 'Location Selected (${_selectedLatLng!.latitude.toStringAsFixed(5)}, ${_selectedLatLng!.longitude.toStringAsFixed(5)})'),
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: _pickDateTime,
                  icon: const Icon(Icons.calendar_today),
                  label: Text(_selectedDateTime == null
                      ? 'Pick Event Date & Time'
                      : 'Date: ${_selectedDateTime!.toLocal().toString().split('.').first}'),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _submit,
                  icon: const Icon(Icons.add_location_alt_outlined),
                  label: Text(_isEditing ? 'Save Changes' : 'Publish Event Pin'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A premium, bouncy animated success dialog shown after an event has been
/// successfully deployed to Cloud Firestore. Features an elastic checkmark
/// that pops in to give a social-app feel, then auto-dismisses.
class _AnimatedSuccessDialog extends StatefulWidget {
  const _AnimatedSuccessDialog();

  @override
  State<_AnimatedSuccessDialog> createState() => _AnimatedSuccessDialogState();
}

class _AnimatedSuccessDialogState extends State<_AnimatedSuccessDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _scale = CurvedAnimation(
      parent: _controller,
      curve: Curves.elasticOut,
    );
    _fade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.4, curve: Curves.easeOut),
    );
    // Kick off the animation as soon as the dialog mounts.
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32),
      child: FadeTransition(
        opacity: _fade,
        child: Card(
          elevation: 8,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 32,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Bouncy checkmark badge
                ScaleTransition(
                  scale: _scale,
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.green,
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x4000C853),
                          blurRadius: 20,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 50,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Event Live!',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Your event pin has been deployed to the map.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
