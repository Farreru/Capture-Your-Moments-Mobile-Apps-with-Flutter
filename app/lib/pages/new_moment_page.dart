import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../controllers/app_state_controllers.dart';
import '../controllers/moments_controller.dart';
import '../models/moment.dart';
import '../models/mood.dart';
import '../services/device_info_service.dart';
import '../services/exceptions.dart';
import '../services/location_service.dart';
import '../theme/app_theme.dart';
import '../utils/geo_utils.dart';
import '../utils/validators.dart';
import '../widgets/common_cards.dart';
import '../widgets/mood_chip.dart';

enum _CaptureMode { camera, text }

class NewMomentPage extends StatefulWidget {
  const NewMomentPage({
    super.key,
    required this.momentsController,
    required this.connectivityController,
    required this.locationService,
    required this.deviceInfoService,
    this.imagePicker,
  });

  final MomentsController momentsController;
  final ConnectivityController connectivityController;
  final LocationService locationService;
  final DeviceInfoService deviceInfoService;
  final ImagePicker? imagePicker;

  @override
  State<NewMomentPage> createState() => _NewMomentPageState();
}

class _NewMomentPageState extends State<NewMomentPage>
    with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  final _captionController = TextEditingController();
  late final ImagePicker _picker;

  _CaptureMode _mode = _CaptureMode.camera;
  String? _photoPath;
  String _selectedMood = MoodCatalog.all.first.key;
  String _selectedColorHex = AppTheme.textCardPalette.first.hex;
  bool _isPublic = false;
  bool _isSaving = false;

  // Live camera state
  List<CameraDescription> _cameras = const [];
  int _cameraIndex = 0;
  CameraController? _cameraController;
  bool _isCameraInitializing = true;
  bool _isTakingPicture = false;
  String? _cameraError;
  FlashMode _flashMode = FlashMode.off;

  // Sensor state
  StreamSubscription<AccelerometerEvent>? _accelSub;
  double _magnitude = 9.8;
  bool _sensorAvailable = true;

  // Location & Device info state
  LocationSnapshot? _location;
  bool _isFetchingLocation = false;
  String? _locationError;
  bool _locationCanOpenSettings = false;
  String? _deviceInfo;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _picker = widget.imagePicker ?? ImagePicker();
    _initCamera();
    _startAccelerometer();
    _loadDeviceInfo();
    _refreshLocation();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _disposeCameraController();
    } else if (state == AppLifecycleState.resumed &&
        _mode == _CaptureMode.camera &&
        _photoPath == null) {
      _startCameraAt(_cameraIndex);
    }
  }

  Future<void> _initCamera() async {
    setState(() {
      _isCameraInitializing = true;
      _cameraError = null;
    });
    try {
      _cameras = await availableCameras();
      if (!mounted) return;
      if (_cameras.isEmpty) {
        setState(() {
          _isCameraInitializing = false;
          _cameraError = 'No camera detected on this device.';
        });
        return;
      }
      final backIdx = _cameras.indexWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
      );
      _cameraIndex = backIdx >= 0 ? backIdx : 0;
      await _startCameraAt(_cameraIndex);
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() {
        _isCameraInitializing = false;
        _cameraError = e.description ?? 'Camera permission denied.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isCameraInitializing = false;
        _cameraError = 'Could not start camera preview.';
      });
    }
  }

  Future<void> _startCameraAt(int index) async {
    if (_cameras.isEmpty) return;
    setState(() {
      _isCameraInitializing = true;
      _cameraError = null;
    });
    await _disposeCameraController();

    final controller = CameraController(
      _cameras[index],
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );

    try {
      await controller.initialize();
      await controller.setFlashMode(_flashMode);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _cameraController = controller;
        _isCameraInitializing = false;
      });
    } on CameraException catch (e) {
      await controller.dispose();
      if (!mounted) return;
      setState(() {
        _isCameraInitializing = false;
        _cameraError = e.description ?? 'Camera access denied.';
      });
    } catch (_) {
      await controller.dispose();
      if (!mounted) return;
      setState(() {
        _isCameraInitializing = false;
        _cameraError = 'Could not initialize camera.';
      });
    }
  }

  Future<void> _disposeCameraController() async {
    final prev = _cameraController;
    _cameraController = null;
    if (prev != null) {
      await prev.dispose();
    }
  }

  Future<void> _capturePhoto() async {
    final controller = _cameraController;
    if (controller == null ||
        !controller.value.isInitialized ||
        _isTakingPicture) {
      return;
    }
    setState(() => _isTakingPicture = true);
    try {
      final file = await controller.takePicture();
      if (!mounted) return;
      setState(() => _photoPath = file.path);
    } on CameraException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.description ?? 'Failed to capture photo.')),
      );
    } finally {
      if (mounted) {
        setState(() => _isTakingPicture = false);
      }
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2) return;
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    await _startCameraAt(_cameraIndex);
  }

  Future<void> _cycleFlash() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;
    final next = switch (_flashMode) {
      FlashMode.off => FlashMode.auto,
      FlashMode.auto => FlashMode.torch,
      _ => FlashMode.off,
    };
    try {
      await controller.setFlashMode(next);
      if (!mounted) return;
      setState(() => _flashMode = next);
    } catch (_) {
      // Some front cameras don't support flash; ignore silently.
    }
  }

  void _startAccelerometer() {
    try {
      _accelSub = accelerometerEventStream().listen(
        (event) {
          if (!mounted) return;
          setState(() {
            _magnitude = GeoUtils.vectorMagnitude(event.x, event.y, event.z);
          });
        },
        onError: (_) {
          if (!mounted) return;
          setState(() => _sensorAvailable = false);
        },
      );
    } catch (_) {
      _sensorAvailable = false;
    }
  }

  Future<void> _loadDeviceInfo() async {
    final summary = await widget.deviceInfoService.getDeviceSummary();
    if (!mounted) return;
    setState(() => _deviceInfo = summary);
  }

  Future<void> _refreshLocation() async {
    setState(() {
      _isFetchingLocation = true;
      _locationError = null;
      _locationCanOpenSettings = false;
    });
    try {
      final snapshot = await widget.locationService.getCurrentSnapshot();
      if (!mounted) return;
      setState(() => _location = snapshot);
    } on LocationException catch (e) {
      if (!mounted) return;
      setState(() {
        _locationError = e.message;
        _locationCanOpenSettings =
            e.isPermissionDeniedForever || e.isServiceDisabled;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _locationError = 'Could not get current location.');
    } finally {
      if (mounted) {
        setState(() => _isFetchingLocation = false);
      }
    }
  }

  Future<void> _pickFromGallery() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1600,
      );
      if (!mounted || picked == null) return;
      setState(() => _photoPath = picked.path);
    } on PlatformException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message ?? 'Permission denied for gallery.'),
          action: SnackBarAction(
            label: 'Settings',
            onPressed: () => widget.locationService.openAppSettings(),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not pick image from gallery.')),
      );
    }
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (_mode == _CaptureMode.camera && _photoPath == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tap the shutter to capture a photo, pick from gallery, or switch to Colored Text Card.',
          ),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final draft = Moment.baru(
        caption: _captionController.text.trim(),
        mood: _selectedMood,
        color: _mode == _CaptureMode.text ? _selectedColorHex : null,
        photoPath: _mode == _CaptureMode.camera ? _photoPath : null,
        latitude: _location?.latitude,
        longitude: _location?.longitude,
        address: _location?.address,
        deviceInfo: _deviceInfo,
        isPublic: _isPublic,
      );

      final saved = await widget.momentsController.createMoment(draft);
      if (!mounted) return;

      final offlineSuffix = widget.connectivityController.isOnline
          ? ''
          : ' — will sync when online';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Moment saved$offlineSuffix')),
      );
      Navigator.of(context).pop(saved);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _accelSub?.cancel();
    _cameraController?.dispose();
    _captionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final extra = AppTheme.extraOf(context);
    final stability = GeoUtils.calculateStability(_magnitude);
    final moving = GeoUtils.isDeviceMoving(_magnitude);

    return Scaffold(
      appBar: AppBar(
        title: const Text('New Moment'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            // Mode segmented toggle
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: extra.softSurface,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                children: [
                  _SegmentButton(
                    icon: Icons.photo_camera_outlined,
                    label: 'Camera Moment',
                    selected: _mode == _CaptureMode.camera,
                    onTap: () => setState(() => _mode = _CaptureMode.camera),
                  ),
                  _SegmentButton(
                    icon: Icons.palette_outlined,
                    label: 'Colored Text Card',
                    selected: _mode == _CaptureMode.text,
                    onTap: () => setState(() => _mode = _CaptureMode.text),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Mode content: Live Camera or Colored Text Card
            if (_mode == _CaptureMode.camera)
              _buildCameraSection(context, stability, moving)
            else
              _buildTextCardSection(context),

            const SizedBox(height: 18),

            // Caption input
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: extra.cardBorder, width: 1.2),
                boxShadow: AppTheme.cardShadows(context),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text("What's the memory?",
                          style: theme.textTheme.titleSmall),
                      const Spacer(),
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _captionController,
                        builder: (_, val, _) {
                          final len = val.text.length;
                          return Text(
                            '$len/280',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color:
                                  len > 280 ? colorScheme.error : extra.muted,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _captionController,
                    maxLines: 3,
                    maxLength: 280,
                    onChanged: (_) {
                      if (_mode == _CaptureMode.text) setState(() {});
                    },
                    decoration: const InputDecoration(
                      hintText: 'Write a warm note about this moment...',
                      counterText: '',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                    validator: Validators.validateCaption,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Mood selector
            Row(
              children: [
                Text('Select Mood', style: theme.textTheme.titleMedium),
                const Spacer(),
                Text('Tap to tag', style: theme.textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final mood in MoodCatalog.all)
                  MoodChip(
                    label: mood.display,
                    selected: _selectedMood == mood.key,
                    onTap: () => setState(() => _selectedMood = mood.key),
                  ),
              ],
            ),
            const SizedBox(height: 20),

            // Share to Explore toggle
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: extra.cardBorder, width: 1.2),
                boxShadow: AppTheme.cardShadows(context),
              ),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title:
                    Text('Share to Explore', style: theme.textTheme.titleSmall),
                subtitle: Text(
                  'Make this moment visible to the community',
                  style: theme.textTheme.bodySmall,
                ),
                value: _isPublic,
                onChanged: (v) => setState(() => _isPublic = v),
              ),
            ),
            const SizedBox(height: 16),

            // Location stamp card
            LocationCard(
              address: _location?.address,
              latitude: _location?.latitude,
              longitude: _location?.longitude,
              accuracyMeters: _location?.accuracyMeters,
              isLoading: _isFetchingLocation,
              errorMessage: _locationError,
              onRefresh: _refreshLocation,
              onOpenSettings: _locationCanOpenSettings
                  ? () => widget.locationService.openAppSettings()
                  : null,
            ),
            const SizedBox(height: 24),

            // Save button
            FilledButton.icon(
              onPressed: _isSaving ? null : _save,
              icon: _isSaving
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: colorScheme.onPrimary,
                      ),
                    )
                  : const Icon(Icons.auto_awesome_rounded, size: 18),
              label: const Text('Save Moment'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCameraSection(
    BuildContext context,
    double stability,
    bool moving,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final extra = AppTheme.extraOf(context);
    final percent = (stability * 100).round();
    final hasCapturedPhoto =
        _photoPath != null && File(_photoPath!).existsSync();
    final controller = _cameraController;
    final isLiveReady =
        controller != null && controller.value.isInitialized && !hasCapturedPhoto;

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 14),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: extra.cardBorder, width: 1.2),
        boxShadow: AppTheme.cardShadows(context),
      ),
      child: AspectRatio(
        aspectRatio: 4 / 5,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: hasCapturedPhoto
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.file(File(_photoPath!), fit: BoxFit.cover),
                    Positioned(
                      top: 12,
                      right: 12,
                      child: FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 40),
                        ),
                        onPressed: () {
                          setState(() => _photoPath = null);
                          if (_cameraController == null) {
                            _initCamera();
                          }
                        },
                        icon: const Icon(Icons.refresh_rounded, size: 16),
                        label: const Text('Retake'),
                      ),
                    ),
                  ],
                )
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    // Live camera preview or loading / fallback state
                    if (isLiveReady)
                      _buildCroppedCameraPreview(controller)
                    else if (_isCameraInitializing)
                      Container(
                        color: colorScheme.secondary,
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(
                              color: colorScheme.primary,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Starting camera...',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSecondary,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Container(
                        color: extra.softSurface,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.videocam_off_outlined,
                              size: 42,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _cameraError ?? 'Camera unavailable',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleSmall,
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 10,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(0, 42),
                                  ),
                                  onPressed: _initCamera,
                                  icon: const Icon(Icons.refresh_rounded,
                                      size: 16),
                                  label: const Text('Retry'),
                                ),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 42),
                                  ),
                                  onPressed: _pickFromGallery,
                                  icon: const Icon(Icons.photo_library_outlined,
                                      size: 16),
                                  label: const Text('Gallery'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                    // Top bar overlay: LIVE 4:5 pill + Flash & Flip buttons
                    if (isLiveReady) ...[
                      Positioned(
                        top: 12,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.secondary.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: colorScheme.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'LIVE 4:5',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onSecondary,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Row(
                          children: [
                            _CameraOverlayIcon(
                              icon: switch (_flashMode) {
                                FlashMode.torch => Icons.flash_on_rounded,
                                FlashMode.auto => Icons.flash_auto_rounded,
                                _ => Icons.flash_off_rounded,
                              },
                              tooltip: 'Toggle flash',
                              onTap: _cycleFlash,
                            ),
                            if (_cameras.length > 1) ...[
                              const SizedBox(width: 8),
                              _CameraOverlayIcon(
                                icon: Icons.cameraswitch_rounded,
                                tooltip: 'Switch camera',
                                onTap: _switchCamera,
                              ),
                            ],
                          ],
                        ),
                      ),

                      // Bottom overlay: Hold steady bar + Shutter & Gallery controls
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 12,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_sensorAvailable)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  color: colorScheme.secondary
                                      .withValues(alpha: 0.78),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          moving
                                              ? Icons.vibration_rounded
                                              : Icons
                                                  .screen_rotation_alt_rounded,
                                          size: 15,
                                          color: moving
                                              ? colorScheme.errorContainer
                                              : colorScheme.tertiary,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          moving
                                              ? 'Device is moving'
                                              : 'Hold steady',
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                            color: colorScheme.onSecondary,
                                          ),
                                        ),
                                        const Spacer(),
                                        Text(
                                          '$percent%',
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                            color: moving
                                                ? colorScheme.errorContainer
                                                : colorScheme.tertiary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(999),
                                      child: LinearProgressIndicator(
                                        value: stability,
                                        minHeight: 5,
                                        color: moving
                                            ? colorScheme.error
                                            : colorScheme.tertiary,
                                        backgroundColor: colorScheme.onSecondary
                                            .withValues(alpha: 0.2),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _CameraOverlayIcon(
                                  icon: Icons.photo_library_outlined,
                                  tooltip: 'Pick from gallery',
                                  size: 46,
                                  onTap: _pickFromGallery,
                                ),
                                GestureDetector(
                                  onTap:
                                      _isTakingPicture ? null : _capturePhoto,
                                  child: Container(
                                    width: 68,
                                    height: 68,
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: colorScheme.onPrimary,
                                        width: 3,
                                      ),
                                    ),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: colorScheme.primary,
                                        shape: BoxShape.circle,
                                      ),
                                      alignment: Alignment.center,
                                      child: _isTakingPicture
                                          ? SizedBox(
                                              width: 24,
                                              height: 24,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.5,
                                                color: colorScheme.onPrimary,
                                              ),
                                            )
                                          : Icon(
                                              Icons.camera_alt_rounded,
                                              color: colorScheme.onPrimary,
                                              size: 26,
                                            ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 46),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildCroppedCameraPreview(CameraController controller) {
    final previewSize = controller.value.previewSize;
    if (previewSize == null) {
      return CameraPreview(controller);
    }
    // Camera sensor reports landscape dimensions; swap for portrait viewport.
    return FittedBox(
      fit: BoxFit.cover,
      child: SizedBox(
        width: previewSize.height,
        height: previewSize.width,
        child: CameraPreview(controller),
      ),
    );
  }

  Widget _buildTextCardSection(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppTheme.resolveTextCardColor(_selectedColorHex);
    final previewText = _captionController.text.trim().isEmpty
        ? 'Your warm quote will appear here...'
        : _captionController.text.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 200),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                palette.background,
                palette.background.withValues(alpha: 0.82),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: AppTheme.cardShadows(context),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: palette.foreground.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  MoodCatalog.displayFor(_selectedMood),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: palette.foreground,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                '“$previewText”',
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: palette.foreground,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (final option in AppTheme.textCardPalette)
              GestureDetector(
                onTap: () => setState(() => _selectedColorHex = option.hex),
                child: Tooltip(
                  message: option.name,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: option.background,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _selectedColorHex == option.hex
                            ? theme.colorScheme.primary
                            : AppTheme.extraOf(context).cardBorder,
                        width: _selectedColorHex == option.hex ? 3 : 1.5,
                      ),
                    ),
                    child: _selectedColorHex == option.hex
                        ? Icon(Icons.check_rounded,
                            size: 18, color: option.foreground)
                        : null,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _CameraOverlayIcon extends StatelessWidget {
  const _CameraOverlayIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.size = 40,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: colorScheme.secondary.withValues(alpha: 0.72),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, color: colorScheme.onSecondary, size: 20),
          ),
        ),
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final extra = AppTheme.extraOf(context);

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 42,
          decoration: BoxDecoration(
            color: selected ? colorScheme.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            boxShadow: selected ? AppTheme.cardShadows(context) : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? colorScheme.primary : extra.muted,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: selected ? colorScheme.primary : extra.muted,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
