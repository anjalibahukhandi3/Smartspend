import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import '../../providers/user_provider.dart';
import '../motion/haptics.dart';
import '../theme/app_colors.dart';
import '../theme/text_styles.dart';

/// Security & Privacy dialog — toggles biometric authentication and the
/// 4-digit app-lock PIN. When either is enabled the main shell gates the
/// app behind [AppLockScreen] on launch.
void showSecurityDialog(BuildContext context, UserProvider userProvider) {
  Haptics.selection();
  var checkingBiometrics = false;
  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final u = userProvider.user;
        return AlertDialog(
          backgroundColor: AppColorsOf.card(ctx),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.mint.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.security_rounded,
                  color: AppColors.mint,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Text('Security & Privacy', style: TextStyles.h3(ctx)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Biometric Authentication',
                  style: TextStyles.body(ctx, weight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Fingerprint / face unlock with app PIN fallback',
                  style: TextStyles.caption(ctx),
                ),
                value: u.biometricsEnabled,
                activeThumbColor: AppColors.mint,
                onChanged: checkingBiometrics
                    ? null
                    : (val) async {
                        Haptics.selection();
                        if (val) {
                          if (kIsWeb) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Biometrics are available in the Android and iOS app.',
                                ),
                              ),
                            );
                            return;
                          }
                          setDialogState(() => checkingBiometrics = true);
                          var enrolled = false;
                          try {
                            enrolled =
                                (await LocalAuthentication()
                                        .getAvailableBiometrics())
                                    .isNotEmpty;
                          } catch (_) {
                            enrolled = false;
                          }
                          if (!ctx.mounted) return;
                          setDialogState(() => checkingBiometrics = false);
                          if (!enrolled) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Set up fingerprint or face unlock in your phone settings first.',
                                ),
                              ),
                            );
                            return;
                          }
                        }
                        userProvider.toggleBiometrics(val);
                        setDialogState(() {});
                      },
              ),
              const Divider(),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'App Lock PIN',
                  style: TextStyles.body(ctx, weight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Require your 4-digit PIN to open the app',
                  style: TextStyles.caption(ctx),
                ),
                value: u.appLockEnabled,
                activeThumbColor: AppColors.primaryIndigo,
                onChanged: (val) {
                  Haptics.selection();
                  if (!val) {
                    userProvider.toggleAppLock(false);
                    setDialogState(() {});
                    return;
                  }
                  final pinController = TextEditingController();
                  showDialog<String>(
                    context: ctx,
                    builder: (pinCtx) => AlertDialog(
                      title: const Text('Set app lock PIN'),
                      content: TextField(
                        controller: pinController,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        maxLength: 4,
                        obscureText: true,
                        decoration: const InputDecoration(labelText: '4-digit PIN'),
                      ),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(pinCtx), child: const Text('Cancel')),
                        FilledButton(
                          onPressed: () => Navigator.pop(pinCtx, pinController.text),
                          child: const Text('Enable'),
                        ),
                      ],
                    ),
                  ).then((pin) {
                    if (!ctx.mounted) return;
                    pinController.dispose();
                    if (pin == null) return;
                    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter exactly four digits.')));
                      return;
                    }
                    userProvider.setAppLockPin(pin);
                    userProvider.toggleAppLock(true);
                    setDialogState(() {});
                  });
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Done'),
            ),
          ],
        );
      },
    ),
  );
}
