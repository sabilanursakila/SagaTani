import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/app_settings.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../utils/l10n.dart';
import '../utils/validators.dart';
import '../widgets/gradient_button.dart';
import '../widgets/saga_logo.dart';
import 'main_shell.dart';
import 'onboarding_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _remember = true;
  bool _obscure = true;
  bool _loading = false;

  // Warna gradasi header mode terang (gelap -> terang)
  static const _dark = Color(0xFF0B5B3B);
  static const _mid = Color(0xFF4FA36A);
  static const _light = Color(0xFFE8F5E9);

  // ---------- Warna yang mengikuti tema aplikasi (terang / gelap) ----------
  bool get _isDark => context.isDark;
  Color get _pageBg => _isDark ? AppPalette.darkBg : Colors.white;
  Color? get _textColor => _isDark ? AppPalette.darkText : null;
  Color get _fieldBg => _isDark ? AppPalette.darkCard : Colors.white;
  Color get _hintColor => _isDark ? AppPalette.darkMuted : AppColors.textDark;
  Color get _iconColor => _isDark ? AppPalette.darkMuted : AppColors.textDark;
  Color get _borderColor => _isDark ? AppPalette.darkLine : AppColors.border;
  Color get _titleColor => _isDark ? AppPalette.darkAccent : AppColors.primary;
  Color get _linkColor => _isDark ? AppPalette.darkAccent : AppColors.link;

  List<Color> get _frontColors => _isDark
      ? const [Color(0xFF0B5B3B), Color(0xFF14432E), AppPalette.darkBg]
      : const [_dark, _mid, _light];

  List<Color> get _backColors => _isDark
      ? const [Color(0xFF1B4D36), Color(0xFF2F6A4A)]
      : const [Color(0xFF2E7D4F), Color(0xFFA5D6A7)];

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  /// Menerjemahkan pesan error dari Validators sesuai bahasa terpilih.
  String? _tr(String? message) => message == null ? null : L.t(message);

  /// Teks dua bahasa langsung di tempat (untuk pesan yang tidak ada di kamus).
  String _t(String id, String en) => AppSettings.instance.isEnglish ? en : id;

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _forgotPassword() async {
    final emailCtrl = TextEditingController(
      text: _emailCtrl.text.trim().contains('@') ? _emailCtrl.text.trim() : '',
    );
    var sending = false;
    var sent = false;
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(_t('Lupa password?', 'Forgot password?')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_t(
                'Masukkan email aktif untuk menerima tautan pemulihan.',
                'Enter an active email address to receive a recovery link.',
              )),
              const SizedBox(height: 12),
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: L.t('Email'),
                  errorText: errorText,
                ),
                onChanged: (_) {
                  if (errorText != null) {
                    setDialogState(() => errorText = null);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: sending ? null : () => Navigator.pop(dialogContext),
              child: Text(L.t('Batal')),
            ),
            TextButton(
              onPressed: sending
                  ? null
                  : () async {
                      final email = emailCtrl.text.trim();
                      if (!email.contains('@')) {
                        setDialogState(() => errorText = _t(
                              'Masukkan alamat email, bukan username atau nomor HP.',
                              'Enter an email address, not a username or phone number.',
                            ));
                        return;
                      }
                      setDialogState(() {
                        sending = true;
                        errorText = null;
                      });
                      try {
                        await AuthService.instance.sendPasswordReset(email);
                        sent = true;
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext);
                        }
                      } on AuthFailure catch (e) {
                        if (dialogContext.mounted) {
                          setDialogState(() {
                            errorText = e.message;
                            sending = false;
                          });
                        }
                      } catch (_) {
                        if (dialogContext.mounted) {
                          setDialogState(() {
                            errorText = _t(
                              'Gagal mengirim email pemulihan. Periksa koneksi lalu coba lagi.',
                              'Could not send the recovery email. Check your connection and try again.',
                            );
                            sending = false;
                          });
                        }
                      }
                    },
              child: sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(_t('Kirim tautan', 'Send link')),
            ),
          ],
        ),
      ),
    );

    emailCtrl.dispose();
    if (sent && mounted) {
      _snack(_t(
        'Tautan pemulihan sudah dikirim. Periksa kotak masuk email.',
        'The recovery link was sent. Check your email inbox.',
      ));
    }
  }

  Future<void> _login() async {
    // Berhenti di sini jika ada isian yang belum valid (pesan error tampil).
    if (!_formKey.currentState!.validate()) return;
    if (_loading) return;
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);

    try {
      await AuthService.instance.login(_emailCtrl.text, _passCtrl.text);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const MainShell()),
      );
    } on AuthFailure catch (e) {
      if (!mounted) return;
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _back() {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
    } else {
      nav.pushReplacement(
        MaterialPageRoute(builder: (_) => const OnboardingScreen()),
      );
    }
  }

  InputDecoration _decoration(String hint, IconData icon, {Widget? suffix}) {
    OutlineInputBorder outline(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color),
        );
    const red = Color(0xFFC62828);
    return InputDecoration(
      fillColor: _fieldBg,
      filled: true,
      hintText: L.t(hint),
      hintStyle: TextStyle(fontSize: 12, color: _hintColor),
      prefixIcon: Icon(icon, size: 20, color: _iconColor),
      suffixIcon: suffix,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(vertical: 14),
      errorStyle: const TextStyle(fontSize: 10, color: red, height: 1.2),
      errorMaxLines: 2,
      enabledBorder: outline(_borderColor),
      focusedBorder: outline(_titleColor),
      errorBorder: outline(red),
      focusedErrorBorder: outline(red),
    );
  }

  /// Hiasan rumput di bagian bawah; digelapkan di mode gelap.
  Widget _grass() {
    final image = Image.asset(
      'assets/images/grass.png',
      width: double.infinity,
      fit: BoxFit.fitWidth,
      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
    );
    if (!_isDark) return image;
    return ColorFiltered(
      colorFilter: const ColorFilter.mode(Color(0xB30F1713), BlendMode.srcATop),
      child: image,
    );
  }

  /// Header 2 lapis: lapisan belakang (hijau bergradasi) dan lapisan depan
  /// (gradasi hijau tua di atas, menyatu dengan latar halaman di bawah).
  Widget _header() {
    return Stack(
      children: [
        // Lapisan belakang
        Positioned.fill(
          child: ClipPath(
            clipper: _BackWaveClipper(),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: _backColors,
                ),
              ),
            ),
          ),
        ),
        // Lapisan depan + isi header
        Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: ClipPath(
            clipper: _HeaderWaveClipper(),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.only(bottom: 48),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: _frontColors,
                  stops: const [0.0, 0.22, 0.5],
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 4, top: 4),
                        child: IconButton(
                          onPressed: _back,
                          icon:
                              const Icon(Icons.arrow_back, color: Colors.white),
                        ),
                      ),
                    ),
                    const SagaLogo(size: 72),
                    const SizedBox(height: 6),
                    Text(
                      L.t('SAGA TANI'),
                      style: TextStyle(
                        color: _titleColor,
                        fontSize: 28,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      L.t('Masa Depan Pertanian, Bersama'),
                      style: TextStyle(
                        fontSize: 11,
                        color: _titleColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Dibangun ulang otomatis saat bahasa atau tema diganti.
    return AnimatedBuilder(
      animation: AppSettings.instance,
      builder: (context, _) => AnnotatedRegion<SystemUiOverlayStyle>(
        // Ikon status bar (jam, baterai) putih agar terbaca di atas hijau tua
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: _pageBg,
          body: Container(
            width: double.infinity,
            height: double.infinity,
            color: _pageBg,
            child: Stack(
              children: [
                // Hiasan rumput di bawah (assets/images/grass.png, opsional)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: _grass(),
                ),
                SingleChildScrollView(
                  child: Column(
                    children: [
                      _header(),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Form(
                          key: _formKey,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          child: Column(
                            children: [
                              Text(
                                L.t('Masuk Untuk Melanjutkan'),
                                style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: _textColor),
                              ),
                              const SizedBox(height: 18),
                              TextFormField(
                                controller: _emailCtrl,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                validator: (v) => _tr(Validators.loginId(v)),
                                style:
                                    TextStyle(fontSize: 12, color: _textColor),
                                decoration: _decoration('Email atau Username',
                                    Icons.person_outline),
                              ),
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: _passCtrl,
                                obscureText: _obscure,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _login(),
                                validator: (v) =>
                                    _tr(Validators.loginPassword(v)),
                                style:
                                    TextStyle(fontSize: 12, color: _textColor),
                                decoration: _decoration(
                                  'Password',
                                  Icons.lock_outline,
                                  suffix: IconButton(
                                    iconSize: 18,
                                    color: _iconColor,
                                    icon: Icon(_obscure
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined),
                                    onPressed: () =>
                                        setState(() => _obscure = !_obscure),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: Checkbox(
                                      value: _remember,
                                      activeColor: _titleColor,
                                      side: BorderSide(color: _borderColor),
                                      onChanged: (v) => setState(
                                          () => _remember = v ?? false),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(L.t('Ingat saya'),
                                      style: TextStyle(
                                          fontSize: 11, color: _textColor)),
                                  const Spacer(),
                                  GestureDetector(
                                    onTap: _forgotPassword,
                                    child: Text(
                                      L.t('Lupa password?'),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: _linkColor,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              GradientButton(
                                label: L.t('Masuk'),
                                onPressed: _login,
                              ),
                              const SizedBox(height: 14),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(L.t('Belum punya akun ? '),
                                      style: TextStyle(
                                          fontSize: 10,
                                          color: _isDark
                                              ? AppPalette.darkMuted
                                              : AppColors.textMuted)),
                                  GestureDetector(
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                          builder: (_) =>
                                              const RegisterScreen()),
                                    ),
                                    child: Text(
                                      L.t('Daftar sekarang'),
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: _linkColor,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 60),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Gelombang lapisan depan: turun di kiri, naik di kanan.
class _HeaderWaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path()..lineTo(0, size.height - 28);
    path.quadraticBezierTo(
      size.width * 0.28,
      size.height + 6,
      size.width * 0.55,
      size.height - 22,
    );
    path.quadraticBezierTo(
      size.width * 0.82,
      size.height - 48,
      size.width,
      size.height - 20,
    );
    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// Gelombang lapisan belakang: bentuknya berlawanan sehingga terlihat
/// sebagai pinggiran hijau di bawah lapisan depan.
class _BackWaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path()..lineTo(0, size.height - 34);
    path.quadraticBezierTo(
      size.width * 0.25,
      size.height - 62,
      size.width * 0.5,
      size.height - 30,
    );
    path.quadraticBezierTo(
      size.width * 0.78,
      size.height + 4,
      size.width,
      size.height - 12,
    );
    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
