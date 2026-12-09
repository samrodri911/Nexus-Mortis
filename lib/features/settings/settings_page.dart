import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/services/nexus_audio_service.dart';
import 'package:nexus_mortis/core/services/nexus_settings_service.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';
import 'package:nexus_mortis/core/utils/motion_utils.dart';
import 'package:nexus_mortis/core/widgets/archival_widgets.dart';
import 'package:nexus_mortis/game/visual/widgets/atlas_preview_widget.dart';

/// Pantalla de configuración audiovisual y preferencias de investigación.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settingsService = NexusSettingsService.instance;

    return Scaffold(
      backgroundColor: NexusColors.deskMahogany,
      body: DeskAtmosphereBackground(
        child: SafeArea(
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: const BoxDecoration(
                  color: NexusColors.deskWalnut,
                  border: Border(
                    bottom: BorderSide(color: NexusColors.deskBorder, width: 1.2),
                  ),
                ),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () {
                        NexusAudioService.instance.playSfx(NexusSfx.paper);
                        Navigator.of(context).pop();
                      },
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
                      color: NexusColors.brassBright,
                      tooltip: 'Volver',
                      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                    ),
                    const Expanded(
                      child: Text(
                        'AJUSTES DEL DESPACHO',
                        textAlign: TextAlign.center,
                        style: NexusTokens.displayMedium,
                      ),
                    ),
                    const SizedBox(width: 40),
                  ],
                ),
              ),
              Expanded(
                child: ValueListenableBuilder<NexusSettings>(
                  valueListenable: settingsService.notifier,
                  builder: (context, settings, _) {
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                      children: [
                        const Text(
                          'ACÚSTICA Y AMBIENTACIÓN SONORA',
                          style: NexusTokens.sectionOverline,
                        ),
                        const SizedBox(height: 10),
                        BrassCornerFrame(
                          backgroundColor: NexusColors.deskWalnut,
                          child: Column(
                            children: [
                              _SettingsToggleRow(
                                icon: Icons.graphic_eq_rounded,
                                title: 'Efectos de Investigación (Foley)',
                                subtitle: 'Sonidos de pluma, lacre, fichas y expedientes',
                                value: settings.sfxEnabled,
                                onChanged: (val) async {
                                  await settingsService.update(
                                    settings.copyWith(sfxEnabled: val),
                                  );
                                  if (val) {
                                    NexusAudioService.instance.playSfx(NexusSfx.confirm);
                                  }
                                },
                              ),
                              AnimatedSize(
                                duration: effectiveDuration(
                                  context,
                                  NexusTokens.animFast,
                                ),
                                curve: Curves.easeOutCubic,
                                child: settings.sfxEnabled
                                    ? SliderTheme(
                                        data: SliderTheme.of(context).copyWith(
                                          activeTrackColor: NexusColors.brassPrimary,
                                          inactiveTrackColor: NexusColors.deskAbyss,
                                          thumbColor: NexusColors.brassBright,
                                        ),
                                        child: Slider(
                                          value: settings.sfxVolume,
                                          min: 0.05,
                                          max: 1.0,
                                          onChanged: (v) =>
                                              settingsService.updateInMemory(
                                            settings.copyWith(sfxVolume: v),
                                          ),
                                          onChangeEnd: (_) {
                                            settingsService.persistCurrent();
                                            NexusAudioService.instance
                                                .playSfx(NexusSfx.select);
                                          },
                                        ),
                                      )
                                    : const SizedBox(width: double.infinity),
                              ),
                              const Divider(color: NexusColors.deskBorder, height: 18),
                              _SettingsToggleRow(
                                icon: Icons.music_note_rounded,
                                title: 'Atmósfera de Cámara Noir',
                                subtitle: 'Fondo ambiental sutil durante la deducción',
                                value: settings.bgmEnabled,
                                onChanged: (val) => settingsService.update(
                                  settings.copyWith(bgmEnabled: val),
                                ),
                              ),
                              AnimatedSize(
                                duration: effectiveDuration(
                                  context,
                                  NexusTokens.animFast,
                                ),
                                curve: Curves.easeOutCubic,
                                child: settings.bgmEnabled
                                    ? SliderTheme(
                                        data: SliderTheme.of(context).copyWith(
                                          activeTrackColor: NexusColors.brassPrimary,
                                          inactiveTrackColor: NexusColors.deskAbyss,
                                          thumbColor: NexusColors.brassBright,
                                        ),
                                        child: Slider(
                                          value: settings.bgmVolume,
                                          min: 0.05,
                                          max: 1.0,
                                          onChanged: (v) =>
                                              settingsService.updateInMemory(
                                            settings.copyWith(bgmVolume: v),
                                          ),
                                          onChangeEnd: (_) =>
                                              settingsService.persistCurrent(),
                                        ),
                                      )
                                    : const SizedBox(width: double.infinity),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 22),

                        const Text(
                          'INTERACCIÓN Y LECTURA',
                          style: NexusTokens.sectionOverline,
                        ),
                        const SizedBox(height: 10),
                        BrassCornerFrame(
                          backgroundColor: NexusColors.deskWalnut,
                          child: Column(
                            children: [
                              _SettingsToggleRow(
                                icon: Icons.vibration_rounded,
                                title: 'Respuesta Háptica Táctil',
                                subtitle: 'Vibración sutil al marcar y sellar deducciones',
                                value: settings.hapticsEnabled,
                                onChanged: (val) => settingsService.update(
                                  settings.copyWith(hapticsEnabled: val),
                                ),
                              ),
                              const Divider(color: NexusColors.deskBorder, height: 18),
                              _SettingsToggleRow(
                                icon: Icons.auto_stories_rounded,
                                title: 'Énfasis Editorial en Pistas',
                                subtitle: 'Destaca referencias espaciales en declaraciones',
                                value: settings.highlightClueKeywords,
                                onChanged: (val) => settingsService.update(
                                  settings.copyWith(highlightClueKeywords: val),
                                ),
                              ),
                              const Divider(color: NexusColors.deskBorder, height: 18),
                              _SettingsToggleRow(
                                icon: Icons.motion_photos_off_rounded,
                                title: 'Movimiento Reducido',
                                subtitle:
                                    'Simplifica animaciones, pulsos y transiciones',
                                value: settings.reducedMotion,
                                onChanged: (val) => settingsService.update(
                                  settings.copyWith(reducedMotion: val),
                                ),
                              ),
                              const Divider(color: NexusColors.deskBorder, height: 18),
                              _SettingsActionRow(
                                icon: Icons.school_rounded,
                                title: 'Repetir guía interactiva',
                                subtitle:
                                    'Muestra la guía paso a paso al abrir tu próximo expediente (sin borrar progreso)',
                                onTap: () async {
                                  NexusAudioService.instance
                                      .playSfx(NexusSfx.select);
                                  await settingsService.update(
                                    settings.copyWith(
                                      replayOnboardingRequested: true,
                                    ),
                                  );
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context)
                                    ..hideCurrentSnackBar()
                                    ..showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'La guía interactiva aparecerá al abrir tu próximo expediente.',
                                        ),
                                      ),
                                    );
                                },
                              ),
                            ],
                          ),
                        ),

                        if (kDebugMode) ...[
                          const SizedBox(height: 22),

                          const Text(
                            'ARCHIVO TÉCNICO',
                            style: NexusTokens.sectionOverline,
                          ),
                          const SizedBox(height: 10),
                          BrassCornerFrame(
                            backgroundColor: NexusColors.deskWalnut,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            child: Material(
                              color: Colors.transparent,
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: NexusColors.brassPrimary.withAlpha(28),
                                    border: Border.all(color: NexusColors.brassBurnished),
                                  ),
                                  child: const Icon(
                                    Icons.architecture_rounded,
                                    color: NexusColors.brassBright,
                                    size: 20,
                                  ),
                                ),
                                title: Text(
                                  'Catálogo Arquitectónico de Mobiliario',
                                  style: NexusTokens.dossierTitle.copyWith(fontSize: 14),
                                ),
                                subtitle: const Text(
                                  'Inspeccionar láminas de sprites y escala del plano',
                                  style: NexusTokens.bodySecondary,
                                ),
                                trailing: const Icon(
                                  Icons.chevron_right_rounded,
                                  color: NexusColors.brassPrimary,
                                ),
                                onTap: () {
                                  NexusAudioService.instance.playSfx(NexusSfx.paper);
                                  Navigator.of(context).push(
                                    buildNexusRoute(const AtlasPreviewWidget()),
                                  );
                                },
                              ),
                            ),
                          ),
                        ],

                        const SizedBox(height: 24),
                        Center(
                          child: Text(
                            'NEXUS MORTIS • v1.0.0-beta',
                            textAlign: TextAlign.center,
                            style: NexusTokens.archivalCode.copyWith(
                              color: NexusColors.textDisabled,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}



class _SettingsToggleRow extends StatelessWidget {
  const _SettingsToggleRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: NexusColors.brassPrimary.withAlpha(26),
                    border: Border.all(
                      color: NexusColors.brassBurnished.withAlpha(140),
                    ),
                  ),
                  child: Icon(icon, color: NexusColors.brassBright, size: 18),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: NexusTokens.dossierTitle.copyWith(fontSize: 14),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: NexusTokens.bodySecondary.copyWith(fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: value,
                  activeThumbColor: NexusColors.brassBright,
                  activeTrackColor: NexusColors.brassBurnished,
                  inactiveThumbColor: NexusColors.textMuted,
                  inactiveTrackColor: NexusColors.deskAbyss,
                  onChanged: onChanged,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsActionRow extends StatelessWidget {
  const _SettingsActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: NexusColors.brassPrimary.withAlpha(26),
                    border: Border.all(
                      color: NexusColors.brassBurnished.withAlpha(140),
                    ),
                  ),
                  child: Icon(icon, color: NexusColors.brassBright, size: 18),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: NexusTokens.dossierTitle.copyWith(fontSize: 14),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: NexusTokens.bodySecondary.copyWith(fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: NexusColors.brassPrimary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
