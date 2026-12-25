import 'package:flutter/material.dart';
import '../../common.dart' show translate;
import 'center_config_dialog.dart';
import 'center_label.dart';
import 'device_center.dart';

class CenterLoginFields extends StatefulWidget {
  const CenterLoginFields({
    super.key,
    required this.username,
    required this.password,
    required this.userFocus,
    required this.usernameError,
    required this.passwordError,
    required this.busy,
    required this.onLogin,
  });
  final TextEditingController username;
  final TextEditingController password;
  final FocusNode userFocus;
  final String? usernameError;
  final String? passwordError;
  final bool busy;
  final VoidCallback? onLogin;

  @override
  State<CenterLoginFields> createState() => _CenterLoginFieldsState();
}

class _CenterLoginFieldsState extends State<CenterLoginFields> {
  final _passwordFocus = FocusNode();

  @override
  void dispose() {
    _passwordFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = TextStyle(
        fontSize: 13,
        height: 1.35,
        color: context.tone(0xffbacbd8, 0xff455e70));
    const input = TextStyle(fontSize: 14, height: 1.4);
    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(translate('Username'), style: label),
          const SizedBox(height: 7),
          TextField(
              controller: widget.username,
              focusNode: widget.userFocus,
              enabled: !widget.busy,
              style: input,
              autocorrect: false,
              enableSuggestions: false,
              decoration: _decoration(
                  context,
                  centerLabel('输入用户名', translate('Username')),
                  widget.usernameError),
              textInputAction: TextInputAction.next,
              onEditingComplete: _passwordFocus.requestFocus),
          const SizedBox(height: 16),
          Text(translate('Password'), style: label),
          const SizedBox(height: 7),
          CenterPasswordField(
              password: widget.password,
              focusNode: _passwordFocus,
              busy: widget.busy,
              passwordError: widget.passwordError,
              onLogin: widget.onLogin),
          const SizedBox(height: 23),
          SizedBox(
              height: 43,
              child: ElevatedButton(
                  onPressed: widget.onLogin,
                  child: widget.busy
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(translate('Login'),
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w600))))
        ]);
  }
}

InputDecoration _decoration(BuildContext context, String hint, String? error,
        {Widget? suffix}) =>
    InputDecoration(
        isDense: true,
        hintText: hint,
        errorText: error,
        errorMaxLines: 4,
        hintStyle: TextStyle(
            color: context.tone(0xff8ca0b1, 0xff738897), fontSize: 14),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        suffixIconConstraints:
            const BoxConstraints.tightFor(width: 44, height: 44),
        suffixIcon: suffix);

class CenterPasswordField extends StatefulWidget {
  const CenterPasswordField(
      {super.key,
      required this.password,
      this.focusNode,
      this.autofocus = false,
      this.busy = false,
      this.passwordError,
      this.hint,
      this.maxLength,
      this.onChanged,
      this.textInputAction = TextInputAction.done,
      required this.onLogin});
  final TextEditingController password;
  final FocusNode? focusNode;
  final bool autofocus, busy;
  final String? passwordError;
  final String? hint;
  final int? maxLength;
  final ValueChanged<String>? onChanged;
  final TextInputAction textInputAction;
  final VoidCallback? onLogin;

  @override
  State<CenterPasswordField> createState() => _CenterPasswordFieldState();
}

class _CenterPasswordFieldState extends State<CenterPasswordField> {
  bool _obscure = true;
  @override
  Widget build(BuildContext context) => TextField(
      controller: widget.password,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      enabled: !widget.busy,
      style: const TextStyle(fontSize: 14, height: 1.4),
      obscureText: _obscure,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      keyboardType: TextInputType.visiblePassword,
      textInputAction: widget.textInputAction,
      maxLength: widget.maxLength,
      onChanged: widget.onChanged,
      onSubmitted: (_) => widget.onLogin?.call(),
      decoration: _decoration(
              context,
              widget.hint ?? translate('Enter your password'),
              widget.passwordError,
              suffix: IconButton(
                  tooltip: _obscure
                      ? centerLabel('显示密码', 'Show password')
                      : centerLabel('隐藏密码', 'Hide password'),
                  onPressed: widget.busy
                      ? null
                      : () => setState(() => _obscure = !_obscure),
                  icon: (_obscure ? CenterGlyph.eye : CenterGlyph.hide)
                      .icon(size: 19, color: context.subtle)))
          .copyWith(counterText: ''));
}

class CenterSessionPasswordDialog extends StatelessWidget {
  const CenterSessionPasswordDialog(
      {super.key,
      required this.password,
      required this.remember,
      required this.onRemember,
      required this.onCancel,
      required this.onSubmit});

  final TextEditingController password;
  final bool remember;
  final ValueChanged<bool> onRemember;
  final VoidCallback onCancel, onSubmit;

  @override
  Widget build(BuildContext context) => CenterConfigDialog(
        title: centerLabel('连接验证', translate('Password Required')),
        icon: CenterGlyph.lock,
        closeLabel: translate('Cancel'),
        onClose: onCancel,
        width: 386,
        reserveTitleBar: false,
        showFooter: false,
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                  centerLabel(
                      '远程设备密码', translate('verify_rustdesk_password_tip')),
                  style: TextStyle(fontSize: 13, color: context.subtle)),
              const SizedBox(height: 7),
              CenterPasswordField(
                  password: password, autofocus: true, onLogin: onSubmit),
              const SizedBox(height: 8),
              Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () => onRemember(!remember),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Checkbox(
                            value: remember,
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            onChanged: (v) => onRemember(v ?? false)),
                        Text(translate('Remember password'),
                            style: const TextStyle(fontSize: 13)),
                        const SizedBox(width: 6),
                      ]))),
              const SizedBox(height: 15),
              SizedBox(
                  height: 43,
                  child: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: password,
                      builder: (_, value, __) => ElevatedButton(
                          onPressed:
                              value.text.trim().isEmpty ? null : onSubmit,
                          child: Text(translate('Connect'))))),
            ]),
      );
}
