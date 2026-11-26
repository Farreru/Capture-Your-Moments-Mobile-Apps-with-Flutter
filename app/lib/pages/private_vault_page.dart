import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../services/api_service.dart';
import '../services/exceptions.dart';
import '../services/secure_storage_service.dart';
import '../theme/app_theme.dart';
import '../utils/validators.dart';

class PrivateVaultPage extends StatefulWidget {
  const PrivateVaultPage({
    super.key,
    required this.storageService,
    required this.apiService,
  });

  final SecureStorageService storageService;
  final ApiService apiService;

  @override
  State<PrivateVaultPage> createState() => _PrivateVaultPageState();
}

class _PrivateVaultPageState extends State<PrivateVaultPage> {
  final _urlFormKey = GlobalKey<FormState>();
  final _secretController = TextEditingController();
  final _urlController = TextEditingController();

  String? _savedSecret;
  bool _obscureSecret = true;
  bool _isTesting = false;
  HealthResult? _healthResult;
  String? _healthError;

  @override
  void initState() {
    super.initState();
    _loadValues();
  }

  Future<void> _loadValues() async {
    final secret = await widget.storageService.readVaultSecret();
    final url = await widget.storageService.readServerUrl();
    if (!mounted) return;
    setState(() {
      _savedSecret = secret;
      _urlController.text = url;
    });
  }

  Future<void> _saveSecret() async {
    final value = _secretController.text.trim();
    if (value.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a token or PIN first.')),
      );
      return;
    }
    try {
      await widget.storageService.writeVaultSecret(value);
      if (!mounted) return;
      _secretController.clear();
      setState(() => _savedSecret = value);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vault secret saved securely.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to save secret.')),
      );
    }
  }

  Future<void> _deleteSecret() async {
    try {
      await widget.storageService.deleteVaultSecret();
      if (!mounted) return;
      setState(() => _savedSecret = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vault secret deleted.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to delete secret.')),
      );
    }
  }

  Future<void> _saveServerUrl() async {
    if (!(_urlFormKey.currentState?.validate() ?? false)) return;
    try {
      await widget.storageService.writeServerUrl(_urlController.text.trim());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Server URL saved.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to save server URL.')),
      );
    }
  }

  Future<void> _resetServerUrl() async {
    await widget.storageService.resetServerUrl();
    if (!mounted) return;
    setState(() => _urlController.text = ApiConfig.defaultBaseUrl);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Server URL reset to default.')),
    );
  }

  Future<void> _testConnection() async {
    if (!(_urlFormKey.currentState?.validate() ?? false)) return;
    setState(() {
      _isTesting = true;
      _healthResult = null;
      _healthError = null;
    });
    try {
      final result = await widget.apiService.checkHealth(
        overrideBaseUrl: _urlController.text.trim(),
      );
      if (!mounted) return;
      setState(() => _healthResult = result);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Server healthy (${result.status}) • ${result.elapsedMs} ms',
          ),
        ),
      );
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _healthError = e.message);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _healthError = 'Connection test failed.');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Connection test failed.')),
      );
    } finally {
      if (mounted) {
        setState(() => _isTesting = false);
      }
    }
  }

  @override
  void dispose() {
    _secretController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final extra = AppTheme.extraOf(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Private Vault')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          // Encryption banner from Stitch
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: colorScheme.secondaryContainer.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: extra.cardBorder, width: 1.2),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colorScheme.surface,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.verified_user_outlined,
                      color: colorScheme.secondary),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'End-to-End Vault Encryption',
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.tertiaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Active',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onTertiaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Your secret token and endpoint are stored in hardware device Keystore / SecureStorage. Decryption keys never leave your physical device.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Token / PIN card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: extra.cardBorder, width: 1.2),
              boxShadow: AppTheme.cardShadows(context),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Vault Token / PIN', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                if (_savedSecret != null && _savedSecret!.isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: extra.softSurface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.key_rounded,
                            size: 16, color: colorScheme.tertiary),
                        const SizedBox(width: 8),
                        Text(
                          'Saved: ${Validators.maskSecret(_savedSecret)}',
                          style: theme.textTheme.titleSmall,
                        ),
                      ],
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      'No token or PIN saved yet.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                TextField(
                  controller: _secretController,
                  obscureText: _obscureSecret,
                  decoration: InputDecoration(
                    labelText: 'New Token / PIN',
                    hintText: 'Enter secret value',
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _obscureSecret = !_obscureSecret),
                      icon: Icon(
                        _obscureSecret
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: _saveSecret,
                        child: const Text('Save'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton(
                      onPressed: _savedSecret == null ? null : _deleteSecret,
                      child: const Text('Delete'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Server URL & Test Connection card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: extra.cardBorder, width: 1.2),
              boxShadow: AppTheme.cardShadows(context),
            ),
            child: Form(
              key: _urlFormKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Server URL', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _urlController,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'API Base URL (HTTPS)',
                      hintText: ApiConfig.defaultBaseUrl,
                      prefixIcon: Icon(Icons.link_rounded),
                    ),
                    validator: Validators.validateHttpsUrl,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: _saveServerUrl,
                          child: const Text('Save URL'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton(
                        onPressed: _resetServerUrl,
                        child: const Text('Reset'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: _isTesting ? null : _testConnection,
                    icon: _isTesting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2.2),
                          )
                        : const Icon(Icons.network_check_rounded, size: 18),
                    label: const Text('Test Connection'),
                  ),
                  if (_healthResult != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colorScheme.tertiaryContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.check_circle_rounded,
                              color: colorScheme.onTertiaryContainer, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Status: ${_healthResult!.status.toUpperCase()}',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: colorScheme.onTertiaryContainer,
                              ),
                            ),
                          ),
                          Text(
                            '${_healthResult!.elapsedMs} ms',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colorScheme.onTertiaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_healthError != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline_rounded,
                              color: colorScheme.error, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _healthError!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
