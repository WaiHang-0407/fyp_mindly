import 'package:flutter/material.dart';

import '../../controllers/listener_controller.dart';
import '../../theme/app_theme.dart';
import '../../widgets/gradient_background.dart';

class ListenerEditProfilePage extends StatefulWidget {
  const ListenerEditProfilePage({super.key});

  @override
  State<ListenerEditProfilePage> createState() =>
      _ListenerEditProfilePageState();
}

class _ListenerEditProfilePageState extends State<ListenerEditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _bioController = TextEditingController();
  final _introController = TextEditingController();
  final _statusOptions = const ['available', 'busy', 'offline'];
  final ListenerController _controller = ListenerController();

  String _selectedStatus = 'available';
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() => _isLoading = true);

    final listener = await _controller.getMyListenerProfile();

    if (!mounted) return;

    if (listener != null) {
      _nameController.text = listener.name;
      _bioController.text = listener.bio ?? '';
      _selectedStatus = listener.status.isNotEmpty
          ? listener.status
          : 'available';
      _introController.text = listener.introductionMessage ?? '';
    }

    setState(() => _isLoading = false);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final error = await _controller.saveListenerProfile(
      name: _nameController.text.trim(),
      bio: _bioController.text.trim(),
      status: _selectedStatus,
      introductionMessage: _introController.text.trim().isEmpty
          ? null
          : _introController.text.trim(),
    );

    if (!mounted) return;

    setState(() => _isLoading = false);

    if (error == null) {
      Navigator.pop(context, true);
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    _introController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Image.asset('assets/images/back.png', height: 24, width: 24),
            onPressed: () => Navigator.pop(context),
          ),
 title: Text(
            'Edit Listener Profile',
            style: TextStyle(color: context.colors.ink, fontWeight: FontWeight.bold),
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: AppCard.decoration(context, ),
                        child: Column(
                          children: [
                            _buildTextField(
                              controller: _nameController,
                              label: 'Your Name',
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Please enter your name';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),
                            _buildTextField(
                              controller: _bioController,
                              label: 'Bio',
                              maxLines: 3,
                            ),
                            const SizedBox(height: 16),
                            DropdownButtonFormField<String>(
                              initialValue: _selectedStatus,
                              dropdownColor: context.colors.dialogSurface,
 style: TextStyle(color: context.colors.ink),
                              decoration: _inputDecoration('Status'),
                              items: _statusOptions.map((status) {
                                return DropdownMenuItem<String>(
                                  value: status,
                                  child: Text(
                                    status[0].toUpperCase() +
                                        status.substring(1),
                                  ),
                                );
                              }).toList(),
                              onChanged: (value) {
                                if (value == null) return;
                                setState(() => _selectedStatus = value);
                              },
                            ),
                            const SizedBox(height: 16),
                            _buildTextField(
                              controller: _introController,
                              label: 'Introduction Message',
                              maxLines: 3,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            foregroundColor: context.colors.ink,
                            backgroundColor: const Color(0xFF4C7CF3),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _save,
                          child: const Text('Save Profile'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
 style: TextStyle(color: context.colors.ink),
      decoration: _inputDecoration(label),
      maxLines: maxLines,
      validator: validator,
    );
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
 labelStyle: TextStyle(color: context.colors.ink.withValues(alpha: 0.70)),
      border: const OutlineInputBorder(),
 enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(color: context.colors.ink.withValues(alpha: 0.24)),
      ),
 focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: context.colors.ink.withValues(alpha: 0.70)),
      ),
    );
  }
}
