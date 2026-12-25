import '../../common.dart';

// Native strings continue to use RustDesk's translation catalog.
String centerLabel(String chinese, String fallback) =>
    translate('Settings') == '设置' ? chinese : fallback;
