import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../shared/models/outfit.dart';
import '../../../shared/models/outfit_category.dart';
import '../../../shared/services/firestore_service.dart';

/// Add/edit form for a single `outfitCatalog` entry. Passed an existing
/// [Outfit] via go_router's `extra` when editing, or null when adding.
class CatalogEditorScreen extends ConsumerStatefulWidget {
  const CatalogEditorScreen({super.key, this.existing});

  final Outfit? existing;

  @override
  ConsumerState<CatalogEditorScreen> createState() => _CatalogEditorScreenState();
}

class _CatalogEditorScreenState extends ConsumerState<CatalogEditorScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _imageUrlController;
  late final TextEditingController _affiliateLinkController;
  late OutfitCategory _category;
  bool _isSaving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _imageUrlController = TextEditingController(text: existing?.imageUrl ?? '');
    _affiliateLinkController = TextEditingController(text: existing?.affiliateLink ?? '');
    _category = existing?.category ?? OutfitCategory.topWear;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _imageUrlController.dispose();
    _affiliateLinkController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final imageUrl = _imageUrlController.text.trim();
    if (name.isEmpty || imageUrl.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Name and image URL are required')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final affiliateLink = _affiliateLinkController.text.trim();
      final service = ref.read(firestoreServiceProvider);
      if (_isEditing) {
        await service.updateCatalogOutfit(
          widget.existing!.id,
          name: name,
          category: _category,
          imageUrl: imageUrl,
          affiliateLink: affiliateLink.isEmpty ? null : affiliateLink,
        );
      } else {
        await service.addCatalogOutfit(
          name: name,
          category: _category,
          imageUrl: imageUrl,
          affiliateLink: affiliateLink.isEmpty ? null : affiliateLink,
        );
      }
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit catalog outfit' : 'Add catalog outfit'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            const SizedBox(height: AppSpacing.lg),
            DropdownButtonFormField<OutfitCategory>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: OutfitCategory.values
                  .map((c) => DropdownMenuItem(value: c, child: Text(c.label)))
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => _category = value);
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: _imageUrlController,
              decoration: const InputDecoration(
                labelText: 'Image URL',
                hintText: 'Product photo URL from the retailer\'s page',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.md),
            _ImagePreview(url: _imageUrlController.text.trim()),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: _affiliateLinkController,
              decoration: const InputDecoration(
                labelText: 'Affiliate link (optional)',
                hintText: 'Buy-this link for this product',
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _save,
                child: Text(_isSaving ? 'Saving…' : 'Save'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ImagePreview extends StatelessWidget {
  const _ImagePreview({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) return const SizedBox.shrink();
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: SizedBox(
        height: 160,
        width: double.infinity,
        child: Image.network(
          url,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const ColoredBox(
            color: AppColors.accentSurface,
            child: Center(
              child: Icon(Icons.broken_image_outlined, color: AppColors.accentLavender),
            ),
          ),
        ),
      ),
    );
  }
}
