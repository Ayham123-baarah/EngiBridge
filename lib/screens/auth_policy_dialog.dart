import 'package:flutter/material.dart';
import '../l10n/engi_localization.dart';

/// Project-level draft, to be reviewed by the operator before public launch.
Future<void> showAuthPolicy(BuildContext context, {required bool privacy}) => showDialog<void>(
  context: context, builder: (ctx) => AlertDialog(
    title: EngiText(privacy ? 'Privacy Policy' : 'Terms of Use'),
    content: SizedBox(width: 480, child: SingleChildScrollView(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min,
      children: [
        const EngiText('EngiBridge — Graduation project'),
        const SizedBox(height: 12),
        for (final paragraph in privacy ? const [
          'We use your account email, username and profile information to provide accounts and communication.',
          'Listings, projects, posts, messages and order records are stored to provide platform features. Public content and profile details may be visible to other members.',
          'Only share information you intend others to see. Use account settings to manage your profile, contact visibility and password.',
          'Administrators may review reported content and account activity for safety and moderation. Do not upload sensitive personal information.',
          'This is a project privacy notice. Public deployment requires review of the operator, contact details and data retention policy.',
        ] : const [
          'EngiBridge is an educational engineering platform for sharing projects, components and knowledge.',
          'Use accurate descriptions, respect other members and only upload content you have permission to share.',
          'Purchases between members are arranged directly and paid at pickup. EngiBridge does not process online payments or guarantee a transaction.',
          'Do not post unlawful, abusive, misleading or unsafe content. Report issues through the platform; moderators may restrict content or accounts.',
          'These project terms require operator review before public deployment.',
        ]) ...[EngiText(paragraph), const SizedBox(height: 10)],
      ],
    ))),
    actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const EngiText('Close'))],
  ),
);
