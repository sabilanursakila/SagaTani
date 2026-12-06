import 'package:material_ui/material_ui.dart';

import '../models/activity_store.dart';
import '../models/device_state.dart';
import '../theme/app_theme.dart';
import '../widgets/icon_badge.dart';
import '../widgets/tr.dart';

class _InfoItem {
  final IconData icon;
  final String title;
  final String value;
  const _InfoItem(this.icon, this.title, this.value);
}

/// Detail Perangkat: status perangkat dalam satu halaman.
class DeviceDetailScreen extends StatelessWidget {
  final VoidCallback? onBack;
  const DeviceDetailScreen({super.key, this.onBack});

  static const _shadow = [
    BoxShadow(color: AppColors.shadow, blurRadius: 8, offset: Offset(0, 3)),
  ];

  List<_InfoItem> _items() {
    final d = DeviceState.instance;
    final sensorAktif = d.sensorAktifTersimpan;
    final statusSensor = sensorAktif == null
        ? 'Belum ada data'
        : '${sensorAktif ? 'Aktif' : 'Nonaktif'}${d.online ? '' : ' (data terakhir)'}';
    return [
      _InfoItem(Icons.sensors, 'Status Sensor', statusSensor),
      _InfoItem(Icons.motion_photos_on_outlined, 'Deteksi PIR Gabungan', d.pirText),
      _InfoItem(Icons.sensors_outlined, 'PIR 1 (GPIO 27)', d.pir1Text),
      _InfoItem(Icons.sensors_outlined, 'PIR 2 (GPIO 26)', d.pir2Text),
      _InfoItem(Icons.light_mode_outlined, 'Nilai LDR', d.ldrText),
      _InfoItem(Icons.wb_twilight_outlined, 'Kondisi Cahaya', d.cahayaText),
      _InfoItem(Icons.update, 'Data Sensor Terakhir', d.dataSensorTerakhirText),
      _InfoItem(Icons.tune, 'Mode Operasi', d.mode),
      _InfoItem(Icons.volume_up_outlined, 'Suara yang Diputar', d.suaraText),
      _InfoItem(Icons.volume_down_outlined, 'Volume Suara', d.volumeText),
      _InfoItem(Icons.battery_full, 'Baterai', d.bateraiLabel),
      _InfoItem(Icons.history, 'Waktu Operasi Terakhir', d.operasiText),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation:
          Listenable.merge([DeviceState.instance, ActivityStore.instance]),
      builder: (context, _) => _buildPage(context),
    );
  }

  Widget _buildPage(BuildContext context) {
    return Scaffold(
      backgroundColor: context.pageBg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed:
                        onBack ?? () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back),
                  ),
                  const Tr('Detail Perangkat',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 12),
              _deviceHeader(context),
              if (!DeviceState.instance.online) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.softBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: context.lineColor),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, color: context.accent, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Tr(
                          'Perangkat offline. Data sensor yang tampil adalah data terakhir yang tersimpan di Firebase.',
                          style: TextStyle(
                            color: context.textSub,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              for (final item in _items()) _infoCard(context, item),
              if (DeviceState.instance.deviceId.isNotEmpty) ...[
                const SizedBox(height: 4),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _hapusPerangkat(context, onBack),
                    icon: const Icon(Icons.link_off_outlined),
                    label: const Tr('Hapus perangkat dari akun'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                      side: BorderSide(color: Colors.red.shade300),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _deviceHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.lineColor),
        boxShadow: _shadow,
      ),
      child: Row(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: context.softBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.memory_outlined,
                size: 38, color: context.accent),
          ),
          Expanded(
            child: Column(
              children: [
                Tr(DeviceState.instance.deviceId,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.circle,
                        size: 6,
                        color: DeviceState.instance.online
                            ? AppColors.online
                            : Colors.grey),
                    const SizedBox(width: 4),
                    Tr(DeviceState.instance.online ? 'Online' : 'Offline',
                        style: TextStyle(
                            fontSize: 12,
                            color: DeviceState.instance.online
                                ? AppColors.online
                                : Colors.grey)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoCard(BuildContext context, _InfoItem item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      width: double.infinity,
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.lineColor),
        boxShadow: _shadow,
      ),
      child: Row(
        children: [
          IconBadge(icon: item.icon, radius: 16),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Tr(item.title,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 3),
                Tr(item.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.link)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _hapusPerangkat(
  BuildContext context,
  VoidCallback? onBack,
) async {
  final setuju = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Tr('Hapus tautan perangkat?'),
      content: const Tr(
        'Perangkat akan dilepas dari akun ini. Perangkat fisik dan datanya tidak dihapus.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Tr('Batal'),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Tr('Hapus perangkat'),
        ),
      ],
    ),
  );
  if (setuju != true || !context.mounted) return;

  final error = await DeviceState.instance.hapusPerangkat();
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Tr(error == null
            ? 'Perangkat berhasil dilepas dari akun ini.'
            : 'Gagal melepas perangkat. Periksa izin Firebase.'),
      ),
    );
  if (error == null) {
    if (onBack != null) {
      onBack!();
    } else {
      Navigator.of(context).maybePop();
    }
  }
}
