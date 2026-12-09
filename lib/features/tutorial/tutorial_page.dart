import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/services/nexus_audio_service.dart';
import 'package:nexus_mortis/core/services/nexus_settings_service.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';
import 'package:nexus_mortis/core/utils/motion_utils.dart';
import 'package:nexus_mortis/core/widgets/archival_widgets.dart';

/// Manual de campo interactivo que explica las reglas de deducción espacial de Nexus Mortis.
class TutorialPage extends StatefulWidget {
  const TutorialPage({
    super.key,
    this.onStartInteractiveGuide,
  });

  /// Callback opcional cuando se abre desde una partida activa para lanzar la
  /// guía interactiva de inmediato sin alterar el tablero ni el progreso.
  final VoidCallback? onStartInteractiveGuide;

  @override
  State<TutorialPage> createState() => _TutorialPageState();
}

class _TutorialPageState extends State<TutorialPage> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  static const List<_ManualChapter> _chapters = [
    _ManualChapter(
      code: 'CAPÍTULO I',
      title: 'El Plano Arquitectónico',
      icon: Icons.architecture_rounded,
      accent: NexusColors.brassPrimary,
      summary:
          'Cada escena del crimen es un plano visto desde arriba dividido en habitaciones delimitadas por muros continuos.',
      bullets: [
        'Como máximo una persona ocupa cada fila y cada columna del plano (regla fundamental de deducción).',
        'Los muebles fijos bloquean su celda y sirven de referencia. Toca cualquier mueble en el plano para ver su nombre exacto.',
        'La leyenda de estancias permite tocar una habitación para iluminarla sobre el plano y verificar sus límites.',
        'Los márgenes indican los puntos cardinales: Norte (arriba), Sur (abajo), Oeste (izquierda) y Este (derecha).',
      ],
    ),
    _ManualChapter(
      code: 'CAPÍTULO II',
      title: 'Lectura de Pistas Espaciales',
      icon: Icons.menu_book_rounded,
      accent: NexusColors.tealBright,
      summary:
          'Abre «PISTAS» abajo para consultar la PISTA GENERAL del caso y las declaraciones de cada sospechoso. Toca cualquier tarjeta para tacharla como revisada.',
      bullets: [
        '«PISTA GENERAL»: Regla global obligatoria de la escena (por ejemplo, habitaciones sin nadie o máximo de ocupantes).',
        '«Junto a X» / «En diagonal junto a X»: Casilla vecina ortogonal o diagonal inmediata.',
        '«Al norte / sur / este / oeste de X»: En esa dirección y misma columna o fila, a cualquier distancia; «Inmediatamente al...»: en la casilla contigua exacta (distancia 1).',
        'Pistas negativas y comparativas («no estaba en...», «en la misma fila/columna que...», «estancia distinta a la de...»): descartan zonas o ejes completos.',
      ],
    ),
    _ManualChapter(
      code: 'CAPÍTULO III',
      title: 'Marcas, Descartes y Sellado',
      icon: Icons.edit_note_rounded,
      accent: NexusColors.prussianBright,
      summary:
          'Anota hipótesis sin miedo a equivocarte: corregir marcas o levantar sellos nunca penaliza tu puntuación.',
      bullets: [
        'Selecciona un sospechoso arriba (tocarlo de nuevo deselecciona) y usa «Posible» para anotar una o varias celdas, incluso compartiendo celda entre varios sospechosos.',
        '«X» manual (tinta carmesí): borra candidatos existentes en esa celda y bloquea nuevos hasta quitarla; «Deshacer» y «Limpiar» permiten corregir.',
        'Cuando un sospechoso tenga 1 única celda candidata, pulsa «Confirmar» para sellar su medallón y trazar «Auto-X» en grafito en su fila y columna.',
        'Diferencia clave: la Auto-X oculta temporalmente notas de otros sospechosos; si pulsas «Deshacer» en Confirmación, el sello se levanta gratis y tus notas vuelven.',
      ],
    ),
    _ManualChapter(
      code: 'CAPÍTULO IV',
      title: 'La Víctima y la Acusación Final',
      icon: Icons.gavel_rounded,
      accent: NexusColors.waxBright,
      summary:
          'Posicionar a todas las personas (incluida la Víctima) es la primera mitad; luego deberás acusar al culpable.',
      bullets: [
        'La Víctima también debe ubicarse y confirmarse en el tablero: deduce su posición por descarte de filas/columnas libres y la PISTA GENERAL.',
        'Su tarjeta indica la clave: «La víctima estaba a solas con el asesino» — en su habitación solo había DOS personas: la Víctima y el culpable.',
        'Cuando todos estén confirmados, pulsa «Resolver» arriba para acusar al asesino. Solo los envíos erróneos cuentan como error.',
      ],
    ),
    _ManualChapter(
      code: 'CAPÍTULO V',
      title: 'Ayudas, Calificación y Progreso',
      icon: Icons.workspace_premium_rounded,
      accent: NexusColors.brassBright,
      summary:
          'Administra tus monedas con el informador y desbloquea nuevos expedientes en cadena.',
      bullets: [
        'Panel «AYUDAS»: Suave (25), Media (50) y Revelar (100 monedas) destacan pistas o zonas en el tablero. Si no aporta información nueva, no se cobra.',
        'Calificación por caso: 3★ (0 ayudas y 0 errores), 2★ (hasta 1 ayuda y 2 errores) y 1★ (resuelto con más ayudas o errores). El tiempo no penaliza.',
        'Inicias con 200 monedas y obtienes recompensas al completar casos (+50 a +200) y al desbloquear condecoraciones (+25 o +50). Resolver cada expediente desbloquea el siguiente.',
      ],
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _activateInteractiveGuide() async {
    NexusAudioService.instance.playSfx(NexusSfx.confirm);
    final callback = widget.onStartInteractiveGuide;
    if (callback != null) {
      Navigator.of(context).pop();
      callback();
      return;
    }

    final service = NexusSettingsService.instance;
    await service.update(
      service.current.copyWith(replayOnboardingRequested: true),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'La guía interactiva aparecerá al abrir tu próximo expediente.',
          ),
        ),
      );
  }

  void _goToPage(int target) {
    if (isReducedMotion(context)) {
      _pageController.jumpToPage(target);
    } else {
      _pageController.animateToPage(
        target,
        duration: NexusTokens.animNormal,
        curve: NexusTokens.curveSnap,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final animFast = effectiveDuration(context, NexusTokens.animFast);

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
                      tooltip: 'Cerrar manual',
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                    ),
                    const Expanded(
                      child: Text(
                        'MANUAL DEL DETECTIVE',
                        textAlign: TextAlign.center,
                        style: NexusTokens.displayMedium,
                      ),
                    ),
                    const SizedBox(width: 44),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _chapters.length,
                  onPageChanged: (idx) {
                    NexusAudioService.instance.playSfx(NexusSfx.paper, haptic: false);
                    setState(() => _currentIndex = idx);
                  },
                  itemBuilder: (context, index) {
                    final chapter = _chapters[index];
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                      child: BrassCornerFrame(
                        backgroundColor: NexusColors.deskWalnut,
                        accentColor: chapter.accent,
                        padding: const EdgeInsets.all(20),
                        shadows: NexusTokens.shadowDossier,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                WaxSealBadge(
                                  size: 46,
                                  color: chapter.accent == NexusColors.waxBright
                                      ? NexusColors.waxCrimson
                                      : NexusColors.deskLeather,
                                  rimColor: chapter.accent,
                                  icon: chapter.icon,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        chapter.code,
                                        style: NexusTokens.archivalCode.copyWith(
                                          color: chapter.accent,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        chapter.title,
                                        style: NexusTokens.displayMedium.copyWith(
                                          fontSize: 19,
                                          letterSpacing: 0.6,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: NexusColors.parchmentBase,
                                borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
                                border: Border.all(color: NexusColors.parchmentShadow),
                              ),
                              child: Text(
                                chapter.summary,
                                style: NexusTokens.bodyPrimary.copyWith(
                                  color: NexusColors.inkCharcoal,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            ...chapter.bullets.asMap().entries.map((entry) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      margin: const EdgeInsets.only(top: 2),
                                      width: 22,
                                      height: 22,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: chapter.accent.withAlpha(38),
                                        border: Border.all(color: chapter.accent),
                                      ),
                                      child: Center(
                                        child: Text(
                                          '${entry.key + 1}',
                                          style: TextStyle(
                                            color: chapter.accent,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        entry.value,
                                        style: NexusTokens.bodyPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: OutlinedButton.icon(
                                onPressed: _activateInteractiveGuide,
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(44, 44),
                                  foregroundColor: NexusColors.brassBright,
                                  side: const BorderSide(
                                    color: NexusColors.brassBurnished,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.play_circle_outline_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  widget.onStartInteractiveGuide != null
                                      ? 'Iniciar guía en este tablero'
                                      : 'Activar guía al abrir expediente',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: Row(
                  children: [
                    Row(
                      children: List.generate(_chapters.length, (idx) {
                        final active = idx == _currentIndex;
                        return AnimatedContainer(
                          duration: animFast,
                          margin: const EdgeInsets.only(right: 6),
                          width: active ? 22 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: active
                                ? NexusColors.brassPrimary
                                : NexusColors.deskBorder,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        );
                      }),
                    ),
                    const Spacer(),
                    if (_currentIndex > 0)
                      TextButton(
                        onPressed: () => _goToPage(_currentIndex - 1),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(44, 44),
                        ),
                        child: const Text('ANTERIOR'),
                      ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () {
                        if (_currentIndex < _chapters.length - 1) {
                          _goToPage(_currentIndex + 1);
                        } else {
                          NexusAudioService.instance.playSfx(NexusSfx.confirm);
                          Navigator.of(context).pop();
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(44, 44),
                      ),
                      child: Text(
                        _currentIndex < _chapters.length - 1 ? 'SIGUIENTE' : 'ENTENDIDO',
                      ),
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
}

class _ManualChapter {
  const _ManualChapter({
    required this.code,
    required this.title,
    required this.icon,
    required this.accent,
    required this.summary,
    required this.bullets,
  });

  final String code;
  final String title;
  final IconData icon;
  final Color accent;
  final String summary;
  final List<String> bullets;
}
