import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';

import '../models/device_state.dart';
import '../models/sound_settings.dart';
import '../theme/app_theme.dart';
import '../widgets/icon_badge.dart';
import '../widgets/tr.dart';


class _Sound {
  final String name;
  final String note;
  final String emoji; // dipakai jika file gambar belum ada
  final String image;
  final String audio;
  const _Sound(this.name, this.note, this.emoji, this.image, this.audio);
}

/// Halaman Pemilihan Suara: pilih satu suara predator atau Mode Acak.
class SoundSelectionScreen extends StatefulWidget {
  const SoundSelectionScreen({super.key});

  @override
  State<SoundSelectionScreen> createState() => _SoundSelectionScreenState();
}

class _SoundSelectionScreenState extends State<SoundSelectionScreen> {
  final _settings = SoundSettings.instance;
  int? _playing; // suara yang sedang "diputar" untuk pratinjau
  bool _paused = false;
  late final AudioPlayer _previewPlayer;
  StreamSubscription<void>? _previewComplete;

  static const _sounds = [
    _Sound('Suara Elang', 'Paling efektif (rekomendasi)', '🦅',
        'assets/images/suara_elang.png', 'sounds/elang.mp3'),
    _Sound('Suara Burung Hantu', 'Rekomendasi', '🦉',
        'assets/images/suara_burung_hantu.png', 'sounds/burung_hantu.mp3'),
    _Sound('Suara Rubah', 'Rekomendasi', '🦊',
        'assets/images/suara_rubah.png', 'sounds/rubah.mp3'),
    _Sound('Suara Ular', 'Rekomendasi', '🐍',
        'assets/images/suara_ular.png', 'sounds/ular.mp3'),
    _Sound('Suara Anjing', 'Rekomendasi', '🐕',
        'assets/images/suara_anjing.png', 'sounds/anjing.mp3'),
  ];

  @override
  void initState() {
    super.initState();
    _previewPlayer = AudioPlayer();
    _previewComplete = _previewPlayer.onPlayerComplete.listen((_) {
      if (!mounted) return;
      setState(() {
        _playing = null;
        _paused = false;
      });
    });
  }

  Future<void> _togglePlay(int index) async {
    if (_playing == index) {
      if (_paused) {
        await _previewPlayer.resume();
      } else {
        await _previewPlayer.pause();
      }
      if (mounted) setState(() => _paused = !_paused);
      return;
    }

    await _previewPlayer.stop();
    if (!mounted) return;
    setState(() {
      _playing = index;
      _paused = false;
    });

    try {
      await _previewPlayer.play(AssetSource(_sounds[index].audio));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _playing = null;
        _paused = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pratinjau suara gagal diputar.')),
      );
    }
  }

  @override
  void dispose() {
    unawaited(_previewComplete?.cancel());
    unawaited(_previewPlayer.dispose());
    super.dispose();
  }

  Future<void> _pickRandom() async {
    await _previewPlayer.stop();
    if (!mounted) return;
    setState(() {
      _playing = null;
      _paused = false;
    });
    _settings.selectRandom();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.pageBg,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: Listenable.merge([_settings, DeviceState.instance]),
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back),
                  ),
                  const Text('Pemilihan Suara',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 16),
              _tabLabel(),
              const SizedBox(height: 20),
              for (int i = 0; i < _sounds.length; i++) _soundRow(i),
              const SizedBox(height: 28),
              _randomCard(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabLabel() {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: context.accent, width: 1.5),
          ),
        ),
        child: Tr('Daftar suara',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: context.accent)),
      ),
    );
  }

  Widget _soundRow(int i) {
    final s = _sounds[i];
    final canChooseSound = DeviceState.instance.mode == 'manual';
    final selected = canChooseSound &&
        !DeviceState.instance.soundRandom &&
        _settings.selected == i;
    final playing = _playing == i && !_paused;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: selected ? context.softBg : context.cardBg,
        elevation: 1,
        shadowColor: AppColors.shadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
              color: selected ? context.accent : context.lineColor,
              width: selected ? 1.2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: canChooseSound ? () => _settings.select(i) : null,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                _thumb(s),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.name,
                          style: TextStyle(
                              color: context.textMain,
                              fontSize: 13,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 1),
                      Text(s.note,
                          style: TextStyle(
                              color: context.textSub, fontSize: 11)),
                    ],
                  ),
                ),
                _radio(selected),
                const SizedBox(width: 8),
                InkResponse(
                  onTap: () => _togglePlay(i),
                  radius: 18,
                  child: Icon(
                    playing
                        ? Icons.pause_circle_outline
                        : Icons.play_circle_outline,
                    size: 22,
                    color: context.textMain,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _thumb(_Sound s) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(11),
        boxShadow: const [
          BoxShadow(
              color: AppColors.shadow, blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Image.asset(
          s.image,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Center(
            child: Text(s.emoji, style: const TextStyle(fontSize: 26)),
          ),
        ),
      ),
    );
  }

  Widget _radio(bool selected) {
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? context.accent : context.textMain,
          width: 1.5,
        ),
      ),
      child: selected
          ? Center(
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: context.accent,
                ),
              ),
            )
          : null,
    );
  }

  Widget _randomCard() {
    final on = DeviceState.instance.soundRandom;
    return Material(
      // Putih seperti kartu suara hewan; hijau muda hanya saat dipilih.
      color: on ? context.softBg : context.cardBg,
      elevation: 3,
      shadowColor: AppColors.shadow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: on
            ? const BorderSide(color: AppColors.online, width: 1.5)
            : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _pickRandom,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const IconBadge(icon: Icons.shuffle, radius: 16),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Tr('Mode Acak',
                        style: TextStyle(
                          color: context.textMain,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        )),
                    const SizedBox(height: 4),
                    Tr(
                      'Sistem akan memutar suara secara acak berdasarkan aturan yang telah ditentukan.',
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.5,
                        color: context.textSub,
                      ),
                    ),
                  ],
                ),
              ),
              if (on)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Icon(Icons.check_circle,
                      size: 20, color: context.accent),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
