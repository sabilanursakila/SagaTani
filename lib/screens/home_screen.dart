import 'package:material_ui/material_ui.dart';

import '../models/activity_store.dart';
import '../models/app_settings.dart';
import '../models/device_state.dart';
import '../models/rat_activity.dart';
import '../models/user_session.dart';
import '../theme/app_theme.dart';
import '../utils/l10n.dart';
import '../widgets/tr.dart';
import 'activity_detail_screen.dart';
import 'notifications_screen.dart';
import 'sound_selection_screen.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback? onOpenDevice;
  const HomeScreen({super.key, this.onOpenDevice});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  DeviceState get _dev => DeviceState.instance;

  // Mode & jadwal diambil dari Firebase (devices/R-001/control).
  int get _mode => _dev.isManual ? 1 : 0; // 0 = Otomatis, 1 = Manual
  String? get _manualStart => _dev.jadwalManualMulai;
  String? get _manualEnd => _dev.jadwalManualSelesai;
  DateTime? get _manualStartDate => _dev.jadwalManualTanggalMulai;
  DateTime? get _manualEndDate => _dev.jadwalManualTanggalSelesai;

  static const _cardShadow = [
    BoxShadow(color: AppColors.shadow, blurRadius: 8, offset: Offset(0, 3)),
  ];

  static const _daysId = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];
  static const _daysEn = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  static const _monthsId = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  static const _monthsEn = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  // ---------- Bantuan teks & format ----------

  /// Teks dua bahasa langsung di tempat.
  String _t(String id, String en) => AppSettings.instance.isEnglish ? en : id;

  String _two(int n) => n.toString().padLeft(2, '0');

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  String _dateKey(DateTime date) =>
      '${date.year}-${_two(date.month)}-${_two(date.day)}';

  String _dateText(DateTime date) =>
      '${date.day} ${_monthName(date)} ${date.year}';

  String _dayName(DateTime d) => AppSettings.instance.isEnglish
      ? _daysEn[d.weekday - 1]
      : _daysId[d.weekday - 1];

  String _monthName(DateTime d) => AppSettings.instance.isEnglish
      ? _monthsEn[d.month - 1]
      : _monthsId[d.month - 1];

  String _timeText(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';

  String _fullText(DateTime d) =>
      '${_dayName(d)}, ${d.day} ${_monthName(d)} ${d.year} • ${_timeText(d)}';

  void _openNotifications() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const NotificationsScreen()),
    );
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
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(),
              const SizedBox(height: 18),
              _deviceCard(),
              const SizedBox(height: 20),
              _sectionTitle('Status Sistem'),
              _systemStatus(),
              const SizedBox(height: 20),
              _sectionTitle('Mode Operasi'),
              _modeSelector(),
              _manualSummary(),
              _manualPlay(),
              const SizedBox(height: 20),
              _sectionTitle('Pemilihan Suara'),
              _soundPicker(),
              const SizedBox(height: 20),
              _sectionTitle('Riwayat Aktivitas'),
              _history(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return AnimatedBuilder(
      animation: Listenable.merge([UserSession.instance, AppSettings.instance]),
      builder: (context, _) {
        final user = UserSession.instance;
        final dark = Theme.of(context).brightness == Brightness.dark;
        final greetStyle = TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: context.textMain,
        );
        return Row(
          children: [
            CircleAvatar(
              radius: 27,
              backgroundColor: context.softBg,
              child:
                  Icon(Icons.person_outline, size: 30, color: context.accent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${L.t('Halo')}, ${user.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: dark
                          ? AppPalette.adaptTextStyle(greetStyle)
                          : greetStyle),
                  const SizedBox(height: 2),
                  Tr(
                    'Petani Sawah Sejahtera',
                    style: TextStyle(fontSize: 11, color: context.textSub),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: _openNotifications,
              tooltip: L.t('Notifikasi'),
              style: IconButton.styleFrom(
                backgroundColor: context.softBg,
                foregroundColor: context.accent,
                fixedSize: const Size(46, 46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
              icon: const Icon(Icons.notifications_none, size: 22),
            ),
          ],
        );
      },
    );
  }

  Widget _deviceCard() {
    const radius = BorderRadius.all(Radius.circular(18));
    return Container(
      decoration: const BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B5B3B), Color(0xFF247B53)],
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x220B5B3B),
            blurRadius: 16,
            offset: Offset(0, 7),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onOpenDevice,
          child: Stack(
            children: [
              Positioned(
                right: -22,
                top: -34,
                child: Container(
                  width: 118,
                  height: 118,
                  decoration: const BoxDecoration(
                    color: Color(0x14FFFFFF),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Positioned(
                right: 47,
                bottom: -55,
                child: Container(
                  width: 105,
                  height: 105,
                  decoration: const BoxDecoration(
                    color: Color(0x0DFFFFFF),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        color: Color(0x20FFFFFF),
                        borderRadius: BorderRadius.all(Radius.circular(15)),
                        border: Border.fromBorderSide(
                          BorderSide(color: Color(0x26FFFFFF)),
                        ),
                      ),
                      child: const Icon(Icons.memory_outlined,
                          size: 28, color: Colors.white),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Tr(
                            'Perangkat Aktif',
                            style: TextStyle(
                              color: Color(0xDFFFFFFF),
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Tr(
                            DeviceState.instance.deviceId.isEmpty
                                ? 'Belum terhubung'
                                : DeviceState.instance.deviceId,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Icon(Icons.circle,
                                  size: 7,
                                  color: DeviceState.instance.online
                                      ? const Color(0xFF8BE09B)
                                      : const Color(0xFFBDBDBD)),
                              const SizedBox(width: 5),
                              Tr(
                                DeviceState.instance.online
                                    ? 'Online'
                                    : 'Offline',
                                style: const TextStyle(
                                  color: Color(0xFFB9F1C2),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 34,
                      height: 34,
                      decoration: const BoxDecoration(
                        color: Color(0x1AFFFFFF),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.arrow_forward,
                          size: 17, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Tr(text,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      );

  /// Tiga status dalam satu kartu, dipisah garis tegak.
  Widget _systemStatus() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 15),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.lineColor),
        boxShadow: _cardShadow,
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: _StatusItem(
                  icon: Icons.sensors,
                  label: 'Sensor',
                  value: _dev.sensorAktif ? 'Aktif' : 'Nonaktif',
                  active: _dev.sensorAktif),
            ),
            VerticalDivider(width: 1, thickness: 1, color: context.lineColor),
            Expanded(
              child: _StatusItem(
                  icon: Icons.volume_up_outlined,
                  label: 'Suara',
                  value: _dev.suaraBerjalan ? 'Berjalan' : 'Siaga',
                  active: _dev.suaraBerjalan),
            ),
            VerticalDivider(width: 1, thickness: 1, color: context.lineColor),
            Expanded(
              child: _StatusItem(
                  icon: Icons.phonelink_ring,
                  label: 'Status',
                  value: _dev.online ? 'Terhubung' : 'Terputus',
                  active: _dev.online),
            ),
          ],
        ),
      ),
    );
  }

  /// Dua kartu lebar: Otomatis dan Manual.
  /// Menekan Manual membuka pop up pengaturan jadwal.
  Widget _modeSelector() {
    Widget item(int index, IconData icon, String label) {
      final selected = _mode == index;
      return Expanded(
        child: Material(
          color: selected
              ? (context.isDark ? AppPalette.darkAccent : AppColors.primary)
              : context.cardBg,
          borderRadius: BorderRadius.circular(15),
          elevation: selected ? 2 : 0,
          shadowColor: AppColors.shadow,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            borderRadius: BorderRadius.circular(15),
            onTap: () {
              if (index == 1) {
                _openManualDialog();
              } else {
                _dev.setMode('otomatis');
              }
            },
            child: Container(
              height: 62,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: selected ? Colors.transparent : context.lineColor,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color:
                          selected ? const Color(0x24FFFFFF) : context.softBg,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      icon,
                      size: 19,
                      color: selected
                          ? (context.isDark ? AppPalette.darkBg : Colors.white)
                          : context.accent,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Tr(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? (context.isDark
                                ? AppPalette.darkBg
                                : Colors.white)
                            : context.textMain,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        item(0, Icons.calendar_month_outlined, 'Otomatis'),
        const SizedBox(width: 14),
        item(1, Icons.smartphone, 'Manual'),
      ],
    );
  }

  /// Ringkasan jadwal manual di bawah pilihan mode (ketuk untuk mengubah).
  Widget _manualSummary() {
    return AnimatedBuilder(
      animation: AppSettings.instance,
      builder: (context, _) {
        final start = _manualStart;
        final end = _manualEnd;
        final startDate = _manualStartDate;
        final endDate = _manualEndDate;
        if (_mode != 1) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Material(
            color: context.cardBg,
            elevation: 2,
            shadowColor: AppColors.shadow,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _openManualDialog,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Icon(Icons.schedule, size: 18, color: context.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_t('Jadwal manual', 'Manual schedule'),
                              style: TextStyle(
                                  fontSize: 11, color: context.textSub)),
                          const SizedBox(height: 2),
                          Text(
                            startDate != null && endDate != null
                                ? '${_dateText(startDate)} – ${_dateText(endDate)}'
                                : _t('Atur rentang tanggal', 'Set date range'),
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                          if (start != null && end != null) ...[
                            const SizedBox(height: 2),
                            Text('$start – $end',
                                style: TextStyle(
                                    fontSize: 11, color: context.textSub)),
                          ],
                        ],
                      ),
                    ),
                    Icon(Icons.edit_outlined, size: 16, color: context.textSub),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Mode Manual: tombol untuk memutar / menghentikan suara dari aplikasi.
  Widget _manualPlay() {
    if (_mode != 1) return const SizedBox.shrink();
    final on = _dev.putarManual;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: context.cardBg,
        elevation: 2,
        shadowColor: AppColors.shadow,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _dev.setPutarManual(!on),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(
                  on ? Icons.stop_circle_outlined : Icons.play_circle_outline,
                  size: 22,
                  color: context.accent,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    on
                        ? _t('Hentikan suara', 'Stop sound')
                        : _t('Putar suara sekarang', 'Play sound now'),
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------- Pop up jadwal manual ----------

  TimeOfDay _parseScheduleTime(String? value, TimeOfDay fallback) {
    if (value == null) return fallback;
    final parts = value.split(':');
    if (parts.length != 2) return fallback;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null || hour > 23 || minute > 59) {
      return fallback;
    }
    return TimeOfDay(hour: hour, minute: minute);
  }

  String _clockText(TimeOfDay time) =>
      '${_two(time.hour)}:${_two(time.minute)}';

  Future<void> _openManualDialog() async {
    final today = _dateOnly(DateTime.now());
    final savedStartDate = _manualStartDate;
    var startDate = savedStartDate != null && !savedStartDate.isBefore(today)
        ? _dateOnly(savedStartDate)
        : today;
    final savedEndDate = _manualEndDate;
    var endDate = savedEndDate != null && !savedEndDate.isBefore(startDate)
        ? _dateOnly(savedEndDate)
        : startDate.add(const Duration(days: 1));

    final initialStart = _parseScheduleTime(
      _manualStart,
      const TimeOfDay(hour: 18, minute: 0),
    );
    final initialEnd = _parseScheduleTime(
      _manualEnd,
      const TimeOfDay(hour: 22, minute: 0),
    );
    var start = initialStart;
    var end = initialEnd;

    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final isDateRangeValid = !endDate.isBefore(startDate);
          final isTimeRangeValid =
              start.hour != end.hour || start.minute != end.minute;
          final isValid = isDateRangeValid && isTimeRangeValid;

          Future<void> pickDate(bool isStart) async {
            final picked = await showDatePicker(
              context: ctx,
              initialDate: isStart ? startDate : endDate,
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
            );
            if (picked == null) return;
            setLocal(() {
              if (isStart) {
                startDate = _dateOnly(picked);
                if (endDate.isBefore(startDate)) endDate = startDate;
              } else {
                endDate = _dateOnly(picked);
              }
            });
          }

          Future<void> pickTime(bool isStart) async {
            final picked = await showTimePicker(
              context: ctx,
              initialTime: isStart ? start : end,
            );
            if (picked == null) return;
            setLocal(() {
              if (isStart) {
                start = picked;
              } else {
                end = picked;
              }
            });
          }

          return AlertDialog(
            title: Text(_t('Atur Jadwal Manual', 'Set Manual Schedule'),
                style: const TextStyle(fontSize: 16)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _pickerTile(
                    Icons.calendar_month_outlined,
                    _t('Tanggal mulai', 'Start date'),
                    _dateText(startDate),
                    () => pickDate(true),
                  ),
                  const SizedBox(height: 10),
                  _pickerTile(
                    Icons.play_circle_outline,
                    _t('Jam mulai', 'Start time'),
                    _clockText(start),
                    () => pickTime(true),
                  ),
                  const SizedBox(height: 10),
                  _pickerTile(
                    Icons.calendar_month_outlined,
                    _t('Tanggal selesai', 'End date'),
                    _dateText(endDate),
                    () => pickDate(false),
                  ),
                  const SizedBox(height: 10),
                  _pickerTile(
                    Icons.stop_circle_outlined,
                    _t('Jam selesai', 'End time'),
                    _clockText(end),
                    () => pickTime(false),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _t(
                      'Jadwal hanya berlaku pada rentang tanggal ini. Jam yang dipilih berlaku setiap hari dalam rentang tersebut; jam selesai boleh melewati tengah malam.',
                      'This schedule is limited to these dates. The selected hours apply each day in the range; the end time may pass midnight.',
                    ),
                    style: TextStyle(fontSize: 11, color: context.textSub),
                  ),
                  if (!isValid) ...[
                    const SizedBox(height: 10),
                    Text(
                      _t(
                        isDateRangeValid
                            ? 'Jam mulai dan selesai tidak boleh sama.'
                            : 'Tanggal selesai harus sama atau sesudah tanggal mulai.',
                        isDateRangeValid
                            ? 'Start and end times cannot be the same.'
                            : 'The end date must be on or after the start date.',
                      ),
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFFC62828)),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: context.softBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${_t('Tanggal', 'Dates')}: ${_dateText(startDate)} – ${_dateText(endDate)}\n${_t('Jam aktif', 'Active hours')}: ${_clockText(start)} – ${_clockText(end)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: context.accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(_t('Batal', 'Cancel')),
              ),
              TextButton(
                onPressed: isValid
                    ? () => Navigator.of(ctx).pop({
                          'tanggalMulai': _dateKey(startDate),
                          'mulai': _clockText(start),
                          'tanggalSelesai': _dateKey(endDate),
                          'selesai': _clockText(end),
                        })
                    : null,
                child: Text(_t('Simpan Jadwal', 'Save Schedule'),
                    style: TextStyle(color: isValid ? ctx.accent : null)),
              ),
            ],
          );
        },
      ),
    );

    if (result != null && mounted) {
      await _dev.setMode('manual');
      await _dev.setJadwalManual(
        tanggalMulai: result['tanggalMulai']!,
        mulai: result['mulai']!,
        tanggalSelesai: result['tanggalSelesai']!,
        selesai: result['selesai']!,
      );
    }
  }

  /// Baris yang bisa diketuk untuk membuka pemilih tanggal / jam.
  Widget _pickerTile(
      IconData icon, String label, String value, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: context.cardBg,
          border: Border.all(color: context.lineColor),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: context.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(fontSize: 11, color: context.textSub)),
                  const SizedBox(height: 1),
                  Text(value,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 18, color: context.textSub),
          ],
        ),
      ),
    );
  }

  Widget _soundPicker() {
    return Material(
      color: context.cardBg,
      borderRadius: BorderRadius.circular(16),
      elevation: 1,
      shadowColor: AppColors.shadow,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const SoundSelectionScreen()),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: context.softBg,
                  borderRadius: const BorderRadius.all(Radius.circular(13)),
                ),
                child: Icon(
                  Icons.volume_up_outlined,
                  size: 21,
                  color: context.accent,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Tr('Daftar Suara',
                    style:
                        TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              ),
              Icon(Icons.arrow_forward, size: 17, color: context.textSub),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyHistory() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.lineColor),
      ),
      child: Tr('Belum ada aktivitas',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: context.textSub)),
    );
  }

  /// Ringkasan kejadian terbaru; detailnya dibuka sebagai halaman terpisah.
  Widget _history() {
    final items = ActivityStore.instance.items;
    if (items.isEmpty) return _emptyHistory();
    final activity = items.first;
    void openDetails() => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ActivityDetailScreen(activity: activity),
          ),
        );

    return Material(
      color: context.cardBg,
      borderRadius: BorderRadius.circular(16),
      elevation: 2,
      shadowColor: AppColors.shadow,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.place_outlined, size: 17, color: context.accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Tr(
                    activity.location,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: activity.status.backgroundFor(context),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    L.t(activity.status.label),
                    style: TextStyle(
                      color: activity.status.foregroundFor(context),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _fullText(activity.time),
              style: TextStyle(color: context.textSub, fontSize: 11),
            ),
            const SizedBox(height: 8),
            Tr(
              activity.movement,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: context.textMain, fontSize: 12),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Divider(height: 1, color: context.lineColor),
            ),
            Material(
              color: context.softBg,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: openDetails,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _t('Lihat detail kejadian', 'View event details'),
                          style: TextStyle(
                            color: context.accent,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Icon(Icons.arrow_forward_rounded,
                          size: 18, color: context.accent),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool active;

  const _StatusItem({
    required this.icon,
    required this.label,
    required this.value,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: context.softBg,
          ),
          child: Icon(
            icon,
            size: 21,
            color: active ? AppColors.online : context.accent,
          ),
        ),
        const SizedBox(height: 7),
        Tr(label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: context.textSub,
            )),
        const SizedBox(height: 2),
        Tr(value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: active ? AppColors.online : context.textMain,
            )),
      ],
    );
  }
}
