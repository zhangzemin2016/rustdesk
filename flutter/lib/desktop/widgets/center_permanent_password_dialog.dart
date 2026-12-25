import 'package:flutter/material.dart';
import 'package:get/get.dart' show RxString;
import '../../common.dart' show translate;
import '../../common/widgets/custom_password.dart';
import 'center_config_dialog.dart';
import 'center_label.dart';
import 'center_login_fields.dart';
import 'device_center.dart';

class CenterPermanentPasswordDialog extends StatelessWidget {
  const CenterPermanentPasswordDialog({
    super.key,
    required this.password,
    required this.confirmation,
    required this.confirmationFocus,
    required this.passwordError,
    required this.confirmationError,
    required this.statusTip,
    required this.maxLength,
    required this.rules,
    required this.value,
    required this.onPasswordChanged,
    required this.onConfirmationChanged,
    required this.onRemove,
    required this.onSave,
    required this.onClose,
  });

  final TextEditingController password, confirmation;
  final FocusNode confirmationFocus;
  final String passwordError, confirmationError, statusTip;
  final int maxLength;
  final List<ValidationRule> rules;
  final RxString value;
  final ValueChanged<String> onPasswordChanged, onConfirmationChanged;
  final VoidCallback? onRemove, onSave;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    const label =
        TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.45);
    return CenterConfigDialog(
      title: translate('Set permanent password'),
      icon: CenterGlyph.lock,
      closeLabel: translate('Cancel'),
      saveLabel: translate('Save'),
      onClose: onClose,
      onSave: () => onSave?.call(),
      saveEnabled: onSave != null,
      actions: [
        if (onRemove != null)
          Flexible(
              child: TextButton(
                  style: TextButton.styleFrom(
                      minimumSize: const Size(0, 39),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      foregroundColor: context.tone(0xffff999f, 0xffb73540)),
                  onPressed: onRemove,
                  child: Text(centerLabel('删除密码', translate('Remove'))))),
      ],
      child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (statusTip.isNotEmpty) ...[
              Row(children: [
                CenterGlyph.info.icon(size: 16, color: context.subtle),
                const SizedBox(width: 7),
                Expanded(
                    child: Text(statusTip,
                        style: TextStyle(fontSize: 13, color: context.subtle)))
              ]),
              const SizedBox(height: 14),
            ],
            Row(children: [
              Expanded(
                  child: Text(centerLabel('新密码', translate('Password')),
                      style: label)),
              if (value.value.isNotEmpty)
                Flexible(
                    child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: PasswordStrengthIndicator(
                                password: value, compact: true))))
            ]),
            const SizedBox(height: 7),
            CenterPasswordField(
                password: password,
                autofocus: true,
                maxLength: maxLength,
                hint: centerLabel('请输入新密码', translate('Enter your password')),
                passwordError: passwordError.isEmpty ? null : passwordError,
                textInputAction: TextInputAction.next,
                onChanged: onPasswordChanged,
                onLogin: confirmationFocus.requestFocus),
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [for (final rule in rules) _requirement(context, rule)],
            ),
            const SizedBox(height: 20),
            Text(centerLabel('确认密码', translate('Confirmation')), style: label),
            const SizedBox(height: 7),
            CenterPasswordField(
                password: confirmation,
                focusNode: confirmationFocus,
                maxLength: maxLength,
                hint: centerLabel('请再次输入新密码', translate('Confirmation')),
                passwordError:
                    confirmationError.isEmpty ? null : confirmationError,
                onChanged: onConfirmationChanged,
                onLogin: onSave),
          ]),
    );
  }

  Widget _requirement(BuildContext context, ValidationRule rule) {
    final met = rule.validate(value.value);
    final ink = met ? context.selectedInk : context.subtle;
    final text = rule is MinCharactersValidationRule
        ? centerLabel('至少 ${rule.minimum} 位', rule.name)
        : rule.name;
    return Semantics(
        checked: met,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(met ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
              size: 14,
              color: met ? ink : context.tone(0xff788e9f, 0xff92a6b5)),
          const SizedBox(width: 5),
          Flexible(
              child: Text(text,
                  style: TextStyle(fontSize: 12, height: 1.5, color: ink))),
        ]));
  }
}
