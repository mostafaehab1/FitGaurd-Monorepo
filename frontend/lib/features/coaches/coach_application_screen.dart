import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/features/fitguard/data/fitguard_repository.dart';
import 'package:fit_guard_app/shared/loading_states.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class CoachApplicationScreen extends StatefulWidget {
  const CoachApplicationScreen({super.key});
  @override
  State<CoachApplicationScreen> createState() => _CoachApplicationScreenState();
}

class _CoachApplicationScreenState extends State<CoachApplicationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _bio = TextEditingController();
  final _specialties = TextEditingController();
  final _years = TextEditingController(text: '1');
  final _picker = ImagePicker();
  XFile? _id;
  final List<XFile> _certificates = [];
  bool _loading = false;

  @override
  void dispose() {
    _bio.dispose();
    _specialties.dispose();
    _years.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _id == null) {
      _message('Select your government ID.', AppColors.error);
      return;
    }
    setState(() => _loading = true);
    final uploadedMediaIds = <String>[];
    try {
      final repo = FitGuardRepository.instance;
      final idMedia = await repo.uploadMedia(_id!.path, 'coach_id_doc');
      uploadedMediaIds.add(idMedia);
      final certificates = <String>[];
      for (final file in _certificates) {
        final mediaId = await repo.uploadMedia(file.path, 'certification');
        certificates.add(mediaId);
        uploadedMediaIds.add(mediaId);
      }
      await repo.applyAsCoach(
        bio: _bio.text.trim(),
        specialties: _specialties.text
            .split(',')
            .map((item) => item.trim())
            .where((item) => item.isNotEmpty)
            .toList(),
        yearsExperience: int.parse(_years.text),
        governmentIdMediaId: idMedia,
        certificationMediaIds: certificates,
      );
      _message('Coach application submitted.', AppColors.success);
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
        padding: const EdgeInsets.all(20),
        children: [
          _field(_bio, 'Professional bio', lines: 5),
          _field(_specialties, 'Specialties, comma separated'),
          _field(_years, 'Years of experience', number: true),
          OutlinedButton.icon(
            onPressed: () async {
              final file = await _picker.pickImage(source: ImageSource.gallery);
              if (file != null && mounted) setState(() => _id = file);
            },
            icon: const Icon(Icons.badge),
            label: Text(_id == null ? 'Select government ID' : 'ID selected'),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              final file = await _picker.pickImage(source: ImageSource.gallery);
              if (file != null && mounted) {
                setState(() => _certificates.add(file));
              }
            },
            icon: const Icon(Icons.workspace_premium),
            label: Text('Add certificate (${_certificates.length})'),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _loading ? null : _submit,
            child: _loading
                ? const CircularProgressIndicator()
                : const Text('Submit Application'),
          ),
        ],
      ),
    ),
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    int lines = 1,
    bool number = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      maxLines: lines,
      keyboardType: number ? TextInputType.number : TextInputType.text,
      validator: (value) =>
          value == null || value.trim().isEmpty ? 'Required' : null,
      decoration: InputDecoration(labelText: label),
    ),
  );
}
