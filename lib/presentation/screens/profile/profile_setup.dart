import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:task_tracker/core/localization/app_localizations.dart';
import 'package:task_tracker/core/routes/app_routes.dart';
import 'package:task_tracker/core/utils/app_validators.dart';
import 'package:task_tracker/core/utils/extensions/context_extension.dart';
import 'package:task_tracker/core/utils/extensions/widget_extensions.dart';
import 'package:task_tracker/core/utils/loading_overlay.dart';
import 'package:task_tracker/core/utils/message_utils.dart';

import '../../../core/theme/app_colors.dart';
import '../../providers/auth_provider.dart';

/// Profile setup screen for collecting user information.
///
/// Shown when user data is null or profile is incomplete.
/// Also used for editing existing profile data.
class ProfileSetup extends StatefulWidget {
  /// If true, the form is pre-filled with existing data for editing
  final bool isEditing;

  const ProfileSetup({super.key, this.isEditing = false});

  @override
  State<ProfileSetup> createState() => _ProfileSetupState();
}

class _ProfileSetupState extends State<ProfileSetup>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _ageController = TextEditingController();
  final _locationController = TextEditingController();

  String? _selectedGender;
  String? _photoBase64;
  File? _selectedImageFile;

  late AnimationController _animController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeInOut,
    );
    _animController.forward();

    // Pre-fill data if editing
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _prefillData();
    });
  }

  void _prefillData() {
    if (!mounted) return;
    final authProvider = context.read<AuthProvider>();
    final user = authProvider.userData;
    if (user != null) {
      _emailController.text = user.email;
      if (widget.isEditing || user.isProfileComplete) {
        _firstNameController.text = user.firstName ?? '';
        _lastNameController.text = user.lastName ?? '';
        _selectedGender = user.gender;
        if (user.age != null) _ageController.text = user.age.toString();
        _locationController.text = user.location ?? '';
        if (user.hasProfilePhoto) {
          _photoBase64 = user.photoUrl;
        }
        if (mounted) setState(() {});
      }
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _ageController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 75,
      );

      if (!mounted) return;

      if (pickedFile != null) {
        final file = File(pickedFile.path);
        final bytes = await file.readAsBytes();
        if (!mounted) return;
        setState(() {
          _selectedImageFile = file;
          _photoBase64 = base64Encode(bytes);
        });
      }
    } catch (e) {
      if (mounted) {
        context.showErrorToast(e.toString());
      }
    }
  }

  void _showImageSourceSheet() {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);

    showModalBottomSheet(
      context: context,
      backgroundColor: theme.cardTheme.color,
      enableDrag: true,
      isDismissible: false,
      showDragHandle: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: double.infinity),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Container(
              //   width: (context.screenWidth * 0.2),
              //   height: 4,
              //   decoration: BoxDecoration(
              //     color: AppColors.grey.withValues(alpha: 0.3),
              //     borderRadius: BorderRadius.circular(2),
              //   ),
              // ),
              // const SizedBox(height: 20),
              Text(
                loc?.translate('choose_photo_source') ?? 'Choose Photo Source',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildSourceOption(
                    icon: Icons.camera_alt_rounded,
                    label: loc?.translate('camera') ?? 'Camera',
                    color: AppColors.warning,
                    onTap: () {
                      Navigator.pop(ctx);
                      _pickImage(ImageSource.camera);
                    },
                  ),
                  _buildSourceOption(
                    icon: Icons.photo_library_rounded,
                    label: loc?.translate('gallery') ?? 'Gallery',
                    color: AppColors.success,
                    onTap: () {
                      Navigator.pop(ctx);
                      _pickImage(ImageSource.gallery);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSourceOption({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                shape: BoxShape.circle,
                border: Border.all(
                  color: color.withValues(alpha: 0.3),
                  width: 2,
                ),
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: context.textTheme.bodyMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    final authProvider = context.read<AuthProvider>();
    final loc = AppLocalizations.of(context);

    final success = await context.withLoading(
      message: loc?.translate('profile_updating') ?? 'Profile updating...',
      future: authProvider.saveProfileSetup(
        firstName: _firstNameController.text.trim(),
        lastName: _lastNameController.text.trim().isEmpty
            ? null
            : _lastNameController.text.trim(),
        email: _emailController.text.trim(),
        photoUrl: _photoBase64,
        gender: _selectedGender,
        age: _ageController.text.trim().isEmpty
            ? null
            : int.tryParse(_ageController.text.trim()),
        location: _locationController.text.trim().isEmpty
            ? null
            : _locationController.text.trim(),
      ),
    );

    if (mounted) {
      if (success) {
        context.showSuccessToast(
          loc?.translate('profile_updated') ?? 'Profile updated successfully',
        );
        if (widget.isEditing && Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        } else {
          AppRoutes.navigateAndRemoveUntil(context, AppRoutes.home);
        }
      } else {
        context.showErrorToast(
          authProvider.errorMessage ?? 'Failed to save profile',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isCompact = context.isCompact;
    final isMedium = context.isMedium;
    final isExpanded = context.isExpanded;
    final isShort = context.isShortViewport;

    return Scaffold(
      appBar: widget.isEditing
          ? AppBar(
              title: Text(
                loc?.translate('edit_profile') ?? 'Edit Profile',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              centerTitle: true,
              elevation: 0,
              backgroundColor: Colors.transparent,
              automaticallyImplyLeading: true,
              foregroundColor: context.theme.colorScheme.primary,
            )
          : null,
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Expanded (> 840 and height > 550): 2-pane split screen
              if (isExpanded) {
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1040),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 32,
                        vertical: 24,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Left Pane: Photo & Branding
                          Expanded(
                            flex: 5,
                            child: SingleChildScrollView(
                              physics: const ClampingScrollPhysics(),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (!widget.isEditing) ...[
                                    const SizedBox(height: 24),
                                    Text(
                                      loc?.translate('profile_setup_title') ??
                                          'Set Up Your Profile',
                                      style: theme.textTheme.headlineSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.bold,
                                            color: theme.colorScheme.primary,
                                          ),
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      loc?.translate('user-profile-error') ??
                                          "Let's set up your profile!",
                                      style: theme.textTheme.bodyMedium,
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 32),
                                  ],
                                  _buildPhotoSection(
                                    loc,
                                    theme,
                                    isDark,
                                    size: 140,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 48),
                          // Right Pane: Form fields & Save action
                          Expanded(
                            flex: 6,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 520),
                              child: SingleChildScrollView(
                                physics: const ClampingScrollPhysics(),
                                child: Form(
                                  key: _formKey,
                                  child: Column(
                                    children: [
                                      _buildFormFields(loc, theme, isDark),
                                      const SizedBox(height: 24),
                                      context.themedElevatedButton(
                                        label:
                                            loc?.translate('save_profile') ??
                                            'Save Profile',
                                        onPressed: _saveProfile,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              // Medium (600 <= width <= 840) or Compact (width < 600 || height <= 550)
              final double photoSize = isMedium ? 120 : (isShort ? 96 : 112);

              return Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isCompact ? double.infinity : 580,
                  ),
                  child: SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    padding: EdgeInsets.symmetric(
                      horizontal: context.horizontalPadding,
                      vertical: isShort ? 12 : 20,
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        children: [
                          if (!widget.isEditing) ...[
                            SizedBox(height: isShort ? 8 : 16),
                            Text(
                              loc?.translate('profile_setup_title') ??
                                  'Set Up Your Profile',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              loc?.translate('user-profile-error') ??
                                  "Let's set up your profile!",
                              style: theme.textTheme.labelLarge,
                              textAlign: TextAlign.center,
                            ),
                            SizedBox(height: isShort ? 12 : 16),
                          ],
                          _buildPhotoSection(
                            loc,
                            theme,
                            isDark,
                            size: photoSize,
                          ),
                          SizedBox(height: isShort ? 16 : 24),
                          _buildFormFields(loc, theme, isDark),
                          SizedBox(height: context.verticalSpacing),
                          context.themedElevatedButton(
                            label:
                                loc?.translate('save_profile') ??
                                'Save Profile',
                            onPressed: _saveProfile,
                          ),
                          SizedBox(height: isShort ? 12 : 24),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildFormFields(AppLocalizations? loc, ThemeData theme, bool isDark) {
    return Column(
      children: [
        context.themedTextField(
          controller: _firstNameController,
          label: loc?.translate('first_name') ?? 'First Name',
          prefixIcon: Icons.person_outline_rounded,
          validator: (val) => Validators.validateRequired(
            val,
            fieldName: 'First Name',
            context: context,
          ),
        ),
        textFieldSpace(),
        context.themedTextField(
          controller: _lastNameController,
          label: loc?.translate('last_name') ?? 'Last Name',
          prefixIcon: Icons.person_outline_rounded,
        ),
        textFieldSpace(),
        context.themedTextField(
          controller: _emailController,
          label: loc?.translate('email') ?? 'Email',
          prefixIcon: Icons.email_outlined,
          keyboardType: TextInputType.emailAddress,
          validator: (val) => Validators.validateEmail(
            val,
            errorMessage:
                loc?.translate('email_required_profile') ?? 'Email is required',
            context: context,
          ),
        ),
        textFieldSpace(),
        _buildGenderDropdown(loc, theme, isDark),
        textFieldSpace(),
        context.themedTextField(
          controller: _ageController,
          label: loc?.translate('age') ?? 'Age',
          prefixIcon: Icons.cake_outlined,
          keyboardType: TextInputType.number,
          hint: loc?.translate('enter_age') ?? 'Enter your age',
        ),
        textFieldSpace(),
        context.themedTextField(
          controller: _locationController,
          label: loc?.translate('location') ?? 'Location',
          prefixIcon: Icons.location_on_outlined,
          hint: loc?.translate('enter_location') ?? 'Enter your location',
        ),
      ],
    );
  }

  Widget _buildPhotoSection(
    AppLocalizations? loc,
    ThemeData theme,
    bool isDark, {
    double size = 112,
  }) {
    return Center(
      child: GestureDetector(
        onTap: _showImageSourceSheet,
        child: Stack(
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: (context.isDarkMode)
                      ? [
                          theme.colorScheme.primary,
                          theme.colorScheme.secondary.withValues(alpha: 0.4),
                        ]
                      : [
                          theme.colorScheme.primary.withValues(alpha: 0.15),
                          theme.colorScheme.secondary.withValues(alpha: 0.15),
                        ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(
                  color: (context.isDarkMode)
                      ? theme.colorScheme.onPrimary
                      : theme.colorScheme.primary.withValues(alpha: 0.3),
                  width: 3,
                ),
                boxShadow: [
                  BoxShadow(
                    color: theme.colorScheme.primary.withValues(alpha: 0.15),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: ClipOval(
                child: _selectedImageFile != null
                    ? Image.file(
                        _selectedImageFile!,
                        fit: BoxFit.cover,
                        width: 120,
                        height: 120,
                      )
                    : (_photoBase64 != null && _photoBase64!.isNotEmpty)
                    ? Image.memory(
                        base64Decode(_photoBase64!),
                        fit: BoxFit.cover,
                        width: 120,
                        height: 120,
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_a_photo_rounded,
                            size: (context.isTablet) ? 42 : 36,
                            color: (context.isDarkMode)
                                ? theme.colorScheme.onPrimary
                                : theme.colorScheme.primary.withValues(
                                    alpha: 0.6,
                                  ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Text(
                              loc?.translate('tap_to_add_photo') ??
                                  'Tap to add',
                              style: TextStyle(
                                fontSize: 10,
                                color: (context.isDarkMode)
                                    ? theme.colorScheme.onPrimary
                                    : theme.colorScheme.primary,
                                fontWeight: FontWeight.w500,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            // Camera badge
            Positioned(
              bottom: (context.isTablet) ? 8 : 4,
              right: (context.isTablet) ? 8 : 4,
              child: Container(
                width: (context.isTablet) ? 48 : 34,
                height: (context.isTablet) ? 48 : 34,
                decoration: BoxDecoration(
                  color: (context.isDarkMode)
                      ? theme.colorScheme.onPrimary
                      : theme.colorScheme.primary,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: (context.isDarkMode)
                        ? theme.colorScheme.secondary
                        : theme.colorScheme.onSecondary,
                    width: 3,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: theme.colorScheme.primary.withValues(alpha: 0.3),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Icon(
                  Icons.camera_alt_rounded,
                  color: (context.isDarkMode)
                      ? theme.colorScheme.secondary
                      : theme.colorScheme.onSecondary,
                  size: (context.isTablet) ? 28 : 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGenderDropdown(
    AppLocalizations? loc,
    ThemeData theme,
    bool isDark,
  ) {
    final genderOptions = [
      {'value': 'male', 'label': loc?.translate('male') ?? 'Male'},
      {'value': 'female', 'label': loc?.translate('female') ?? 'Female'},
      {'value': 'other', 'label': loc?.translate('other_gender') ?? 'Other'},
      {
        'value': 'prefer_not_to_say',
        'label': loc?.translate('prefer_not_to_say') ?? 'Prefer not to say',
      },
    ];

    return DropdownButtonFormField<String>(
      initialValue: _selectedGender,
      decoration: InputDecoration(
        labelText: loc?.translate('gender') ?? 'Gender',
        prefixIcon: Icon(
          Icons.wc_rounded,
          color: theme.colorScheme.primary.withValues(alpha: 0.7),
        ),
        filled: true,
        fillColor: isDark
            ? AppColors.darkCardBackground
            : AppColors.lightCardBackground,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: theme.colorScheme.primary, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),
      items: genderOptions
          .map(
            (g) => DropdownMenuItem<String>(
              value: g['value'],
              child: Text(g['label']!, style: theme.textTheme.bodyLarge),
            ),
          )
          .toList(),
      onChanged: (val) => setState(() => _selectedGender = val),
    );
  }

  Widget textFieldSpace() {
    return SizedBox(height: (context.isTablet) ? 24 : 16);
  }
}
