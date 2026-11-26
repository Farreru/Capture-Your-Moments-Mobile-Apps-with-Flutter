import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';

class DeviceInfoService {
  DeviceInfoService({DeviceInfoPlugin? plugin})
      : _plugin = plugin ?? DeviceInfoPlugin();

  final DeviceInfoPlugin _plugin;

  Future<String> getDeviceSummary() async {
    try {
      if (Platform.isAndroid) {
        final info = await _plugin.androidInfo;
        final brand = info.manufacturer.trim();
        final model = info.model.trim();
        final title = model.toLowerCase().startsWith(brand.toLowerCase())
            ? model
            : '$brand $model';
        return '$title • Android ${info.version.release}';
      }
      if (Platform.isIOS) {
        final info = await _plugin.iosInfo;
        return '${info.name} • iOS ${info.systemVersion}';
      }
      return Platform.operatingSystem;
    } catch (_) {
      return 'Mobile Device';
    }
  }

  Future<Map<String, String>> getDetailedDeviceInfo() async {
    if (Platform.isAndroid) {
      final info = await _plugin.androidInfo;
      return {
        'Platform': 'Android',
        'Manufacturer': info.manufacturer,
        'Brand': info.brand,
        'Model': info.model,
        'Device': info.device,
        'Android Version': info.version.release,
        'SDK Level': '${info.version.sdkInt}',
        'Hardware': info.hardware,
        'Physical Device': info.isPhysicalDevice ? 'Yes' : 'Emulator',
      };
    }
    if (Platform.isIOS) {
      final info = await _plugin.iosInfo;
      return {
        'Platform': 'iOS',
        'Name': info.name,
        'Model': info.model,
        'System Name': info.systemName,
        'System Version': info.systemVersion,
        'Machine': info.utsname.machine,
        'Physical Device': info.isPhysicalDevice ? 'Yes' : 'Simulator',
      };
    }
    return {
      'Platform': Platform.operatingSystem,
      'OS Version': Platform.operatingSystemVersion,
    };
  }
}
