import 'package:flutter/material.dart';

import '../../features/authentication/presentation/pages/authentication_page.dart';
import '../config/app_config.dart';
import '../di/app_services.dart';
import '../network/api_client.dart';
import 'app_components.dart';

/// Bottom sheet / dialog untuk mengubah URL Server API secara dinamis (lokal -> LAN -> Play Store HTTPS).
class ServerSettingsDialog extends StatefulWidget {
  const ServerSettingsDialog({super.key});

  static Future<bool?> show(BuildContext context) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const ServerSettingsDialog(),
    );
  }

  @override
  State<ServerSettingsDialog> createState() => _ServerSettingsDialogState();
}

class _ServerSettingsDialogState extends State<ServerSettingsDialog> {
  late final TextEditingController _urlController;
  bool _testing = false;
  bool _saving = false;
  String? _statusMessage;
  bool? _statusSuccess;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: AppConfig.baseUrl);
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    setState(() {
      _testing = true;
      _statusMessage = null;
      _statusSuccess = null;
    });
    final ownsTempClient = !AppServices.isInitialized;
    final tempClient = ownsTempClient
        ? ApiClient(tokenReader: () async => null)
        : AppServices.instance.apiClient;
    try {
      final normalized = AppConfig.normalize(_urlController.text);
      _urlController.text = normalized;
      final latency = await tempClient.pingServer(normalized);
      if (!mounted) return;
      setState(() {
        _statusSuccess = true;
        _statusMessage =
            'Terhubung ke ${AppConfig.healthUri(normalized).host} (${latency.inMilliseconds} ms).';
      });
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() {
        _statusSuccess = false;
        _statusMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusSuccess = false;
        _statusMessage = e.toString();
      });
    } finally {
      if (ownsTempClient) tempClient.close();
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final rootNavigator = Navigator.of(context, rootNavigator: true);
    setState(() => _saving = true);
    try {
      final services = AppServices.isInitialized ? AppServices.instance : null;
      final hadSession = services?.currentUser != null;
      final originChanged = await AppConfig.setBaseUrl(_urlController.text);
      if (originChanged && hadSession && services != null) {
        await services.clearForServerSwitch();
      }
      if (!mounted) return;
      Navigator.pop(context, originChanged);
      if (originChanged && hadSession) {
        rootNavigator.pushNamedAndRemoveUntil(
          AuthenticationPage.routeName,
          (route) => false,
        );
      }
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              originChanged && hadSession
                  ? 'Alamat server diperbarui ke ${AppConfig.baseUrl}. Silakan login ulang.'
                  : 'Alamat server disimpan: ${AppConfig.baseUrl}',
            ),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() {
        _statusSuccess = false;
        _statusMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusSuccess = false;
        _statusMessage = 'Gagal menyimpan URL: $e';
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _reset() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final rootNavigator = Navigator.of(context, rootNavigator: true);
    setState(() => _saving = true);
    try {
      final services = AppServices.isInitialized ? AppServices.instance : null;
      final hadSession = services?.currentUser != null;
      final originChanged = await AppConfig.resetBaseUrl();
      if (originChanged && hadSession && services != null) {
        await services.clearForServerSwitch();
      }
      if (!mounted) return;
      _urlController.text = AppConfig.baseUrl;
      Navigator.pop(context, originChanged);
      if (originChanged && hadSession) {
        rootNavigator.pushNamedAndRemoveUntil(
          AuthenticationPage.routeName,
          (route) => false,
        );
      }
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('URL dikembalikan ke default (${AppConfig.baseUrl}).'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusSuccess = false;
        _statusMessage = 'Gagal mengatur ulang URL: $e';
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Row(
            children: [
              Icon(Icons.dns_outlined, color: AppColors.primary, size: 22),
              SizedBox(width: 10),
              Text(
                'Pengaturan Server API',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Ubah alamat backend Laravel saat berpindah dari server lokal ke IP LAN Wi-Fi atau domain produksi tanpa compile ulang aplikasi.',
            style: TextStyle(fontSize: 12, color: AppColors.muted, height: 1.4),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _urlController,
            keyboardType: TextInputType.url,
            autocorrect: false,
            style: const TextStyle(fontSize: 13, color: AppColors.ink),
            decoration: InputDecoration(
              labelText: 'Base URL API',
              hintText: 'https://simpro.domainanda.com/api/v1',
              prefixIcon: const Icon(Icons.link_rounded, size: 18),
              filled: true,
              fillColor: AppColors.background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _PresetChip(
                label: 'Emulator (10.0.2.2)',
                onTap: () => _urlController.text = 'http://10.0.2.2:8000/api/v1',
              ),
              _PresetChip(
                label: 'Localhost',
                onTap: () => _urlController.text = 'http://127.0.0.1:8000/api/v1',
              ),
              _PresetChip(
                label: 'Contoh LAN',
                onTap: () => _urlController.text = 'http://192.168.1.10:8000/api/v1',
              ),
            ],
          ),
          if (_statusMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _statusSuccess == true
                    ? AppColors.successSoft
                    : AppColors.dangerSoft,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _statusSuccess == true
                      ? const Color(0xFFA7F3D0)
                      : const Color(0xFFFECDD3),
                ),
              ),
              child: Text(
                _statusMessage!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _statusSuccess == true
                      ? AppColors.success
                      : AppColors.danger,
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: (_testing || _saving) ? null : _testConnection,
                  icon: _testing
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.network_check_rounded, size: 16),
                  label: const Text('Uji Koneksi'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: (_testing || _saving) ? null : _save,
                  icon: const Icon(Icons.check_rounded, size: 16),
                  label: const Text('Simpan URL'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (AppConfig.hasOverride) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: _saving ? null : _reset,
                child: const Text(
                  'Kembalikan ke URL Default Build',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ),
            ),
          ],
        ],
        ),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _PresetChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      backgroundColor: AppColors.background,
      side: const BorderSide(color: AppColors.border),
      onPressed: onTap,
    );
  }
}
