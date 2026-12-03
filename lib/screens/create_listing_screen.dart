import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../data/listing_repository.dart';
import '../models/listing_filters.dart';
import '../theme/app_theme.dart';

/// The form behind the "+" button: post something for sale.
///
/// The photo is uploaded on submit, not on pick, so abandoning the form leaves
/// nothing behind on the server.

class CreateListingScreen extends StatefulWidget {
  const CreateListingScreen({super.key, required this.repository});
  final ListingRepository repository;

  @override
  State<CreateListingScreen> createState() => _CreateListingScreenState();
}

class _CreateListingScreenState extends State<CreateListingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _priceController = TextEditingController();
  final _descriptionController = TextEditingController();

  /// Categories offered in the dropdown. Seeded with the built-ins so the form
  /// is usable immediately, then replaced by the server's list.
  List<String> _categories = fallbackCategories;
  String _category = fallbackCategories.first;

  /// Clothing size, or null for things without one (mugs, tickets...).
  String? _size;
  String _condition = 'Good';

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  /// A failure here leaves the built-in categories in place; posting will
  /// still work, and the submit itself reports any real outage.
  Future<void> _loadCategories() async {
    try {
      final categories = await widget.repository.fetchCategories();
      if (!mounted || categories.isEmpty) return;
      setState(() {
        _categories = categories;
        if (!categories.contains(_category)) _category = categories.first;
      });
    } on ListingApiException {
      // Keep the built-ins.
    }
  }

  /// Asks for a name, creates it on the server and selects it.
  ///
  /// The server owns the spelling: asking for one that already exists returns
  /// the stored casing, so 'dorm' selects the existing 'Dorm' rather than
  /// adding a second entry that differs only in case.
  Future<void> _addCategory() async {
    final created = await showDialog<String>(
      context: context,
      builder: (_) => _NewCategoryDialog(repository: widget.repository),
    );
    if (created == null || !mounted) return;
    setState(() {
      if (!_categories.contains(created)) {
        _categories = [..._categories, created]
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      }
      _category = created;
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _priceController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  bool _saving = false;
  String? _error;

  /// Bytes of the chosen photo, held in memory until the listing is posted.
  Uint8List? _photo;
  String? _photoContentType;

  bool get _cameraAvailable =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      // Resizing keeps phone photos comfortably under the server's 5 MB cap.
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (file == null) return;
      final contentType = imageContentType(
        filename: file.name,
        mimeType: file.mimeType,
      );
      if (contentType == null) {
        throw const ListingApiException('Choose a JPEG, PNG or WebP photo.');
      }
      final bytes = await file.readAsBytes();
      if (bytes.length > maxImageBytes) {
        throw const ListingApiException('That photo is larger than 5 MB.');
      }
      if (!mounted) return;
      setState(() {
        _photo = bytes;
        _photoContentType = contentType;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ListingApiException
            ? error.message
            : 'Could not open that photo. Please try another.';
      });
    }
  }

  Future<void> _choosePhotoSource() async {
    if (!_cameraAvailable) return _pickPhoto(ImageSource.gallery);
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from library'),
              onTap: () => Navigator.of(context).pop(ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.of(context).pop(ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source != null) await _pickPhoto(source);
  }

  Future<void> _submit() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final photo = _photo;
      final imageUrl = photo == null
          ? null
          : await widget.repository.uploadImage(
              photo,
              contentType: _photoContentType!,
            );
      await widget.repository.create(
        title: _titleController.text,
        priceCents: parsePriceCents(_priceController.text)!,
        category: _category,
        description: _descriptionController.text,
        size: _size,
        condition: _condition,
        imageUrl: imageUrl,
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error is ListingApiException
              ? error.message
              : 'Could not save listing. Please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Sell an item')),
      body: Form(
        key: _formKey,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Keep the form a readable width on tablets and desktop, while
            // the scroll area itself still spans the whole window.
            const maxFormWidth = 640.0;
            final side = ((constraints.maxWidth - maxFormWidth) / 2).clamp(
              Gap.lg,
              double.infinity,
            );
            final formWidth = constraints.maxWidth - side * 2;
            // 4:3 photo box, capped so the first fields stay on screen.
            final photoHeight = (formWidth * 0.75).clamp(180.0, 240.0);

            // Not a lazy ListView: every field must stay built, because
            // Form.validate() only checks fields that currently exist, and a
            // title scrolled off-screen would otherwise skip validation.
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(side, Gap.xl - 4, side, Gap.xxl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _PhotoPicker(
                    height: photoHeight,
                    photo: _photo,
                    enabled: !_saving,
                    onPick: _choosePhotoSource,
                    onRemove: () => setState(() {
                      _photo = null;
                      _photoContentType = null;
                    }),
                  ),
                  if (_photo != null)
                    Padding(
                      padding: const EdgeInsets.only(top: Gap.sm),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _saving ? null : _choosePhotoSource,
                          icon: const Icon(Icons.swap_horiz),
                          label: const Text('Change photo'),
                        ),
                      ),
                    ),
                  const SizedBox(height: Gap.xl - 4),
                  TextFormField(
                    controller: _titleController,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'What are you selling?',
                    ),
                    validator: (value) =>
                        (value == null ||
                            value.trim().isEmpty ||
                            value.trim().length > 120)
                        ? 'Enter a title of 1–120 characters'
                        : null,
                  ),
                  const SizedBox(height: Gap.lg),
                  TextFormField(
                    controller: _priceController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Price',
                      prefixText: '\$ ',
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Add a price';
                      }
                      if (parsePriceCents(value) == null) {
                        return 'Use a price from 0 to 1,000,000 with at most 2 decimals';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: Gap.lg),
                  DropdownButtonFormField<String>(
                    // DropdownButtonFormField only reads initialValue once, so
                    // key it to the selection: adding a category has to move it.
                    key: ValueKey(_category),
                    initialValue: _category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    borderRadius: BorderRadius.circular(Radii.md),
                    items: [
                      for (final category in _categories)
                        DropdownMenuItem(
                          value: category,
                          child: Text(category),
                        ),
                    ],
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _category = value!),
                  ),
                  // Deliberately not an entry in the dropdown: an item there
                  // reads as a selection, and the field would show it as the
                  // chosen category.
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _saving ? null : _addCategory,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add new category'),
                    ),
                  ),
                  const _FormSection('Condition'),
                  _ChoiceWrap(
                    options: listingConditions,
                    selected: _condition,
                    enabled: !_saving,
                    onSelected: (value) => setState(() => _condition = value!),
                  ),
                  const _FormSection(
                    'Size',
                    hint: 'Leave on “No size” for mugs, tickets and other non-clothing items.',
                  ),
                  _ChoiceWrap(
                    options: listingSizes,
                    selected: _size,
                    noneLabel: 'No size',
                    enabled: !_saving,
                    onSelected: (value) => setState(() => _size = value),
                  ),
                  const _FormSection('Description'),
                  TextFormField(
                    controller: _descriptionController,
                    minLines: 3,
                    maxLines: 6,
                    maxLength: 5000,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      hintText: 'Fit, flaws, where to meet on campus…',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: Gap.lg),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Gap.md),
                      child: Text(
                        _error!,
                        style: textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  FilledButton(
                    onPressed: _saving ? null : _submit,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    child: Text(_saving ? 'Saving…' : 'Post listing'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Tap-to-add photo area; shows the picked photo (cropped to fit, never
/// stretched) with a remove button once there is one.
class _PhotoPicker extends StatelessWidget {
  const _PhotoPicker({
    required this.height,
    required this.photo,
    required this.enabled,
    required this.onPick,
    required this.onRemove,
  });

  final double height;
  final Uint8List? photo;
  final bool enabled;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final picked = photo;
    return InkWell(
      onTap: enabled ? onPick : null,
      borderRadius: BorderRadius.circular(Radii.lg),
      child: Container(
        height: height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: LsuColors.surfaceMuted,
          borderRadius: BorderRadius.circular(Radii.lg),
          border: Border.all(color: LsuColors.purple.withValues(alpha: 0.25)),
        ),
        child: picked == null
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.add_a_photo_outlined,
                      size: 26,
                      color: LsuColors.purple,
                    ),
                  ),
                  const SizedBox(height: Gap.md),
                  Text(
                    'Add a photo',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'JPEG, PNG or WebP, up to 5 MB',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(picked, fit: BoxFit.cover),
                  Positioned(
                    top: Gap.sm,
                    right: Gap.sm,
                    child: Material(
                      color: Colors.black54,
                      shape: const CircleBorder(),
                      child: IconButton(
                        tooltip: 'Remove photo',
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: enabled ? onRemove : null,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Section heading inside the sell form, with optional helper text.
class _FormSection extends StatelessWidget {
  const _FormSection(this.title, {this.hint});

  final String title;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: Gap.xl, bottom: Gap.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: textTheme.titleSmall),
          if (hint != null) ...[
            const SizedBox(height: 2),
            Text(hint!, style: textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

/// Single-select chips. With [noneLabel], an extra first chip stands for
/// "nothing selected" and reports null.
class _ChoiceWrap extends StatelessWidget {
  const _ChoiceWrap({
    required this.options,
    required this.selected,
    required this.onSelected,
    required this.enabled,
    this.noneLabel,
  });

  final List<String> options;
  final String? selected;
  final ValueChanged<String?> onSelected;
  final bool enabled;
  final String? noneLabel;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: Gap.sm,
    runSpacing: Gap.sm,
    children: [
      if (noneLabel != null)
        ChoiceChip(
          label: Text(noneLabel!),
          selected: selected == null,
          onSelected: enabled ? (_) => onSelected(null) : null,
        ),
      for (final option in options)
        ChoiceChip(
          label: Text(option),
          selected: selected == option,
          onSelected: enabled ? (_) => onSelected(option) : null,
        ),
    ],
  );
}

/// Names a new category and creates it, popping with the name the server
/// stored. Owns its controller so the field survives the closing animation.
class _NewCategoryDialog extends StatefulWidget {
  const _NewCategoryDialog({required this.repository});
  final ListingRepository repository;

  @override
  State<_NewCategoryDialog> createState() => _NewCategoryDialogState();
}

class _NewCategoryDialogState extends State<_NewCategoryDialog> {
  final _controller = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final name = await widget.repository.createCategory(_controller.text);
      if (mounted) Navigator.of(context).pop(name);
    } catch (error) {
      if (!mounted) return;
      // Stay open with the typed name intact so the mistake can be fixed.
      setState(() {
        _saving = false;
        _error = error is ListingApiException
            ? error.message
            : 'Could not add that category. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('New category'),
    content: TextField(
      controller: _controller,
      autofocus: true,
      maxLength: maxCategoryLength,
      textCapitalization: TextCapitalization.words,
      decoration: InputDecoration(
        labelText: 'Category name',
        border: const OutlineInputBorder(),
        errorText: _error,
      ),
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _saving ? null : _submit,
        child: Text(_saving ? 'Adding…' : 'Add'),
      ),
    ],
  );
}
