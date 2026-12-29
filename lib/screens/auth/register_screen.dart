import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/member.dart';
import '../../services/repository.dart';
import '../../services/sheet_api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/responsive.dart';
import '../../utils/text_formatters.dart';
import '../../widgets/glass_card.dart';
import 'pending_verification_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _firstNameCtrl = TextEditingController();
  final _middleNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _dobCtrl = TextEditingController();
  final _occupationCtrl = TextEditingController();
  final _qualificationCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _districtCtrl = TextEditingController();
  final _nativePlaceCtrl = TextEditingController();

  String _selectedGender = 'Male';
  String? _selectedBloodGroup;
  String? _selectedMaritalStatus;

  bool _isRegistering = false;
  String? _statusMessage;
  bool _isError = false;

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _middleNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _dobCtrl.dispose();
    _occupationCtrl.dispose();
    _qualificationCtrl.dispose();
    _cityCtrl.dispose();
    _districtCtrl.dispose();
    _nativePlaceCtrl.dispose();
    super.dispose();
  }

  String? _validatePhone10() {
    final raw = _phoneCtrl.text.trim();
    if (!RegExp(r'^\d{10}$').hasMatch(raw)) {
      return 'Please enter a valid 10-digit mobile number.';
    }
    return null;
  }

  Future<void> _pickDob() async {
    final picked = await showDobCalendarPicker(context, _dobCtrl);
    if (picked && mounted) setState(() {});
  }

  Future<void> _handleRegister() async {
    final firstName = _firstNameCtrl.text.trim();
    final middleName = _middleNameCtrl.text.trim();
    final lastName = _lastNameCtrl.text.trim();
    final phone10 = _phoneCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final dobRaw = _dobCtrl.text.trim();

    if (firstName.isEmpty || lastName.isEmpty) {
      setState(() {
        _statusMessage = 'First Name and Last Name are required.';
        _isError = true;
      });
      return;
    }

    final phoneErr = _validatePhone10();
    if (phoneErr != null) {
      setState(() {
        _statusMessage = phoneErr;
        _isError = true;
      });
      return;
    }

    if (email.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() {
        _statusMessage = 'Please enter a valid email address.';
        _isError = true;
      });
      return;
    }

    String normalizedDob = '';
    if (dobRaw.isNotEmpty) {
      final parsedDob = parseFlexibleDate(dobRaw);
      if (parsedDob == null) {
        setState(() {
          _statusMessage =
              'Please enter a valid Date of Birth (YYYY-MM-DD or DD-MM-YYYY).';
          _isError = true;
        });
        return;
      }
      normalizedDob = formatIsoDate(parsedDob);
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isRegistering = true;
      _statusMessage = null;
      _isError = false;
    });

    // 1. Register member in backend as unverified (status: pending)
    final regResp = await SheetApiService.instance.registerMember(
      firstName: firstName,
      middleName: middleName,
      lastName: lastName,
      phone: '+91 $phone10',
      email: email,
      role: 'member',
      gender: _selectedGender,
      dob: normalizedDob,
      bloodGroup: _selectedBloodGroup ?? '',
      occupation: _occupationCtrl.text.trim(),
      qualification: _qualificationCtrl.text.trim(),
      nativePlace: _nativePlaceCtrl.text.trim(),
      city: _cityCtrl.text.trim(),
      adminCreated: false,
    );

    if (!mounted) return;
    if (regResp['status'] != 'success') {
      setState(() {
        _isRegistering = false;
        _statusMessage = regResp['message']?.toString() ??
            'Registration could not be completed. Please try again.';
        _isError = true;
      });
      return;
    }

    final remoteMemberMap = regResp['member'] is Map
        ? Map<String, dynamic>.from(regResp['member'] as Map)
        : <String, dynamic>{};

    // 2. Sync unverified member locally so Admin Approvals sees it immediately
    final newMember = await Repository.instance.registerNewMember(
      memberId: remoteMemberMap['id']?.toString(),
      firstName: firstName,
      middleName: middleName,
      lastName: lastName,
      phone: '+91 $phone10',
      email: email,
      dob: normalizedDob,
      gender: _selectedGender,
      maritalStatus: _selectedMaritalStatus ?? '',
      bloodGroup: _selectedBloodGroup ?? '',
      occupation: _occupationCtrl.text.trim(),
      qualification: _qualificationCtrl.text.trim(),
      permanentAddress: Address(
        city: _cityCtrl.text.trim(),
        district: _districtCtrl.text.trim(),
      ),
      nativeAddress: Address(
        city: _nativePlaceCtrl.text.trim(),
      ),
      verified: false,
      phoneVerified: false,
    );

    await Repository.instance.recordAuditLog(
      action: 'REGISTER_MEMBER',
      actor: '${newMember.fullName} (${newMember.id})',
      details:
          'New member registered (pending approval): ${newMember.fullName} (+91 $phone10)',
      category: 'member',
      suspicious: false,
      backendAlreadyLogs: true,
    );

    if (!mounted) return;
    setState(() => _isRegistering = false);

    // 3. Dashboard is NOT accessed; redirect with smooth fade+slide animation to Admin Contact screen
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 520),
        pageBuilder: (context, animation, secondaryAnimation) =>
            PendingVerificationScreen(
          pendingMember: newMember,
          phone10: phone10,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.0, 0.035),
                end: Offset.zero,
              ).animate(curved),
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.985, end: 1.0).animate(curved),
                child: child,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.dmSans(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        color: AppTheme.ink,
      ),
    );
  }

  Widget _buildStatusBanner(String message, bool isError) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: isError ? AppTheme.dangerLight : AppTheme.greenLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isError
              ? AppTheme.danger.withValues(alpha: 0.35)
              : AppTheme.green.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError
                ? Icons.error_outline_rounded
                : Icons.check_circle_outline_rounded,
            size: 18,
            color: isError ? AppTheme.danger : AppTheme.greenDark,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.dmSans(
                fontSize: 12,
                color: isError ? AppTheme.danger : AppTheme.greenDark,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(
        backgroundColor: AppTheme.paper,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: AppTheme.ink),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Member Registration',
          style: GoogleFonts.dmSans(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppTheme.ink,
          ),
        ),
      ),
      body: ReflectiveBlueBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: AppResponsive.pagePadding(context),
                vertical: 14,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: GlassCard(
                  padding: EdgeInsets.all(
                    AppResponsive.isCompactPhone(context) ? 16 : 22,
                  ),
                  borderRadius: 16,
                  colorSpec: AppTheme.cardSpecAt(3),
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Image.asset(
                          'assets/images/logo.webp',
                          height: 40,
                          width: 40,
                          errorBuilder: (_, _, _) => Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppTheme.greenDark,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              'SLPS',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Join SLPS Vapi',
                                style: GoogleFonts.dmSans(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.ink,
                                ),
                              ),
                              Text(
                                'Complete your profile to register with SLPS Vapi',
                                style: GoogleFonts.dmSans(
                                  fontSize: 11.5,
                                  color: AppTheme.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Divider(),
                    const SizedBox(height: 16),

                    // Name Fields
                    ResponsiveFormPair(
                      first: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel('First Name *'),
                          const SizedBox(height: 5),
                          TextField(
                            controller: _firstNameCtrl,
                            textCapitalization: TextCapitalization.words,
                            inputFormatters: const [
                              FirstLetterUpperCaseFormatter(),
                            ],
                            decoration: const InputDecoration(
                              hintText: 'e.g. Suprince',
                            ),
                          ),
                        ],
                      ),
                      second: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel('Middle Name'),
                          const SizedBox(height: 5),
                          TextField(
                            controller: _middleNameCtrl,
                            textCapitalization: TextCapitalization.words,
                            inputFormatters: const [
                              FirstLetterUpperCaseFormatter(),
                            ],
                            decoration: const InputDecoration(
                              hintText: 'Father/Husband',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    _buildLabel('Last Name / Surname *'),
                    const SizedBox(height: 5),
                    TextField(
                      controller: _lastNameCtrl,
                      textCapitalization: TextCapitalization.words,
                      inputFormatters: const [
                        FirstLetterUpperCaseFormatter(),
                      ],
                      decoration: const InputDecoration(
                        hintText: 'e.g. Kakadiya',
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 10-Digit Mobile Number
                    _buildLabel('Mobile Number (10 Digits) *'),
                    const SizedBox(height: 5),
                    TextField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(10),
                      ],
                      decoration: InputDecoration(
                        hintText: '10-digit number',
                        prefixIcon: Padding(
                          padding: const EdgeInsets.only(
                            left: 12,
                            right: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '+91',
                                style: GoogleFonts.dmSans(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.ink,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                width: 1,
                                height: 20,
                                color: AppTheme.line,
                              ),
                            ],
                          ),
                        ),
                        prefixIconConstraints: const BoxConstraints(
                          minWidth: 0,
                          minHeight: 0,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Email & DOB
                    _buildLabel('Email Address'),
                    const SizedBox(height: 5),
                    TextField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        hintText: 'name@gmail.com',
                      ),
                    ),
                    const SizedBox(height: 12),

                    _buildLabel('Date of Birth'),
                    const SizedBox(height: 5),
                    TextField(
                      controller: _dobCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: const [
                        DobInputFormatter(),
                      ],
                      decoration: InputDecoration(
                        hintText: 'DD-MM-YYYY',
                        suffixIcon: IconButton(
                          icon: const Icon(
                            Icons.calendar_today_outlined,
                            size: 18,
                          ),
                          tooltip: 'Pick Date of Birth',
                          onPressed: _pickDob,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Gender, Blood Group, Marital Status
                    ResponsiveFormPair(
                      spacing: 8,
                      first: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel('Gender'),
                          const SizedBox(height: 5),
                          DropdownButtonFormField<String>(
                            initialValue: _selectedGender,
                            isExpanded: true,
                            items: ['Male', 'Female', 'Other']
                                .map((g) => DropdownMenuItem(
                                      value: g,
                                      child: Text(g),
                                    ))
                                .toList(),
                            onChanged: (val) =>
                                setState(() => _selectedGender = val!),
                          ),
                        ],
                      ),
                      second: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel('Blood Group'),
                          const SizedBox(height: 5),
                          DropdownButtonFormField<String>(
                            initialValue: _selectedBloodGroup,
                            isExpanded: true,
                            hint: Text(
                              'Select',
                              style: GoogleFonts.dmSans(
                                fontSize: 13,
                                color: AppTheme.muted,
                              ),
                            ),
                            items: [
                              'A+',
                              'A-',
                              'B+',
                              'B-',
                              'AB+',
                              'AB-',
                              'O+',
                              'O-'
                            ]
                                .map((b) => DropdownMenuItem(
                                      value: b,
                                      child: Text(b),
                                    ))
                                .toList(),
                            onChanged: (val) =>
                                setState(() => _selectedBloodGroup = val),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    _buildLabel('Marital Status'),
                    const SizedBox(height: 5),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedMaritalStatus,
                      isExpanded: true,
                      hint: Text(
                        'Select',
                        style: GoogleFonts.dmSans(
                          fontSize: 13,
                          color: AppTheme.muted,
                        ),
                      ),
                      items: ['Single', 'Married', 'Divorced', 'Widowed']
                          .map((m) => DropdownMenuItem(
                                value: m,
                                child: Text(m),
                              ))
                          .toList(),
                      onChanged: (val) =>
                          setState(() => _selectedMaritalStatus = val),
                    ),
                    const SizedBox(height: 12),

                    ResponsiveFormPair(
                      first: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel('Occupation'),
                          const SizedBox(height: 5),
                          TextField(
                            controller: _occupationCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Business / Job',
                            ),
                          ),
                        ],
                      ),
                      second: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel('Qualification'),
                          const SizedBox(height: 5),
                          TextField(
                            controller: _qualificationCtrl,
                            decoration: const InputDecoration(
                              hintText: 'e.g. B.Com / B.Tech',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    ResponsiveFormPair(
                      first: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel('City (Current)'),
                          const SizedBox(height: 5),
                          TextField(
                            controller: _cityCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Enter city',
                            ),
                          ),
                        ],
                      ),
                      second: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel('Native Place'),
                          const SizedBox(height: 5),
                          TextField(
                            controller: _nativePlaceCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Enter native place',
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (_statusMessage != null) ...[
                      const SizedBox(height: 14),
                      _buildStatusBanner(_statusMessage!, _isError),
                    ],

                    const SizedBox(height: 18),
                    SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: _isRegistering ? null : _handleRegister,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.greenDark,
                          foregroundColor: AppTheme.onPrimary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: _isRegistering
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                'Register',
                                style: GoogleFonts.dmSans(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Center(
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(
                          'Already have an account? Back to Login',
                          style: GoogleFonts.dmSans(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.greenDark,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}