import 'package:connectivity_plus/connectivity_plus.dart';

import '../widgets/common_cards.dart';

class ConnectivityService {
  ConnectivityService({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  Stream<NetworkKind> get onNetworkChanged =>
      _connectivity.onConnectivityChanged.map(mapResults);

  Future<NetworkKind> checkNow() async {
    final results = await _connectivity.checkConnectivity();
    return mapResults(results);
  }

  /// Wi-Fi is prioritized over mobile when both are reported.
  static NetworkKind mapResults(List<ConnectivityResult> results) {
    if (results.contains(ConnectivityResult.wifi) ||
        results.contains(ConnectivityResult.ethernet)) {
      return NetworkKind.wifi;
    }
    if (results.contains(ConnectivityResult.mobile)) {
      return NetworkKind.mobile;
    }
    return NetworkKind.offline;
  }
}
