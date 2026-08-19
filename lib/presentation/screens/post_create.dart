// presentation/screens/post_create.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../controllers/post_controller.dart';
import '../../theme/app_theme.dart';
import '../../widgets/gradient_background.dart';

class PostCreatePage extends StatefulWidget {
  final PostController controller;
  const PostCreatePage({super.key, required this.controller});

  @override
  State<PostCreatePage> createState() => _PostCreatePageState();
}

class _PostCreatePageState extends State<PostCreatePage> {
  final TextEditingController _contentController = TextEditingController();
  final List<File> _selectedImages = []; // 👈 list now
  final ImagePicker _picker = ImagePicker();
  static const int _maxImages = 5;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerUpdate);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerUpdate);
    _contentController.dispose();
    super.dispose();
  }

  void _onControllerUpdate() {
    if (mounted) setState(() {});
  }

  Future<void> _pickImages() async {
    if (_selectedImages.length >= _maxImages) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Maximum $_maxImages images allowed')),
      );
      return;
    }
    final remaining = _maxImages - _selectedImages.length;
    final picked = await _picker.pickMultiImage(imageQuality: 70);
    if (picked.isEmpty) return;
    setState(() {
      final toAdd = picked.take(remaining).map((x) => File(x.path)).toList();
      _selectedImages.addAll(toAdd);
    });
  }

  Future<void> _submit() async {
    final content = _contentController.text.trim();
    if (content.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please write something')));
      return;
    }
    final success = await widget.controller.createPost(
      content,
      images: _selectedImages,
    );
    if (success && mounted) {
      Navigator.pop(context);
    } else if (!success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
 SnackBar(
          content: Text('Failed to post. Please try again.'),
          backgroundColor: context.colors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSaving = widget.controller.isSaving;
    return GradientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Image.asset('assets/images/back.png', height: 24, width: 24),
            onPressed: isSaving ? null : () => Navigator.pop(context),
          ),
 title: Text(
            'New Post',
            style: TextStyle(color: context.colors.ink, fontWeight: FontWeight.bold),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextButton(
                onPressed: isSaving ? null : _submit,
                child: isSaving
 ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: context.colors.ink,
                        ),
                      )
 : Text(
                        'Post',
                        style: TextStyle(
                          color: context.colors.ink,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
              ),
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              TextField(
                controller: _contentController,
                maxLines: 6,
 style: TextStyle(color: context.colors.ink),
                autofocus: true,
                enabled: !isSaving,
                decoration: InputDecoration(
                  hintText: "Share something meaningful...",
 hintStyle: TextStyle(color: context.colors.ink.withValues(alpha: 0.38)),
                  filled: true,
                  fillColor: context.colors.ink.withOpacity(0.08),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Image previews grid
              if (_selectedImages.isNotEmpty) ...[
                SizedBox(
                  height: 100,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _selectedImages.length,
                    itemBuilder: (_, i) => Stack(
                      children: [
                        Container(
                          margin: const EdgeInsets.only(right: 8),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.file(
                              _selectedImages[i],
                              width: 100,
                              height: 100,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        Positioned(
                          top: 4,
                          right: 12,
                          child: GestureDetector(
                            onTap: () =>
                                setState(() => _selectedImages.removeAt(i)),
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                color: Colors.black54,
                                shape: BoxShape.circle,
                              ),
 child: Icon(
                                Icons.close,
                                color: context.colors.ink,
                                size: 14,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Add image button
              GestureDetector(
                onTap: isSaving ? null : _pickImages,
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: AppCard.decoration(context, radius: AppCard.smallRadius),
                  child: Row(
                    children: [
 Icon(Icons.image_outlined, color: context.colors.ink.withValues(alpha: 0.70)),
                      const SizedBox(width: 10),
                      Text(
                        _selectedImages.isEmpty
                            ? 'Add images (up to $_maxImages)'
                            : 'Add more images (${_selectedImages.length}/$_maxImages)',
 style: TextStyle(color: context.colors.ink.withValues(alpha: 0.70)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
