import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/services/nexus_audio_service.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';
import 'package:nexus_mortis/core/widgets/archival_widgets.dart';

/// Manual de campo interactivo que explica las reglas de deducción espacial de Nexus Mortis.
class TutorialPage extends StatefulWidget {
  const TutorialPage({super.key});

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
        'Los muebles fijos (camas, escritorios, libreros, fuentes) bloquean su celda y sirven como puntos de referencia.',
        'Los márgenes del plano indican los puntos cardinales: Norte (arriba), Sur (abajo), Oeste (izquierda) y Este (derecha).',
      ],
    ),
    _ManualChapter(
      code: 'CAPÍTULO II',
      title: 'Lectura de Pistas Espaciales',
      icon: Icons.menu_book_rounded,
      accent: NexusColors.tealBright,
      summary:
          'Cada sospechoso posee una tarjeta de declaración verificada. Analiza sus relaciones espaciales con rigor:',
      bullets: [
        '«Junto a X»: Celda adyacente ortogonalmente (arriba, abajo, izquierda o derecha) o «En diagonal junto a X».',
        '«Al norte / sur / este / oeste de X»: En esa dirección pero compartiendo la misma columna o fila exacta.',
        '«En una fila más al norte / columna más al este que X»: En cualquier celda de ese semiplano del tablero.',
      ],
    ),
    _ManualChapter(
      code: 'CAPÍTULO III',
      title: 'Marcas, Descartes y Sellado',
      icon: Icons.edit_note_rounded,
      accent: NexusColors.prussianBright,
      summary:
          'Utiliza tus instrumentos de mesa para acotar dónde pudo estar cada implicado:',
      bullets: [
        'Selecciona un sospechoso arriba y usa «Posible» para anotar sus celdas candidatas.',
        'Usa «X (Descartar)» para tachar en tinta carmín las celdas donde nadie pudo estar.',
        'Cuando un sospechoso tenga 1 única celda posible, pulsa «✓ Confirmar» para estampar su medallón y trazar Auto-X en su fila y columna.',
      ],
    ),
    _ManualChapter(
      code: 'CAPÍTULO IV',
      title: 'La Víctima y la Acusación Final',
      icon: Icons.gavel_rounded,
      accent: NexusColors.waxBright,
      summary:
          'Posicionar a todas las personas es solo la primera mitad: debes descubrir al culpable.',
      bullets: [
        'La tarjeta de la Víctima revela la clave: «La víctima estaba a solas con el asesino».',
        'Esto significa que en la habitación de la Víctima había exactamente DOS personas: la propia Víctima y el culpable.',
        'Cuando todas las posiciones sean válidas, pulsa «Resolver» para formular tu acusación oficial.',
      ],
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
                    ),
                    const Expanded(
                      child: Text(
                        'MANUAL DEL DETECTIVE',
                        textAlign: TextAlign.center,
                        style: NexusTokens.displayMedium,
                      ),
                    ),
                    const SizedBox(width: 40),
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
                          duration: NexusTokens.animFast,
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
                        onPressed: () {
                          _pageController.previousPage(
                            duration: NexusTokens.animNormal,
                            curve: NexusTokens.curveSnap,
                          );
                        },
                        child: const Text('ANTERIOR'),
                      ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () {
                        if (_currentIndex < _chapters.length - 1) {
                          _pageController.nextPage(
                            duration: NexusTokens.animNormal,
                            curve: NexusTokens.curveSnap,
                          );
                        } else {
                          NexusAudioService.instance.playSfx(NexusSfx.confirm);
                          Navigator.of(context).pop();
                        }
                      },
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
