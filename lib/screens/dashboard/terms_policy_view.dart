import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/app_version_service.dart';
import '../../services/sheet_api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/responsive.dart';
import '../../widgets/glass_card.dart';

class TermsPolicyView extends StatefulWidget {
  const TermsPolicyView({super.key});

  @override
  State<TermsPolicyView> createState() => _TermsPolicyViewState();
}

class _TermsPolicyViewState extends State<TermsPolicyView> {
  int _selectedSection = 0; // 0 = All, 1 = Terms of Use, 2 = Privacy Policy
  Map<String, dynamic>? _remoteTerms;

  @override
  void initState() {
    super.initState();
    _loadRemoteTerms();
  }

  Future<void> _loadRemoteTerms() async {
    final remote = await SheetApiService.instance.getTermsPolicy();
    if (mounted && remote != null) {
      setState(() => _remoteTerms = remote);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = AppResponsive.pagePadding(context);
    return Column(
      children: [
        // Filter chips (All / Terms of Use / Privacy Policy)
        Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: pad, vertical: 10),
          decoration: BoxDecoration(
            color: AppTheme.surfaceWhite.withValues(
              alpha: AppTheme.isDark ? 0.88 : 0.78,
            ),
            border: Border(bottom: BorderSide(color: AppTheme.line)),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip('All', 0),
                const SizedBox(width: 8),
                _buildFilterChip('Terms of Use', 1),
                const SizedBox(width: 8),
                _buildFilterChip('Privacy Policy', 2),
              ],
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              pad,
              pad,
              pad,
              AppResponsive.scrollBottomPadding(context, extra: 20),
            ),
            child: ResponsiveContentFrame(
              maxWidth: 820,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeaderCard(),
                  const SizedBox(height: 16),
                  if (_selectedSection == 0 || _selectedSection == 1) ...[
                    _buildDocumentBanner(
                      (_remoteTerms?['termsTitle']?.toString().trim().isNotEmpty == true)
                          ? _remoteTerms!['termsTitle'].toString()
                          : 'Terms of Use',
                    ),
                    const SizedBox(height: 10),
                    if (_remoteTerms?['termsBody']?.toString().trim().isNotEmpty == true)
                      _buildPolicySectionCard(
                        _PolicySection(
                          title: _remoteTerms!['termsTitle']?.toString() ?? 'Terms of Use',
                          blocks: [
                            _PolicyBlock.text(_remoteTerms!['termsBody'].toString()),
                          ],
                        ),
                      )
                    else
                      ..._termsSections.map(_buildPolicySectionCard),
                    if (_selectedSection == 0) const SizedBox(height: 12),
                  ],
                  if (_selectedSection == 0 || _selectedSection == 2) ...[
                    _buildDocumentBanner(
                      (_remoteTerms?['privacyTitle']?.toString().trim().isNotEmpty == true)
                          ? _remoteTerms!['privacyTitle'].toString()
                          : 'Privacy Policy',
                    ),
                    const SizedBox(height: 10),
                    if (_remoteTerms?['privacyBody']?.toString().trim().isNotEmpty == true)
                      _buildPolicySectionCard(
                        _PolicySection(
                          title: _remoteTerms!['privacyTitle']?.toString() ?? 'Privacy Policy',
                          blocks: [
                            _PolicyBlock.text(_remoteTerms!['privacyBody'].toString()),
                          ],
                        ),
                      )
                    else
                      ..._privacySections.map(_buildPolicySectionCard),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String label, int index) {
    final isSelected = _selectedSection == index;
    return ChoiceChip(
      showCheckmark: false,
      label: Text(label),
      labelStyle: GoogleFonts.dmSans(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        color: isSelected ? Colors.white : AppTheme.ink,
      ),
      selected: isSelected,
      selectedColor: AppTheme.greenDark,
      backgroundColor: AppTheme.surfaceAlt,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(
          color: isSelected ? AppTheme.greenDark : AppTheme.line,
        ),
      ),
      onSelected: (_) => setState(() => _selectedSection = index),
    );
  }

  Widget _buildHeaderCard() {
    return GlassCard(
      padding: const EdgeInsets.all(18),
      borderRadius: 12,
      colorSpec: AppTheme.cardSpecAt(0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Terms of Use and Privacy Policy',
            style: GoogleFonts.dmSans(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 10),
          _buildMetaRow('App', 'SLPSVapi'),
          _buildMetaRow('Version', 'SLPSVapi • ${AppVersionService.currentVersionTag}'),
          _buildMetaRow('Publisher', 'Saurashtra Leuva Patel Samaj Vapi'),
          _buildMetaRow('Effective date', 'December 2, 2026'),
          _buildMetaRow(
            'Last updated',
            (_remoteTerms?['lastUpdated']?.toString().trim().isNotEmpty == true)
                ? _remoteTerms!['lastUpdated'].toString()
                : 'December 24, 2026',
          ),
          _buildMetaRow('Email', 'slpsvapi2268@gmail.com'),
          _buildMetaRow(
            'Phone',
            (_remoteTerms?['contactInfo']?.toString().trim().isNotEmpty == true)
                ? _remoteTerms!['contactInfo'].toString()
                : '+91 6356555500, +91 9408191506',
          ),
          _buildMetaRow('Address', 'Saurashtra Leuva Patel Samaj, Gunjan, Vapi'),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 10),
          Text(
            'This document contains the Terms of Use and Privacy Policy for the SLPSVapi mobile application. By downloading, installing, accessing, or using the app, you agree to these terms. If you do not agree, do not use the app.',
            style: GoogleFonts.dmSans(
              fontSize: 12.5,
              color: AppTheme.ink,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetaRow(String label, String value) {
    final labelWidth = AppResponsive.isCompactPhone(context) ? 88.0 : 105.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(
              '$label:',
              style: GoogleFonts.dmSans(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppTheme.muted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.dmSans(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDocumentBanner(String title) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.greenLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.line),
      ),
      child: Text(
        title,
        style: GoogleFonts.dmSans(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: AppTheme.greenDark,
        ),
      ),
    );
  }

  Widget _buildPolicySectionCard(_PolicySection section) {
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      borderRadius: 12,
      colorSpec: AppTheme.cardSpecAt(section.title.hashCode.abs()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            section.title,
            style: GoogleFonts.dmSans(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 8),
          ...section.blocks.map((block) {
            if (block.bullets != null) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: block.bullets!.map((b) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '•  ',
                            style: GoogleFonts.dmSans(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.greenDark,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              b,
                              style: GoogleFonts.dmSans(
                                fontSize: 12.5,
                                color: AppTheme.ink,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              );
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                block.paragraph!,
                style: GoogleFonts.dmSans(
                  fontSize: 12.5,
                  color: AppTheme.muted,
                  height: 1.5,
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  static const List<_PolicySection> _termsSections = [
    _PolicySection(
      title: '1. Purpose of the App',
      blocks: [
        _PolicyBlock.text(
          'SLPSVapi is a community management application that may provide features for:',
        ),
        _PolicyBlock.bullets([
          'Member registration and profiles',
          'Member, family, committee, trustee, and business records',
          'Job and matrimonial registrations',
          'Announcements and event information',
          'Gallery and notifications',
          'QR-code generation and scanning',
          'Communication through supported device features',
        ]),
        _PolicyBlock.text(
          'Availability of features can vary based on membership status and account permissions.',
        ),
      ],
    ),
    _PolicySection(
      title: '2. Eligibility',
      blocks: [
        _PolicyBlock.text(
          'You must be legally able to enter into a binding agreement and comply with applicable local laws. If you are under the age of legal majority, you may use the app only with the permission and involvement of a parent or legal guardian.',
        ),
      ],
    ),
    _PolicySection(
      title: '3. Account and Verification',
      blocks: [
        _PolicyBlock.text(
          'You may need to authenticate through a mobile number or OTP before accessing certain features.',
        ),
        _PolicyBlock.text('You agree to:'),
        _PolicyBlock.bullets([
          'Provide accurate and current information',
          'Keep access codes and devices under your control',
          'Notify the publisher if you believe your account or device access has been compromised',
          'Accept that membership, profile, or feature access may require approval',
        ]),
        _PolicyBlock.text(
          'The publisher may suspend or revoke access where required for security, misuse prevention, legal compliance, or community administration.',
        ),
      ],
    ),
    _PolicySection(
      title: '4. Permitted Use',
      blocks: [
        _PolicyBlock.text(
          'You may use the app only for lawful and legitimate community-management purposes.',
        ),
        _PolicyBlock.text('You must not:'),
        _PolicyBlock.bullets([
          'Submit false, misleading, offensive, abusive, or infringing information',
          'Upload content that you do not have the right to use or share',
          'Attempt to gain unauthorized access to accounts, records, systems, or services',
          'Interfere with, reverse engineer, disable, or overload the app or its infrastructure',
          'Use automated tools or malicious code to access or extract data',
          'Use app data to harass, discriminate against, track, or exploit another person',
          'Use the app to violate any applicable law or third-party right',
        ]),
      ],
    ),
    _PolicySection(
      title: '5. Profile and Directory Information',
      blocks: [
        _PolicyBlock.text(
          'Profiles may include personal or sensitive community information. You may view or submit information only if you have a lawful and relevant purpose.',
        ),
        _PolicyBlock.text(
          'Do not publish or share member information outside the app without the affected person\'s consent. The publisher does not guarantee that every person who can access the app will use information responsibly; users must follow these terms and applicable privacy laws.',
        ),
      ],
    ),
    _PolicySection(
      title: '6. User Content',
      blocks: [
        _PolicyBlock.text(
          'You retain rights you own in content that you submit, such as text and photographs. You grant the publisher the limited rights needed to store, process, display, transmit, and manage that content for the app\'s functions and administration.',
        ),
        _PolicyBlock.text(
          'You are responsible for the content you submit and for obtaining any permissions required from the person shown or described in it.',
        ),
      ],
    ),
    _PolicySection(
      title: '7. QR Codes and Communications',
      blocks: [
        _PolicyBlock.text(
          'QR codes may contain or enable access to information used for identification or service purposes. Do not alter or share QR codes unless authorized.',
        ),
        _PolicyBlock.text(
          'Where the app opens WhatsApp, email, telephone, web links, or another external service, that service is governed by its own terms and privacy policy. The app\'s opening of an external app does not transfer responsibility for that app\'s actions to the publisher.',
        ),
      ],
    ),
    _PolicySection(
      title: '8. Fees and Payments',
      blocks: [
        _PolicyBlock.text(
          'No payment feature is described or guaranteed by this document. If a paid feature is added, the applicable price, billing terms, refund conditions, and provider will be presented before purchase or payment.',
        ),
      ],
    ),
    _PolicySection(
      title: '9. Intellectual Property',
      blocks: [
        _PolicyBlock.text(
          'The app, its branding, source code, interfaces, and documentation are owned or licensed by the publisher. These rights are protected by intellectual-property laws. No ownership rights are transferred through use of the app.',
        ),
      ],
    ),
    _PolicySection(
      title: '10. Availability and Changes',
      blocks: [
        _PolicyBlock.text(
          'The app is provided on an "as is" and "as available" basis. Features may be changed, suspended, or discontinued. The publisher does not guarantee uninterrupted operation, uninterrupted data availability, or freedom from errors.',
        ),
        _PolicyBlock.text(
          'To the maximum extent permitted by law, the publisher disclaims warranties of merchantability, fitness for a particular purpose, and non-infringement.',
        ),
      ],
    ),
    _PolicySection(
      title: '11. Limitation of Liability',
      blocks: [
        _PolicyBlock.text(
          'To the maximum extent permitted by applicable law, the publisher and its operators will not be liable for indirect, incidental, special, consequential, or punitive damages; loss of data or profits; or unauthorized access, except to the extent liability cannot legally be excluded.',
        ),
        _PolicyBlock.text(
          'Nothing in these terms excludes liability that cannot validly be excluded under applicable law.',
        ),
      ],
    ),
    _PolicySection(
      title: '12. Suspension and Termination',
      blocks: [
        _PolicyBlock.text(
          'The publisher may restrict or terminate access if you violate these terms, misuse the app, present unlawful or harmful information, or where needed to protect users or comply with legal obligations.',
        ),
        _PolicyBlock.text(
          'You may stop using the app and request deletion of eligible account information through the contact address below.',
        ),
      ],
    ),
    _PolicySection(
      title: '13. Governing Law',
      blocks: [
        _PolicyBlock.text(
          'These terms are governed by the laws of India, without regard to conflict-of-law principles, except where mandatory local law provides otherwise.',
        ),
      ],
    ),
    _PolicySection(
      title: '14. Changes to These Terms',
      blocks: [
        _PolicyBlock.text(
          'The publisher may update these terms. The last-updated date above will change, and continued use after an update constitutes acceptance of the revised terms where permitted by law.',
        ),
      ],
    ),
  ];

  static const List<_PolicySection> _privacySections = [
    _PolicySection(
      title: '1. Scope',
      blocks: [
        _PolicyBlock.text(
          'This Privacy Policy explains how SLPSVapi and Saurashtra Leuva Patel Samaj Vapi handle information collected through the app.',
        ),
        _PolicyBlock.text(
          'It does not replace the privacy notices of Airtable, Firebase, Google, Apple, WhatsApp, mobile carriers, or any other third-party service that is used by or linked from the app.',
        ),
      ],
    ),
    _PolicySection(
      title: '2. Information the App May Collect',
      blocks: [
        _PolicyBlock.text(
          'Depending on the features and permissions you use, the app may collect or process:',
        ),
        _PolicyBlock.bullets([
          'Mobile number and OTP verification information',
          'Name and profile photograph',
          'Email address',
          'Birth date, gender, marital status, blood group, and family relationships',
          'Present and native addresses',
          'City, district, state, and PIN code',
          'Occupation, qualification, designation, category, and work details',
          'Job and matrimonial registration information',
          'Business details',
          'Family, committee, trustee, and member information',
          'Membership status and approval data',
          'Announcements, gallery content, notes, and uploaded documents or images',
          'QR-code identifiers and scanned or generated record identifiers',
          'Device notification tokens',
          'Device, app, network, and diagnostic information',
          'Crash reports and usage data',
        ]),
      ],
    ),
    _PolicySection(
      title: '3. How Information Is Used',
      blocks: [
        _PolicyBlock.text('Information may be used to:'),
        _PolicyBlock.bullets([
          'Create and maintain member and community records',
          'Authenticate users and verify mobile numbers',
          'Approve profiles and control feature access',
          'Provide event, gallery, announcement, and notification features',
          'Generate and scan QR codes',
          'Manage businesses, family members, committees, trustees, jobs, and matrimonial records',
          'Contact members through supported communication features',
          'Diagnose crashes and improve stability',
          'Prevent fraud, misuse, unauthorized access, and abuse',
          'Meet legal or administrative obligations',
        ]),
        _PolicyBlock.text(
          'The app does not need to collect every category for every user. Collection depends on the service or profile you use and the permissions you grant.',
        ),
      ],
    ),
    _PolicySection(
      title: '4. Permissions',
      blocks: [
        _PolicyBlock.text('The app may request:'),
        _PolicyBlock.bullets([
          'Camera: to take a profile or content photograph',
          'Photos and storage: to select or store images',
          'Notifications: to deliver announcements and other app updates',
          'Internet and network access: to synchronize records and use app services',
          'External-app access: to open WhatsApp, email, telephone, web links, or maps',
        ]),
        _PolicyBlock.text(
          'Permissions are used for app features and can be changed in device settings. Denying a permission may disable the related feature.',
        ),
      ],
    ),
    _PolicySection(
      title: '5. Backend and Third-Party Services',
      blocks: [
        _PolicyBlock.text(
          'The app uses Airtable as an application API backend and Firebase for app initialization and push notifications. The app source also includes Firebase Crashlytics and messaging integrations.',
        ),
        _PolicyBlock.text(
          'The app may transmit information to these service providers for authentication, storage, messaging, diagnostics, hosting, or analytics. Their processing is governed by their own terms and privacy policies.',
        ),
        _PolicyBlock.text(
          'The app may contain links or integrations that launch third-party applications or websites. Any information submitted through those services is subject to those services\' policies.',
        ),
      ],
    ),
    _PolicySection(
      title: '6. Legal Bases',
      blocks: [
        _PolicyBlock.text(
          'Where applicable law requires a legal basis, the publisher may process information based on one or more of the following:',
        ),
        _PolicyBlock.bullets([
          'Your consent',
          'Performance of a request or service',
          'Legitimate community, security, administration, and app-improvement interests',
          'Compliance with legal obligations',
        ]),
        _PolicyBlock.text(
          'You may withdraw optional consent where applicable, but some features may stop working.',
        ),
      ],
    ),
    _PolicySection(
      title: '7. Sharing and Disclosure',
      blocks: [
        _PolicyBlock.text('The app may share information:'),
        _PolicyBlock.bullets([
          'With members or administrators who are authorized to use a relevant app feature',
          'With Airtable, Firebase, and other infrastructure or communication providers',
          'When required to comply with law, regulation, legal process, or lawful request',
          'To protect users, systems, records, rights, property, or safety',
          'In connection with a merger, acquisition, financing, restructuring, or transfer of the service, where lawful',
        ]),
        _PolicyBlock.text(
          'The app does not intentionally sell personal information. Where "sale," "sharing," or "targeted advertising" has a legal meaning in your jurisdiction, the publisher will apply the required rights and disclosures.',
        ),
      ],
    ),
    _PolicySection(
      title: '8. Data Retention',
      blocks: [
        _PolicyBlock.text(
          'The publisher retains information for as long as needed to provide the app, maintain approved records, meet legal duties, resolve disputes, and enforce agreements.',
        ),
        _PolicyBlock.text(
          'Retention periods depend on the record type and administrative requirements. For example, cancelled or deleted profiles may remain in backup or audit systems for a limited period where required.',
        ),
      ],
    ),
    _PolicySection(
      title: '9. Security',
      blocks: [
        _PolicyBlock.text(
          'The publisher uses reasonable administrative and technical safeguards appropriate to the app\'s services. No system can guarantee absolute security, and users should protect their devices and OTP credentials.',
        ),
        _PolicyBlock.text(
          'The app should not be used to send passwords, financial credentials, or highly sensitive information unless the applicable feature explicitly supports it and a user has independently assessed the risk.',
        ),
      ],
    ),
    _PolicySection(
      title: '10. Your Choices and Rights',
      blocks: [
        _PolicyBlock.text('Subject to applicable law, you may:'),
        _PolicyBlock.bullets([
          'Access or correct your profile',
          'Request deletion of eligible personal information',
          'Request an explanation of processing',
          'Withdraw optional consent',
          'Opt out of notifications through device settings',
          'Request a copy of information where legally required',
        ]),
        _PolicyBlock.text(
          'Where required by law, you may also have rights to restrict or object to certain processing or to appeal a privacy decision.',
        ),
        _PolicyBlock.text(
          'Requests can be sent to slpsvapi2268@gmail.com. We may need to verify identity and may refuse or limit a request where permitted by law.',
        ),
      ],
    ),
    _PolicySection(
      title: '11. Children',
      blocks: [
        _PolicyBlock.text(
          'The app is not intended to knowingly collect personal information from a child outside the age permitted under applicable law or without the involvement of a parent or legal guardian. If you believe a child has submitted information improperly, contact slpsvapi2268@gmail.com.',
        ),
      ],
    ),
    _PolicySection(
      title: '12. International Processing',
      blocks: [
        _PolicyBlock.text(
          'Data may be processed or stored outside your country or region. By using the app, you understand that information may be transferred to locations with different data-protection laws, subject to applicable safeguards.',
        ),
      ],
    ),
    _PolicySection(
      title: '13. Changes to This Policy',
      blocks: [
        _PolicyBlock.text(
          'The publisher may update this Privacy Policy. Material changes should be communicated through the app or another reasonable method where required. The current version is the one with the latest updated date above.',
        ),
      ],
    ),
    _PolicySection(
      title: '14. Contact',
      blocks: [
        _PolicyBlock.text(
          'For questions, privacy requests, account removal, or reporting a concern, contact:',
        ),
        _PolicyBlock.bullets([
          'Organization: Saurashtra Leuva Patel Samaj Vapi',
          'Email: slpsvapi2268@gmail.com',
          'Phone: +91 6356555500, +91 9408191506',
          'Address: Saurashtra Leuva Patel Samaj, Gunjan, Vapi',
        ]),
      ],
    ),
  ];
}

class _PolicySection {
  final String title;
  final List<_PolicyBlock> blocks;

  const _PolicySection({required this.title, required this.blocks});
}

class _PolicyBlock {
  final String? paragraph;
  final List<String>? bullets;

  const _PolicyBlock.text(this.paragraph) : bullets = null;
  const _PolicyBlock.bullets(this.bullets) : paragraph = null;
}
