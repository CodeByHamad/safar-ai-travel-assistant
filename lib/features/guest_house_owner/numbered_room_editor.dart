import '../../core/platform/safar_method_channel.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/widgets/safar_photo.dart';
import '../auth/registration_cover_uploader.dart';
import 'owner_demo_data.dart';

class NumberedRoomEditor extends StatefulWidget {
  const NumberedRoomEditor({super.key, required this.property, this.room});

  final DemoProperty property;
  final RoomType? room;

  @override
  State<NumberedRoomEditor> createState() => _NumberedRoomEditorState();
}

class _NumberedRoomEditorState extends State<NumberedRoomEditor> {
  static const _photos = SafarMethodChannel('safar/room_photos');
  final _form = GlobalKey<FormState>();
  late final _number = TextEditingController(text: widget.room?.roomNumber);
  late final _details = TextEditingController(
    text: widget.room == null
        ? ''
        : widget.room!.description.isEmpty
        ? widget.room!.beds
        : widget.room!.description,
  );
  late final _price = TextEditingController(text: widget.room?.rate.toString());
  bool get _pooled => widget.room?.isPooled ?? false;
  late RoomCategory _category =
      widget.room?.category ??
      switch (widget.room?.id) {
        'deluxe' => RoomCategory.deluxe,
        'family' => RoomCategory.basic,
        _ => RoomCategory.standard,
      };
  late int _seats = widget.room?.capacity ?? 2;
  late final _amenities = (widget.room?.amenities ?? '')
      .split(',')
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toSet();
  late final _amenityOptions = {...roomAmenities, ..._amenities};
  late String? _cover = widget.room?.advertisementPhoto;
  late final List<String> _detailPhotos = [...?widget.room?.photos];
  bool _picking = false;
  bool _saving = false;

  @override
  void dispose() {
    _number.dispose();
    _details.dispose();
    _price.dispose();
    super.dispose();
  }

  void _message(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _pickPhoto({required bool cover}) async {
    if (_picking || _saving || (!cover && _detailPhotos.length >= 4)) return;
    setState(() => _picking = true);
    try {
      final path = await _photos.invokeMethod<String>('pickRoomPhoto');
      if (!mounted || path == null) return;
      setState(() {
        if (cover) {
          _cover = path;
        } else if (_detailPhotos.length < 4) {
          _detailPhotos.add(path);
        }
      });
    } on PlatformException catch (error) {
      if (mounted) _message(error.message ?? 'Unable to choose a photo.');
    } on MissingPluginException {
      if (mounted) _message('Photo selection is available on Android.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() async {
    if (_picking || _saving || !_form.currentState!.validate()) return;
    final roomTotal = widget.property.registeredRoomTotal;
    if (widget.room == null &&
        roomTotal != null &&
        widget.property.numberedRooms.length >= roomTotal) {
      _message(
        'Update the total guest rooms in the business profile before adding another room.',
      );
      return;
    }
    if (_amenities.isEmpty) {
      _message('Select at least one amenity.');
      return;
    }
    if (!_pooled && (_cover == null || _detailPhotos.isEmpty)) {
      _message('Add one advertisement photo and at least one detail photo.');
      return;
    }
    final number = _number.text.trim();
    final existing = widget.room;
    final children = _pooled ? existing!.children.clamp(0, _seats - 1) : 0;
    setState(() => _saving = true);
    try {
      await widget.property.saveRoom(
        RoomType(
          id: existing?.id ?? '',
          name: _pooled ? existing!.name : '${_category.label} Room $number',
          roomNumber: number.isEmpty ? null : number,
          isPooled: _pooled,
          category: _category,
          units: existing?.units ?? 1,
          rate: int.parse(_price.text.trim()),
          adults: _seats - children,
          children: children,
          beds: _pooled ? existing!.beds : '$_seats-seater',
          description: _details.text.trim(),
          amenities: _amenityOptions.where(_amenities.contains).join(', '),
          policies:
              existing?.policies ?? 'Follow the property’s house policies.',
          photos: List.unmodifiable(_detailPhotos),
          advertisementPhoto: _cover,
          active: existing?.active ?? true,
        ),
      );
    } on RegistrationCoverException catch (error) {
      if (mounted) _message(error.message);
      return;
    } catch (_) {
      if (mounted) {
        _message(
          'Room details could not be saved to your account. Check your connection and retry.',
        );
      }
      return;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted) return;
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(12));
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        title: Text(widget.room == null ? 'Add Room' : 'Edit Room'),
      ),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _section('Room details', Icons.meeting_room_outlined, [
                TextFormField(
                  controller: _number,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 20,
                  decoration: InputDecoration(
                    labelText: 'Room number',
                    prefixIcon: const Icon(Icons.tag),
                    hintText: 'e.g. 204 or A-12',
                    helperText: _pooled
                        ? 'Optional for shared inventory'
                        : null,
                    border: border,
                  ),
                  validator: (value) {
                    final number = (value ?? '').trim();
                    if (number.isEmpty) {
                      return _pooled ? null : 'Enter the room number';
                    }
                    if (widget.property.rooms.any(
                      (room) =>
                          room.id != widget.room?.id &&
                          room.roomNumber?.toLowerCase() ==
                              number.toLowerCase(),
                    )) {
                      return 'This room number is already in use';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<RoomCategory>(
                  initialValue: _category,
                  decoration: InputDecoration(
                    labelText: 'Room type',
                    prefixIcon: const Icon(Icons.bed_outlined),
                    border: border,
                  ),
                  items: [
                    for (final category in RoomCategory.values)
                      DropdownMenuItem(
                        value: category,
                        child: Text(category.label),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _category = value);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _seats,
                  decoration: InputDecoration(
                    labelText: 'Seating capacity',
                    prefixIcon: const Icon(Icons.groups_outlined),
                    border: border,
                  ),
                  items: [
                    for (final seats in {
                      2,
                      3,
                      4,
                      5,
                      if (_pooled) widget.room!.capacity,
                    })
                      DropdownMenuItem(
                        value: seats,
                        child: Text('$seats-seater'),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _seats = value);
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _details,
                  maxLines: 3,
                  maxLength: 600,
                  decoration: InputDecoration(
                    labelText: 'Room description',
                    border: border,
                    alignLabelWithHint: true,
                  ),
                  validator: (value) =>
                      (value ?? '').trim().isEmpty ? 'Describe the room' : null,
                ),
              ]),
              _section('Pricing', Icons.payments_outlined, [
                TextFormField(
                  controller: _price,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Price per night (PKR)',
                    border: border,
                    prefixText: 'Rs. ',
                  ),
                  validator: (value) {
                    final price = int.tryParse((value ?? '').trim());
                    return price == null || price <= 0 || price > 1000000
                        ? 'Enter a nightly price from PKR 1 to 1,000,000'
                        : null;
                  },
                ),
              ]),
              _section('Amenities', Icons.wifi, [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final amenity in _amenityOptions)
                      FilterChip(
                        label: Text(amenity),
                        selected: _amenities.contains(amenity),
                        onSelected: (selected) => setState(() {
                          if (selected) {
                            _amenities.add(amenity);
                          } else {
                            _amenities.remove(amenity);
                          }
                        }),
                      ),
                  ],
                ),
              ]),
              _section('Advertisement photo', Icons.image_outlined, [
                Text(
                  'This photo appears on the room card in Traveler Home.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                if (_cover case final photo?)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SafarPhoto(photo, height: 150),
                  ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  onPressed: _picking ? null : () => _pickPhoto(cover: true),
                  label: Text(
                    _cover == null
                        ? 'Upload advertisement photo'
                        : 'Replace advertisement photo',
                  ),
                ),
              ]),
              _section(
                'Room details photos · ${_detailPhotos.length}/4',
                Icons.photo_library_outlined,
                [
                  for (final (index, photo) in _detailPhotos.indexed)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SafarPhoto(photo, width: 55, height: 46),
                      ),
                      title: Text('Photo ${index + 1}'),
                      trailing: IconButton(
                        tooltip: 'Remove photo ${index + 1}',
                        onPressed: _picking
                            ? null
                            : () =>
                                  setState(() => _detailPhotos.removeAt(index)),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.photo_library_outlined),
                    onPressed: _picking || _detailPhotos.length >= 4
                        ? null
                        : () => _pickPhoto(cover: false),
                    label: const Text('Upload room photo'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Material(
        color: theme.colorScheme.surface,
        elevation: 3,
        child: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _picking || _saving ? null : _save,
            icon: const Icon(Icons.check),
            label: Text(_saving ? 'Saving room…' : 'Save Room'),
          ),
        ),
      ),
    );
  }

  Widget _section(String title, IconData icon, List<Widget> children) =>
      Card.outlined(
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .primaryContainer,
                    foregroundColor: Theme.of(context)
                        .colorScheme
                        .onPrimaryContainer,
                    child: Icon(icon, size: 19),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ...children,
            ],
          ),
        ),
      );
}
