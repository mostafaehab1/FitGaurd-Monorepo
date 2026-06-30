import 'dart:io';

import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/features/fitguard/data/fitguard_repository.dart';
import 'package:fit_guard_app/shared/loading_states.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

class CoachApplicationScreen extends StatefulWidget {
  const CoachApplicationScreen({super.key});
  @override
  State<CoachApplicationScreen> createState() => _CoachApplicationScreenState();
}

class _CoachApplicationScreenState extends State<CoachApplicationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullName = TextEditingController();
  final _phone = TextEditingController();
  final _nationalId = TextEditingController();
  final _bio = TextEditingController();
  final _specialties = TextEditingController();
  final _years = TextEditingController(text: '1');
  final _picker = ImagePicker();

  XFile? _idDoc;
  final List<XFile> _certificates = [];
  bool _loading = false;

  @override
  void dispose() {
    _fullName.dispose();
    _phone.dispose();
    _nationalId.dispose();
    _bio.dispose();
    _specialties.dispose();
    _years.dispose();
    super.dispose();
  }

  Future<XFile?> _pickImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return null;
    return _picker.pickImage(source: source, imageQuality: 85, maxWidth: 2000);
  }

  Future<void> _pickId() async {
    final file = await _pickImage();
    if (file != null && mounted) setState(() => _idDoc = file);
  }

  Future<void> _addCertificate() async {
    final file = await _pickImage();
    if (file != null && mounted) setState(() => _certificates.add(file));
  }

  List<String> _parsedSpecialties() => _specialties.text
      .split(',')
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList();

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final formValid = _formKey.currentState!.validate();
    if (_idDoc == null) {
      _message('Please upload a photo of your government ID.', AppColors.error);
      return;
    }
    if (!formValid) return;

    setState(() => _loading = true);
    final uploadedMediaIds = <String>[];
    try {
      final repo = FitGuardRepository.instance;
      final idMedia = await repo.uploadMedia(_idDoc!.path, 'coach_id_doc');
      uploadedMediaIds.add(idMedia);
      final certificates = <String>[];
      for (final file in _certificates) {
        final mediaId = await repo.uploadMedia(file.path, 'certification');
        certificates.add(mediaId);
        uploadedMediaIds.add(mediaId);
      }
      await repo.applyAsCoach(
        fullName: _fullName.text.trim(),
        phone: _phone.text.trim(),
        nationalIdNumber: _nationalId.text.trim(),
        bio: _bio.text.trim(),
        specialties: _parsedSpecialties(),
        yearsExperience: int.parse(_years.text),
        governmentIdMediaId: idMedia,
        certificationMediaIds: certificates,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          icon: const Icon(
            Icons.verified_outlined,
            color: AppColors.primary,
            size: 38,
          ),
          title: const Text('Application submitted'),
          content: const Text(
            'Thanks! Our team will review your credentials and let you know. '
            'You can keep using FitGuard in the meantime.',
            textAlign: TextAlign.center,
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (error) {
      for (final mediaId in uploadedMediaIds) {
        await FitGuardRepository.instance
            .deleteMedia(mediaId)
            .catchError((_) {});
      }
      _message(
        isOfflineError(error)
            ? 'No internet connection. Check your connection and try again.'
            : 'Couldn’t submit your application. Please try again.',
        AppColors.error,
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _message(String text, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(text), backgroundColor: color));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(title: const Text('Become a Coach')),
    body: Form(
      key: _formKey,
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          _IntroBanner(),
          const SizedBox(height: 16),
          _Section(
            icon: Icons.person_outline_rounded,
            title: 'Your details',
            subtitle: 'Verified by our team — kept private.',
            children: [
              _field(
                _fullName,
                'Full legal name',
                icon: Icons.badge_outlined,
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 12),
              _field(
                _phone,
                'Phone number',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s-]')),
                ],
              ),
              const SizedBox(height: 12),
              _field(
                _nationalId,
                'National ID number',
                icon: Icons.fingerprint,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9]')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          _Section(
            icon: Icons.workspace_premium_outlined,
            title: 'Experience',
            subtitle: 'Tell members what you bring.',
            children: [
              _field(
                _years,
                'Years of experience',
                icon: Icons.timeline_outlined,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9]')),
                ],
                validator: (value) {
                  final n = int.tryParse(value?.trim() ?? '');
                  if (n == null) return 'Enter a number';
                  if (n < 0 || n > 70) return 'Enter a realistic value';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              _field(
                _specialties,
                'Specialties',
                icon: Icons.fitness_center_outlined,
                hint: 'Strength, Weight loss, Mobility',
                helper: 'Separate each specialty with a comma.',
                validator: (_) => _parsedSpecialties().isEmpty
                    ? 'Add at least one specialty'
                    : null,
              ),
              const SizedBox(height: 12),
              _field(
                _bio,
                'Professional bio',
                icon: Icons.description_outlined,
                lines: 5,
                hint: 'Your background, approach and who you help best.',
                validator: (value) => (value?.trim().length ?? 0) < 30
                    ? 'Tell us a bit more (at least 30 characters)'
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 14),
          _Section(
            icon: Icons.folder_open_outlined,
            title: 'Documents',
            subtitle: 'Proof of identity and certifications.',
            children: [
              _DocumentTile(
                label: 'Government ID',
                required: true,
                file: _idDoc,
                onPick: _pickId,
                onRemove: () => setState(() => _idDoc = null),
              ),
              const SizedBox(height: 12),
              const Text(
                'Certificates',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              const Text(
                'Optional, but they make your application much stronger.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 10),
              if (_certificates.isNotEmpty)
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (var i = 0; i < _certificates.length; i++)
                      _Thumb(
                        file: _certificates[i],
                        onRemove: () =>
                            setState(() => _certificates.removeAt(i)),
                      ),
                  ],
                ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _addCertificate,
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: Text(
                  _certificates.isEmpty
                      ? 'Add a certificate'
                      : 'Add another certificate',
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: _loading ? null : _submit,
            icon: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.send_rounded),
            label: Text(_loading ? 'Submitting…' : 'Submit application'),
          ),
        ],
      ),
    ),
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    IconData? icon,
    int lines = 1,
    String? hint,
    String? helper,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    TextCapitalization textCapitalization = TextCapitalization.none,
    String? Function(String?)? validator,
  }) => TextFormField(
    controller: controller,
    maxLines: lines,
    keyboardType: keyboardType,
    inputFormatters: inputFormatters,
    textCapitalization: textCapitalization,
    validator:
        validator ??
        (value) =>
            value == null || value.trim().isEmpty ? 'This field is required' : null,
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      helperText: helper,
      helperMaxLines: 2,
      prefixIcon: icon == null ? null : Icon(icon),
      alignLabelWithHint: lines > 1,
    ),
  );
}

class _IntroBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.primarySoft,
      borderRadius: BorderRadius.circular(12),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.verified_user_outlined, color: AppColors.primaryDark),
        SizedBox(width: 12),
        Expanded(
          child: Text(
            'Coaches are manually verified. Share accurate details and clear '
            'photos so our team can approve you quickly.',
            style: TextStyle(color: AppColors.primaryDark, height: 1.35),
          ),
        ),
      ],
    ),
  );
}

class _Section extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> children;
  const _Section({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: AppColors.primaryDark, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ...children,
      ],
    ),
  );
}

class _DocumentTile extends StatelessWidget {
  final String label;
  final bool required;
  final XFile? file;
  final VoidCallback onPick;
  final VoidCallback onRemove;
  const _DocumentTile({
    required this.label,
    required this.required,
    required this.file,
    required this.onPick,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    if (file != null) {
      return Row(
        children: [
          _Thumb(file: file!, onRemove: onRemove),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                const Row(
                  children: [
                    Icon(
                      Icons.check_circle,
                      size: 15,
                      color: AppColors.success,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Uploaded',
                      style: TextStyle(color: AppColors.success, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                GestureDetector(
                  onTap: onPick,
                  child: const Text(
                    'Replace photo',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }
    return InkWell(
      onTap: onPick,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
          color: AppColors.surfaceMuted,
        ),
        child: Row(
          children: [
            const Icon(Icons.upload_file_outlined, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                required ? '$label (required)' : label,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  final XFile file;
  final VoidCallback onRemove;
  const _Thumb({required this.file, required this.onRemove});

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(
          File(file.path),
          width: 72,
          height: 72,
          fit: BoxFit.cover,
        ),
      ),
      Positioned(
        top: -8,
        right: -8,
        child: GestureDetector(
          onTap: onRemove,
          child: Container(
            decoration: const BoxDecoration(
              color: AppColors.error,
              shape: BoxShape.circle,
            ),
            padding: const EdgeInsets.all(3),
            child: const Icon(Icons.close, size: 15, color: Colors.white),
          ),
        ),
      ),
    ],
  );
}
