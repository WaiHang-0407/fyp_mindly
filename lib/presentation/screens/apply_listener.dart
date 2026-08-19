import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../controllers/listener_application_controller.dart';
import '../../models/listener_application.dart';
import '../../theme/app_theme.dart';
import '../../widgets/gradient_background.dart';
import 'listener_dashboard.dart';

const List<String> _genderOptions = [
  'Female',
  'Male',
  'Non-binary',
  'Prefer not to say',
];

const int _maxDocumentSizeBytes = 10 * 1024 * 1024; // 10 MB

class ApplyListenerPage extends StatefulWidget {
  const ApplyListenerPage({super.key});

  @override
  State<ApplyListenerPage> createState() => _ApplyListenerPageState();
}

class _ApplyListenerPageState extends State<ApplyListenerPage> {
  final _controller = ListenerApplicationController();

  bool _isLoading = true;
  bool _isSubmitting = false;
  ListenerApplicationModel? _existingApplication;

  final _fullNameController = TextEditingController();
  DateTime? _dob;
  String _gender = _genderOptions.first;

  String _currentStatus = 'student';
  final _institutionController = TextEditingController();
  final _courseController = TextEditingController();
  final _occupationController = TextEditingController();
  final _industryController = TextEditingController();

  bool? _previousSupportExperience;
  final _previousSupportExperienceController = TextEditingController();
  bool? _personalChallenges;
  final _personalChallengesController = TextEditingController();
  bool? _relevantTraining;
  final _relevantTrainingController = TextEditingController();

  bool? _comfortableWithEmotionalSupport;

  bool _understandsNotAProfessional = false;
  bool _agreesConfidentiality = false;
  bool _agreesGuidelines = false;

  File? _documentFile;
  String? _documentFileName;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _institutionController.dispose();
    _courseController.dispose();
    _occupationController.dispose();
    _industryController.dispose();
    _previousSupportExperienceController.dispose();
    _personalChallengesController.dispose();
    _relevantTrainingController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final application = await _controller.getMyLatestApplication();
    if (!mounted) return;

    if (application != null &&
        (application.status == 'pending' || application.status == 'approved')) {
      setState(() {
        _existingApplication = application;
        _isLoading = false;
      });
      return;
    }

    if (application != null) {
      // Rejected/withdrawn: show a status banner, then prefill the form from
      // their previous answers so they don't have to retype everything.
      _existingApplication = application;
      _fullNameController.text = application.fullName;
      _dob = application.dob;
      if (_genderOptions.contains(application.gender)) {
        _gender = application.gender;
      }
      _currentStatus = application.currentStatus;
      _institutionController.text = application.institution ?? '';
      _courseController.text = application.course ?? '';
      _occupationController.text = application.occupation ?? '';
      _industryController.text = application.industry ?? '';
      _previousSupportExperience = application.previousSupportExperience;
      _previousSupportExperienceController.text =
          application.previousSupportExperienceDescription ?? '';
      _personalChallenges = application.personalChallenges;
      _personalChallengesController.text =
          application.personalChallengesDescription ?? '';
      _relevantTraining = application.relevantTraining;
      _relevantTrainingController.text =
          application.relevantTrainingDescription ?? '';
      _comfortableWithEmotionalSupport =
          application.comfortableWithEmotionalSupport;
    } else {
      final profile = await _controller.getPrefillProfile();
      if (profile != null) {
        if (profile.name != null) _fullNameController.text = profile.name!;
        if (profile.dob != null) _dob = profile.dob;
        if (profile.gender != null && _genderOptions.contains(profile.gender)) {
          _gender = profile.gender!;
        }
      }
    }

    if (!mounted) return;
    setState(() => _isLoading = false);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickDob() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(2000),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _dob = picked);
  }

  Future<void> _pickDocument() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
    );
    if (result == null || result.files.single.path == null) return;

    final picked = result.files.single;
    if (picked.size > _maxDocumentSizeBytes) {
      _showMessage('That file is too large. Please choose one under 10 MB.');
      return;
    }

    setState(() {
      _documentFile = File(picked.path!);
      _documentFileName = picked.name;
    });
  }

  void _removeDocument() {
    setState(() {
      _documentFile = null;
      _documentFileName = null;
    });
  }

  Future<void> _withdraw() async {
    final application = _existingApplication;
    if (application == null) return;

    setState(() => _isSubmitting = true);
    final error = await _controller.withdrawApplication(application.id);
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (error != null) {
      _showMessage(error);
      return;
    }
    await _load();
  }

  Future<void> _submit() async {
    if (_fullNameController.text.trim().isEmpty) {
      _showMessage('Please enter your full name.');
      return;
    }
    if (_dob == null) {
      _showMessage('Please select your date of birth.');
      return;
    }
    if (_previousSupportExperience == null) {
      _showMessage('Please answer the previous support experience question.');
      return;
    }
    if (_personalChallenges == null) {
      _showMessage('Please answer the personal challenges question.');
      return;
    }
    if (_relevantTraining == null) {
      _showMessage('Please answer the relevant training question.');
      return;
    }
    if (_comfortableWithEmotionalSupport == null) {
      _showMessage('Please answer whether you are comfortable providing emotional support.');
      return;
    }
    if (_comfortableWithEmotionalSupport == false) {
      _showMessage(
        'Based on your answer, you may not be a fit for the listener role right now.',
      );
      return;
    }
    if (!_understandsNotAProfessional || !_agreesConfidentiality || !_agreesGuidelines) {
      _showMessage('Please accept all three declarations to continue.');
      return;
    }

    setState(() => _isSubmitting = true);

    final error = await _controller.submitApplication(
      fullName: _fullNameController.text,
      dob: _dob!,
      gender: _gender,
      currentStatus: _currentStatus,
      institution: _currentStatus == 'student' || _currentStatus == 'both'
          ? _institutionController.text
          : null,
      course: _currentStatus == 'student' || _currentStatus == 'both'
          ? _courseController.text
          : null,
      occupation: _currentStatus == 'working' || _currentStatus == 'both'
          ? _occupationController.text
          : null,
      industry: _currentStatus == 'working' || _currentStatus == 'both'
          ? _industryController.text
          : null,
      previousSupportExperience: _previousSupportExperience!,
      previousSupportExperienceDescription:
          _previousSupportExperienceController.text,
      personalChallenges: _personalChallenges!,
      personalChallengesDescription: _personalChallengesController.text,
      relevantTraining: _relevantTraining!,
      relevantTrainingDescription: _relevantTrainingController.text,
      comfortableWithEmotionalSupport: _comfortableWithEmotionalSupport!,
      agreesConfidentiality: _agreesConfidentiality,
      understandsListenerBoundaries: _understandsNotAProfessional,
      documentFile: _documentFile,
      documentFileName: _documentFileName,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (error != null) {
      _showMessage(error);
      return;
    }

    await _load();
    if (!mounted) return;
    _showMessage('Your application has been submitted.');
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
            'Apply to be a Listener',
            style: TextStyle(color: context.colors.ink, fontWeight: FontWeight.w700),
          ),
        ),
        body: SafeArea(
          child: _isLoading
 ? Center(child: CircularProgressIndicator(color: context.colors.ink))
              : _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    final application = _existingApplication;

    if (application != null && application.status == 'pending') {
      return _StatusOnlyView(
        icon: Icons.hourglass_top_rounded,
        iconColor: const Color(0xFFFFC56D),
        title: 'Application under review',
        message:
            'Your listener application is currently being reviewed. We\'ll let you know once a decision has been made.',
        submittedAt: application.submittedAt,
        isSubmitting: _isSubmitting,
        actionLabel: 'Withdraw Application',
        onAction: _withdraw,
      );
    }

    if (application != null && application.status == 'approved') {
      return _StatusOnlyView(
        icon: Icons.check_circle_outline_rounded,
        iconColor: context.colors.success,
        title: "You're already a listener!",
        message:
            'Congratulations! Your application to become a listener has been approved.',
        submittedAt: application.submittedAt,
        isSubmitting: false,
        actionLabel: 'Open Listener Dashboard',
        onAction: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ListenerDashboardPage()),
          );
        },
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (application != null && application.status == 'rejected') ...[
            _StatusBanner(
              icon: Icons.info_outline_rounded,
              color: const Color(0xFFFF8A8A),
              title: 'Your previous application was not approved',
              message: application.rejectionReason,
            ),
            const SizedBox(height: 16),
          ],
          if (application != null && application.status == 'withdrawn') ...[
 _StatusBanner(
              icon: Icons.info_outline_rounded,
              color: context.colors.ink.withValues(alpha: 0.70),
              title: 'You withdrew your previous application',
              message: null,
            ),
            const SizedBox(height: 16),
          ],
          _sectionHeader('Personal Information'),
          _personalInfoSection(),
          const SizedBox(height: 22),
          _sectionHeader('Current Situation'),
          _currentSituationSection(),
          const SizedBox(height: 22),
          _sectionHeader('Experience & Background'),
          _experienceSection(),
          const SizedBox(height: 22),
          _sectionHeader('Supporting Documents (optional)'),
          _documentsSection(),
          const SizedBox(height: 22),
          _sectionHeader('Listener Responsibilities'),
          _responsibilitiesSection(),
          const SizedBox(height: 22),
          _sectionHeader('Declaration'),
          _declarationSection(),
          const SizedBox(height: 24),
          _submitButton(),
        ],
      ),
    );
  }

  // ---- Sections ----------------------------------------------------------

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
 style: TextStyle(
          color: context.colors.ink,
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: AppCard.decoration(context, ),
      child: child,
    );
  }

  Widget _personalInfoSection() {
    return _card(
      child: Column(
        children: [
          TextField(
            controller: _fullNameController,
 style: TextStyle(color: context.colors.ink),
            decoration: _fieldDecoration('Full name'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickDob,
            icon: const Icon(Icons.cake_outlined),
            label: Text(
              _dob == null
                  ? 'Select date of birth'
                  : '${_dob!.day}/${_dob!.month}/${_dob!.year}',
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: context.colors.ink,
              side: BorderSide(color: context.colors.ink.withValues(alpha: 0.24)),
              minimumSize: const Size.fromHeight(48),
              alignment: Alignment.centerLeft,
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _gender,
            dropdownColor: context.colors.dialogSurface,
 style: TextStyle(color: context.colors.ink),
            decoration: _fieldDecoration('Gender'),
            items: [
              for (final option in _genderOptions)
                DropdownMenuItem(value: option, child: Text(option)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _gender = value);
            },
          ),
        ],
      ),
    );
  }

  Widget _currentSituationSection() {
    return _card(
      child: Column(
        children: [
          DropdownButtonFormField<String>(
            initialValue: _currentStatus,
            dropdownColor: context.colors.dialogSurface,
 style: TextStyle(color: context.colors.ink),
            decoration: _fieldDecoration('Current status'),
            items: const [
              DropdownMenuItem(value: 'student', child: Text('Student')),
              DropdownMenuItem(value: 'working', child: Text('Working')),
              DropdownMenuItem(value: 'both', child: Text('Both')),
              DropdownMenuItem(value: 'other', child: Text('Other')),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _currentStatus = value);
            },
          ),
          if (_currentStatus == 'student' || _currentStatus == 'both') ...[
            const SizedBox(height: 12),
            TextField(
              controller: _institutionController,
 style: TextStyle(color: context.colors.ink),
              decoration: _fieldDecoration('Institution'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _courseController,
 style: TextStyle(color: context.colors.ink),
              decoration: _fieldDecoration('Course / programme'),
            ),
          ],
          if (_currentStatus == 'working' || _currentStatus == 'both') ...[
            const SizedBox(height: 12),
            TextField(
              controller: _occupationController,
 style: TextStyle(color: context.colors.ink),
              decoration: _fieldDecoration('Occupation'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _industryController,
 style: TextStyle(color: context.colors.ink),
              decoration: _fieldDecoration('Industry / company (optional)'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _experienceSection() {
    return _card(
      child: Column(
        children: [
          _yesNoQuestion(
            question:
                'Have you previously supported someone who was going through a difficult period?',
            value: _previousSupportExperience,
            onChanged: (v) => setState(() => _previousSupportExperience = v),
          ),
          if (_previousSupportExperience == true) ...[
            const SizedBox(height: 10),
            _wordLimitedField(
              controller: _previousSupportExperienceController,
              hint: 'Please briefly describe your experience.',
            ),
          ],
 Divider(color: context.colors.ink.withValues(alpha: 0.24), height: 28),
          _yesNoQuestion(
            question:
                'Have you ever experienced significant personal or emotional challenges?',
            value: _personalChallenges,
            onChanged: (v) => setState(() => _personalChallenges = v),
          ),
          if (_personalChallenges == true) ...[
            const SizedBox(height: 10),
            _wordLimitedField(
              controller: _personalChallengesController,
              hint: 'How did you handle the situation and overcome it?',
            ),
          ],
 Divider(color: context.colors.ink.withValues(alpha: 0.24), height: 28),
          _yesNoQuestion(
            question:
                'Have you received any training related to counselling, peer support, mentoring, mental-health awareness, volunteering, or similar areas?',
            value: _relevantTraining,
            onChanged: (v) => setState(() => _relevantTraining = v),
          ),
          if (_relevantTraining == true) ...[
            const SizedBox(height: 10),
            _wordLimitedField(
              controller: _relevantTrainingController,
              hint: 'Please describe the training or experience.',
            ),
          ],
        ],
      ),
    );
  }

  Widget _documentsSection() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Training certificate, volunteer certificate, or other relevant qualification. PDF, JPG or PNG, up to 10 MB.',
            style: TextStyle(color: context.colors.ink.withValues(alpha: 0.68), fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          if (_documentFileName != null)
            Row(
              children: [
 Icon(Icons.description_outlined, color: context.colors.ink.withValues(alpha: 0.70), size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _documentFileName!,
                    overflow: TextOverflow.ellipsis,
 style: TextStyle(color: context.colors.ink),
                  ),
                ),
                IconButton(
 icon: Icon(Icons.close, color: context.colors.ink.withValues(alpha: 0.70), size: 20),
                  onPressed: _removeDocument,
                ),
              ],
            )
          else
            OutlinedButton.icon(
              onPressed: _pickDocument,
              icon: const Icon(Icons.upload_file_outlined),
              label: const Text('Choose file'),
              style: OutlinedButton.styleFrom(
                foregroundColor: context.colors.ink,
                side: BorderSide(color: context.colors.ink.withValues(alpha: 0.24)),
                minimumSize: const Size.fromHeight(48),
              ),
            ),
        ],
      ),
    );
  }

  Widget _responsibilitiesSection() {
    return _card(
      child: Column(
        children: [
          _yesNoQuestion(
            question:
                'Are you comfortable listening to people discuss personal or emotional difficulties?',
            value: _comfortableWithEmotionalSupport,
            onChanged: (v) => setState(() => _comfortableWithEmotionalSupport = v),
          ),
          if (_comfortableWithEmotionalSupport == false) ...[
            const SizedBox(height: 10),
            const Text(
              'Based on this answer, you may not be a good fit for the listener role at this time.',
              style: TextStyle(color: Color(0xFFFF8A8A), fontSize: 12.5),
            ),
          ],
        ],
      ),
    );
  }

  Widget _declarationSection() {
    return _card(
      child: Column(
        children: [
          _declarationCheckbox(
            value: _understandsNotAProfessional,
            onChanged: (v) => setState(() => _understandsNotAProfessional = v ?? false),
            label:
                'I understand that being a Mindly listener does not make me a qualified mental-health professional.',
          ),
          _declarationCheckbox(
            value: _agreesConfidentiality,
            onChanged: (v) => setState(() => _agreesConfidentiality = v ?? false),
            label: 'I agree to maintain the confidentiality of information shared by Mindly users.',
          ),
          _declarationCheckbox(
            value: _agreesGuidelines,
            onChanged: (v) => setState(() => _agreesGuidelines = v ?? false),
            label: "I agree to follow Mindly's listener guidelines and platform rules.",
          ),
        ],
      ),
    );
  }

  Widget _submitButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _isSubmitting ? null : _submit,
        style: ElevatedButton.styleFrom(
          backgroundColor: context.colors.ink,
          foregroundColor: context.colors.inkInverse,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: _isSubmitting
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            : const Text('Submit Application', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
    );
  }

  // ---- Small building blocks ---------------------------------------------

  InputDecoration _fieldDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: context.colors.ink.withValues(alpha: 0.68)),
      filled: true,
      fillColor: context.colors.ink.withValues(alpha: 0.06),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: context.colors.ink.withValues(alpha: 0.14)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: context.colors.ink.withValues(alpha: 0.14)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
 borderSide: BorderSide(color: context.colors.ink),
      ),
    );
  }

  Widget _yesNoQuestion({
    required String question,
    required bool? value,
    required ValueChanged<bool?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          question,
 style: TextStyle(color: context.colors.ink, fontSize: 14, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _yesNoOption(label: 'Yes', selected: value == true, onTap: () => onChanged(true)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _yesNoOption(label: 'No', selected: value == false, onTap: () => onChanged(false)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _yesNoOption({required String label, required bool selected, required VoidCallback onTap}) {
    return Material(
      color: selected ? context.colors.ink.withValues(alpha: 0.22) : context.colors.ink.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(AppCard.smallRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppCard.smallRadius),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppCard.smallRadius),
            border: Border.all(color: selected ? context.colors.ink : context.colors.ink.withValues(alpha: 0.14)),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: context.colors.ink,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _wordLimitedField({required TextEditingController controller, required String hint}) {
    final count = wordCount(controller.text);
    final overLimit = count > kListenerApplicationMaxDescriptionWords;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        TextField(
          controller: controller,
          maxLines: 4,
 style: TextStyle(color: context.colors.ink),
          decoration: _fieldDecoration(hint),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 4),
        Text(
          '$count / $kListenerApplicationMaxDescriptionWords words',
          style: TextStyle(
            color: overLimit ? const Color(0xFFFF8A8A) : context.colors.ink.withValues(alpha: 0.54),
            fontSize: 12,
            fontWeight: overLimit ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _declarationCheckbox({
    required bool value,
    required ValueChanged<bool?> onChanged,
    required String label,
  }) {
    return CheckboxListTile(
      value: value,
      onChanged: onChanged,
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
      activeColor: context.colors.ink,
      checkColor: context.colors.inkInverse,
      side: BorderSide(color: context.colors.ink.withValues(alpha: 0.4)),
 title: Text(label, style: TextStyle(color: context.colors.ink, fontSize: 13.5, height: 1.3)),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? message;

  const _StatusBanner({
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: AppCard.decoration(context, ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
 style: TextStyle(color: context.colors.ink, fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
                if (message != null && message!.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    message!,
                    style: TextStyle(color: context.colors.ink.withValues(alpha: 0.72), fontSize: 12.5, height: 1.3),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusOnlyView extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String message;
  final DateTime? submittedAt;
  final bool isSubmitting;
  final String actionLabel;
  final VoidCallback onAction;

  const _StatusOnlyView({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.message,
    required this.submittedAt,
    required this.isSubmitting,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: iconColor, size: 56),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
 style: TextStyle(color: context.colors.ink, fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.colors.ink.withValues(alpha: 0.72), fontSize: 13.5, height: 1.4),
            ),
            if (submittedAt != null) ...[
              const SizedBox(height: 6),
              Text(
                'Submitted ${submittedAt!.day}/${submittedAt!.month}/${submittedAt!.year}',
                style: TextStyle(color: context.colors.ink.withValues(alpha: 0.5), fontSize: 12),
              ),
            ],
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: isSubmitting ? null : onAction,
                style: OutlinedButton.styleFrom(
                  foregroundColor: context.colors.ink,
                  side: BorderSide(color: context.colors.ink.withValues(alpha: 0.35)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(actionLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
