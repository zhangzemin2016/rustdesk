import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/widgets/api_server_warning.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:get/get.dart';
import 'center_config_dialog.dart';
import 'center_label.dart';
import 'device_center.dart';

Future<String> saveProxyConfig(
    String proxy, String username, String password) async {
  if (proxy.isNotEmpty) {
    final domainPort = proxy.contains('://') ? proxy.split('://')[1] : proxy;
    final error = translate(await bind.mainTestIfValidServer(
        server: domainPort, testWithProxy: false));
    if (error.isNotEmpty) return error;
  }
  await bind.mainSetSocks(proxy: proxy, username: username, password: password);
  return '';
}

class CenterNetworkDialog extends StatefulWidget {
  const CenterNetworkDialog.servers(ServerConfig config,
      {required this.onClose, super.key})
      : servers = config,
        proxy = null;
  const CenterNetworkDialog.proxy(List<String> socks,
      {required this.onClose, super.key})
      : proxy = socks,
        servers = null;
  final ServerConfig? servers;
  final List<String>? proxy;
  final ValueChanged<bool> onClose;

  @override
  State<CenterNetworkDialog> createState() => _CenterNetworkDialogState();
}

class _CenterNetworkDialogState extends State<CenterNetworkDialog> {
  final _id = TextEditingController();
  final _relay = TextEditingController();
  final _api = TextEditingController();
  final _key = TextEditingController();
  final _proxy = TextEditingController();
  final _user = TextEditingController();
  final _password = TextEditingController();
  final _errors = [''.obs, ''.obs, ''.obs];
  bool _busy = false;
  bool _hidden = true;
  bool get _serverMode => widget.servers != null;
  late final _fixed = !_serverMode && isOptionFixed('proxy-url');

  @override
  void initState() {
    super.initState();
    if (_serverMode) {
      _fillServer(widget.servers!);
    } else if (widget.proxy!.length == 3) {
      _proxy.text = widget.proxy![0];
      _user.text = widget.proxy![1];
      _password.text = widget.proxy![2];
    }
  }

  void _fillServer(ServerConfig values) {
    _id.text = values.idServer;
    _relay.text = values.relayServer;
    _api.text = values.apiServer;
    _key.text = values.key;
    for (final error in _errors) {
      error.value = '';
    }
  }

  ServerConfig get _values => ServerConfig(
      idServer: _id.text,
      relayServer: _relay.text,
      apiServer: _api.text,
      key: _key.text);

  @override
  void dispose() {
    for (final ctrl in [_id, _relay, _api, _key, _proxy, _user, _password]) {
      ctrl.dispose();
    }
    super.dispose();
  }

  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
    if (!mounted || _busy) return;
    if (text == null || text.isEmpty) {
      showToast(translate('Clipboard is empty'));
      return;
    }
    try {
      final config = ServerConfig.decode(text);
      if (config.idServer.isEmpty) throw const FormatException();
      // Import into the form only. Changes take effect when Save is pressed.
      setState(() => _fillServer(config));
    } catch (_) {
      showToast(translate('Invalid server configuration'));
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _values.encode()));
    showToast(translate('Export server configuration successfully'));
  }

  Future<void> _save() async {
    if (_busy || _fixed) return;
    setState(() {
      _busy = true;
      for (final error in _errors) {
        error.value = '';
      }
    });
    try {
      final bool saved;
      if (_serverMode) {
        saved = await setServerConfig(null, _errors, _values);
      } else {
        _errors.first.value = await saveProxyConfig(
            _proxy.text.trim(), _user.text.trim(), _password.text.trim());
        saved = _errors.first.value.isEmpty;
      }
      if (!mounted) return;
      if (saved) {
        widget.onClose(true);
        showToast(translate('Successful'));
        return;
      }
    } catch (_) {
      if (mounted) showToast(translate('Failed'));
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _field(String label, TextEditingController controller,
      {bool first = false,
      String error = '',
      String? hint,
      bool password = false,
      Widget? suffix}) {
    return Padding(
        padding: EdgeInsets.only(top: first ? 0 : 13),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(label,
              style: TextStyle(
                  fontSize: 13,
                  height: 1.35,
                  color: context.tone(0xffbacbd8, 0xff455e70))),
          const SizedBox(height: 6),
          TextField(
              controller: controller,
              autofocus: first && !_fixed,
              enabled: !_fixed && !_busy,
              keyboardType: TextInputType.visiblePassword,
              textInputAction: controller == _key || password
                  ? TextInputAction.done
                  : TextInputAction.next,
              onSubmitted:
                  controller == _key || password ? (_) => _save() : null,
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              smartDashesType: SmartDashesType.disabled,
              smartQuotesType: SmartQuotesType.disabled,
              style: TextStyle(
                  fontSize: controller == _key ? 13 : 14, height: 1.3),
              maxLength: password ? bind.mainMaxEncryptLen() : null,
              obscureText: password && _hidden,
              decoration: InputDecoration(
                  isDense: true,
                  counterText: '',
                  hintText: hint,
                  hintStyle: TextStyle(fontSize: 13, color: context.subtle),
                  errorText: error.isEmpty ? null : error,
                  errorMaxLines: 3,
                  suffixIcon: suffix,
                  suffixIconConstraints:
                      const BoxConstraints.tightFor(width: 39, height: 39),
                  contentPadding: EdgeInsets.symmetric(
                      horizontal: 12, vertical: controller == _key ? 11 : 10))),
        ]));
  }

  Widget _serverFields() => Column(mainAxisSize: MainAxisSize.min, children: [
        _field(translate('ID Server'), _id,
            first: true, error: _errors[0].value, hint: translate('Default')),
        _field(translate('Relay Server'), _relay,
            error: _errors[1].value, hint: translate('Default')),
        _field(translate('API Server'), _api,
            error: _errors[2].value, hint: translate('Default')),
        ApiServerWarning(
            controller: _api,
            idController: _id,
            message: translate('api_server_connection_tip'),
            emptyMessage: centerLabel('留空时自建服务器默认使用 HTTP，建议配置 HTTPS。',
                translate('api_server_empty_tip')),
            style: TextStyle(
                color: context.tone(0xffffca80, 0xff92510e),
                height: 1.55,
                fontSize: 12),
            padding: const EdgeInsets.only(top: 6)),
        _field(centerLabel('公钥', 'Public key'), _key,
            hint: translate('Default')),
      ]);

  Widget _proxyFields() => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _field(centerLabel('代理地址', translate('Server')), _proxy,
                first: true,
                error: _errors.first.value,
                hint: 'socks5://host:1080'),
            const SizedBox(height: 6),
            Text(translate('default_proxy_tip'),
                style: TextStyle(color: context.subtle, fontSize: 12)),
            _field(translate('Username'), _user),
            _field(translate('Password'), _password,
                password: true,
                suffix: IconButton(
                    tooltip: _hidden
                        ? centerLabel('显示密码', 'Show password')
                        : centerLabel('隐藏密码', 'Hide password'),
                    onPressed:
                        _busy ? null : () => setState(() => _hidden = !_hidden),
                    icon: (_hidden ? CenterGlyph.eye : CenterGlyph.hide)
                        .icon(size: 18, color: context.subtle))),
          ]);

  @override
  Widget build(BuildContext context) => CenterConfigDialog(
      title: _serverMode
          ? centerLabel('ID 与中继服务器', translate('ID/Relay Server'))
          : centerLabel(
              'SOCKS5 / HTTP(S) 代理', translate('Socks5/Http(s) Proxy')),
      closeLabel: translate('Close'),
      saveLabel: centerLabel('保存', translate('Save')),
      busy: _busy,
      onClose: () => widget.onClose(false),
      onSave: _fixed ? null : _save,
      actions: !_serverMode
          ? const []
          : [
              IconButton(
                  tooltip: centerLabel(
                      '从剪贴板粘贴配置', translate('Import server config')),
                  onPressed: _busy ? null : _paste,
                  icon: Icon(Icons.content_paste_rounded,
                      size: 18, color: context.subtle)),
              IconButton(
                  tooltip:
                      centerLabel('复制配置', translate('Export Server Config')),
                  onPressed: _busy ? null : _copy,
                  icon: CenterGlyph.copy.icon(size: 18, color: context.subtle)),
            ],
      child: _serverMode ? _serverFields() : _proxyFields());
}
