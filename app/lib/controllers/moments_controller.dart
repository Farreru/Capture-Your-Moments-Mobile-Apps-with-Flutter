import 'package:flutter/foundation.dart';

import '../data/repositories/moment_repository.dart';
import '../models/moment.dart';
import '../services/api_service.dart';
import '../services/exceptions.dart';
import '../services/location_service.dart';
import '../services/sync_service.dart';

class MomentsController extends ChangeNotifier {
  MomentsController({
    required MomentRepository repository,
    required SyncService syncService,
    required LocationService locationService,
  })  : _repository = repository,
        _syncService = syncService,
        _locationService = locationService;

  final MomentRepository _repository;
  final SyncService _syncService;
  final LocationService _locationService;

  List<Moment> _moments = const [];
  String? _selectedMood;
  bool _isLoading = false;
  bool _isSyncing = false;
  String? _errorMessage;
  LocationSnapshot? _currentLocation;

  List<Moment> get allMoments => _moments;
  String? get selectedMood => _selectedMood;
  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;
  String? get errorMessage => _errorMessage;
  LocationSnapshot? get currentLocation => _currentLocation;

  List<Moment> get filteredMoments {
    if (_selectedMood == null) return _moments;
    return _moments.where((m) => m.mood == _selectedMood).toList();
  }

  int get totalCount => _moments.length;

  int get unsyncedCount => _moments.where((m) => !m.isSynced).length;

  int get uniqueLocationsCount {
    final keys = <String>{};
    for (final m in _moments) {
      if (m.latitude != null && m.longitude != null) {
        keys.add(
          '${m.latitude!.toStringAsFixed(3)},${m.longitude!.toStringAsFixed(3)}',
        );
      }
    }
    return keys.length;
  }

  void selectMood(String? moodKey) {
    _selectedMood = moodKey;
    notifyListeners();
  }

  Future<void> loadLocal() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _moments = await _repository.getAllActive();
    } catch (e) {
      _errorMessage = 'Failed to load moments from local storage.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshCurrentLocation() async {
    try {
      _currentLocation = await _locationService.getCurrentSnapshot();
      notifyListeners();
    } catch (_) {
      // Location is optional for Home Feed.
    }
  }

  Future<SyncSummary> syncNow() async {
    _isSyncing = true;
    notifyListeners();
    try {
      final summary = await _syncService.sync();
      _moments = await _repository.getAllActive();
      return summary;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<Moment> createMoment(Moment draft) async {
    final saved = await _repository.insert(draft);
    _moments = await _repository.getAllActive();
    notifyListeners();
    // Attempt background sync without blocking UI.
    syncNow();
    return saved;
  }

  Future<Moment> editMoment({
    required Moment moment,
    required String caption,
    required String mood,
    required bool isPublic,
  }) async {
    final updated = moment.copyWith(
      caption: caption.trim(),
      mood: mood,
      isPublic: isPublic,
      isSynced: false,
      updatedAt: DateTime.now().toUtc(),
    );
    await _repository.update(updated);
    _moments = await _repository.getAllActive();
    notifyListeners();
    syncNow();
    return updated;
  }

  Future<void> deleteMoment(Moment moment) async {
    if (moment.localId == null) return;
    if (moment.serverId == null) {
      await _repository.hardDelete(moment.localId!);
    } else {
      await _repository.markForDelete(moment.localId!);
    }
    _moments = await _repository.getAllActive();
    notifyListeners();
    syncNow();
  }

  Moment? findByLocalId(int localId) {
    for (final m in _moments) {
      if (m.localId == localId) return m;
    }
    return null;
  }

  void clearInMemory() {
    _moments = const [];
    _selectedMood = null;
    notifyListeners();
  }
}

class ExploreController extends ChangeNotifier {
  ExploreController({required ApiService apiService})
      : _apiService = apiService;

  final ApiService _apiService;

  static const int pageSize = 20;

  List<Moment> _items = const [];
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  String? _errorMessage;
  bool _errorDismissed = false;
  String _searchQuery = '';
  String? _selectedMood;

  List<Moment> get allItems => _items;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _hasMore;
  String? get errorMessage => _errorDismissed ? null : _errorMessage;
  String get searchQuery => _searchQuery;
  String? get selectedMood => _selectedMood;

  List<Moment> get filteredItems {
    final q = _searchQuery.trim().toLowerCase();
    return _items.where((m) {
      if (_selectedMood != null && m.mood != _selectedMood) return false;
      if (q.isEmpty) return true;
      return m.caption.toLowerCase().contains(q) ||
          (m.address?.toLowerCase().contains(q) ?? false) ||
          (m.username?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void selectMood(String? moodKey) {
    _selectedMood = moodKey;
    notifyListeners();
  }

  void dismissError() {
    _errorDismissed = true;
    notifyListeners();
  }

  Future<void> refresh() async {
    _isLoading = true;
    _errorMessage = null;
    _errorDismissed = false;
    notifyListeners();
    try {
      final fetched = await _apiService.fetchExplore(limit: pageSize, offset: 0);
      _items = fetched;
      _hasMore = fetched.length >= pageSize;
    } on AppException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = "Couldn't connect. Check your internet";
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMore() async {
    if (_isLoading || _isLoadingMore || !_hasMore) return;
    _isLoadingMore = true;
    notifyListeners();
    try {
      final fetched = await _apiService.fetchExplore(
        limit: pageSize,
        offset: _items.length,
      );
      _items = [..._items, ...fetched];
      _hasMore = fetched.length >= pageSize;
    } on AppException catch (e) {
      _errorMessage = e.message;
      _errorDismissed = false;
    } catch (_) {
      _errorMessage = "Couldn't connect. Check your internet";
      _errorDismissed = false;
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }
}
