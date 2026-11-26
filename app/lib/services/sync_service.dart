import '../data/repositories/moment_repository.dart';
import '../widgets/common_cards.dart';
import 'api_service.dart';
import 'connectivity_service.dart';
import 'exceptions.dart';

class SyncSummary {
  const SyncSummary({
    this.pushed = 0,
    this.deleted = 0,
    this.pulled = 0,
    this.skippedOffline = false,
    this.errorMessage,
  });

  final int pushed;
  final int deleted;
  final int pulled;
  final bool skippedOffline;
  final String? errorMessage;
}

class SyncService {
  SyncService({
    required MomentRepository repository,
    required ApiService apiService,
    required ConnectivityService connectivityService,
  })  : _repository = repository,
        _apiService = apiService,
        _connectivityService = connectivityService;

  final MomentRepository _repository;
  final ApiService _apiService;
  final ConnectivityService _connectivityService;

  bool _isSyncing = false;
  bool get isSyncing => _isSyncing;

  Future<SyncSummary> sync() async {
    if (_isSyncing) {
      return const SyncSummary();
    }

    final network = await _connectivityService.checkNow();
    if (network == NetworkKind.offline) {
      return const SyncSummary(skippedOffline: true);
    }

    _isSyncing = true;
    var pushed = 0;
    var deleted = 0;
    var pulled = 0;

    try {
      // 1. Push pending deletes
      final pendingDeletes = await _repository.getPendingDeletes();
      for (final item in pendingDeletes) {
        if (item.localId == null) continue;
        if (item.serverId == null) {
          await _repository.hardDelete(item.localId!);
          deleted++;
          continue;
        }
        try {
          await _apiService.deleteMoment(item.serverId!);
          await _repository.hardDelete(item.localId!);
          deleted++;
        } on ApiException catch (e) {
          if (e.statusCode == 404) {
            await _repository.hardDelete(item.localId!);
            deleted++;
          }
        }
      }

      // 2. Push unsynced creates & edits
      final pendingUploads = await _repository.getPendingUploads();
      for (final item in pendingUploads) {
        if (item.serverId == null) {
          final remote = await _apiService.createMoment(item);
          await _repository.update(
            item.copyWith(
              serverId: remote.serverId,
              photoUrl: remote.photoUrl,
              isSynced: true,
              createdAt: remote.createdAt,
              updatedAt: remote.updatedAt,
            ),
          );
          pushed++;
        } else {
          final remote = await _apiService.updateMoment(
            serverId: item.serverId!,
            caption: item.caption,
            mood: item.mood,
            isPublic: item.isPublic,
          );
          await _repository.update(
            item.copyWith(
              caption: remote.caption,
              mood: remote.mood,
              isPublic: remote.isPublic,
              isSynced: true,
              updatedAt: remote.updatedAt,
            ),
          );
          pushed++;
        }
      }

      // 3. Pull GET /moments and merge by serverId (server wins)
      final remoteList = await _apiService.fetchMyMoments();
      final remoteIds = <int>{};
      for (final remote in remoteList) {
        if (remote.serverId != null) {
          remoteIds.add(remote.serverId!);
          await _repository.upsertFromServer(remote);
          pulled++;
        }
      }
      await _repository.removeSyncedNotIn(remoteIds);

      return SyncSummary(pushed: pushed, deleted: deleted, pulled: pulled);
    } on AuthException {
      rethrow;
    } on AppException catch (e) {
      return SyncSummary(
        pushed: pushed,
        deleted: deleted,
        pulled: pulled,
        errorMessage: e.message,
      );
    } finally {
      _isSyncing = false;
    }
  }
}
