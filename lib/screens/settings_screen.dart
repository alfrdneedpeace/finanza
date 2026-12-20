import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import '../theme/app_theme.dart';
import '../widgets/soft_card.dart';

/// Pengaturan: Tampilan (tema) dan Tentang.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.mode, required this.onChanged});
  final ValueListenable<ThemeMode> mode;
  final ValueChanged<ThemeMode> onChanged;

  static const _options = [
    (ThemeMode.light, 'Light Mode', Icons.light_mode_outlined),
    (ThemeMode.dark, 'Dark Mode', Icons.dark_mode_outlined),
    (ThemeMode.system, 'System Default', Icons.brightness_auto_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Pengaturan',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
          _title('Tampilan'),
          SoftCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: ValueListenableBuilder<ThemeMode>(
              valueListenable: mode,
              builder: (_, current, __) => Column(
                children: [
                  for (final (m, label, icon) in _options)
                    _inkTile(
                      ListTile(
                        key: Key('theme-${m.name}'),
                        leading: Icon(icon),
                        title: Text(label),
                        trailing: current == m
                            ? const Icon(Icons.check, color: AppTheme.emerald)
                            : null,
                        onTap: () => onChanged(m),
                      ),
                    ),
                ],
              ),
            ),
          ),
          _title('Tentang'),
          SoftCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: _inkTile(
              ListTile(
                key: const Key('about-tile'),
                leading: const Icon(Icons.info_outline),
                title: const Text('Tentang Finanza'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// ListTile di dalam kartu berlatar warna: beri Material transparan sendiri
  /// agar ripple terlihat (di atas latar kartu) dan tidak memicu error Flutter.
  static Widget _inkTile(Widget tile) => Material(
        type: MaterialType.transparency,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(20),
        child: tile,
      );

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 10),
        child: Text(t,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      );
}

/// Halaman Tentang: hanya menampilkan nama aplikasi.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: const Text('Tentang Finanza',
              style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        body: const Center(
          child: Text('Finanza',
              style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
        ),
      );
}
