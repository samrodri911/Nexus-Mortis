import 'package:flutter/material.dart';
import 'package:nexus_mortis/game/board/models/zone_visual_theme.dart';
import 'package:nexus_mortis/game/puzzles/models/zone_data.dart';

/// Barra interactiva y elegante de leyenda y navegación para las zonas del caso.
///
/// Permite al jugador identificar cada habitación del tablero combinando icono temático,
/// nombre completo y acento de color.
///
/// **Características clave de UX y accesibilidad**:
/// - Scroll horizontal fluido que garantiza visualización completa de nombres largos
///   (ej. «Rosaleda Victoriana», «Taller de Restauración») sin elipsis ni recortes.
/// - Área táctil ergonómica (mínimo 40px de altura) con feedback táctil.
/// - Estados visuales diferenciados: pestaña seleccionada vs no seleccionada.
/// - Auto-scroll inteligente que desplaza la pestaña activa a una posición visible
///   cuando cambia la selección.
class ZoneLegendWidget extends StatefulWidget {
  const ZoneLegendWidget({
    super.key,
    required this.zones,
    this.selectedZoneId,
    this.onZoneSelected,
  });

  final List<ZoneData> zones;
  final String? selectedZoneId;
  final ValueChanged<String>? onZoneSelected;

  @override
  State<ZoneLegendWidget> createState() => _ZoneLegendWidgetState();
}

class _ZoneLegendWidgetState extends State<ZoneLegendWidget> {
  final ScrollController _scrollController = ScrollController();
  final Map<String, GlobalKey> _tabKeys = {};
  String? _activeZoneId;

  @override
  void initState() {
    super.initState();
    _activeZoneId = widget.selectedZoneId;
    _updateKeys();
  }

  @override
  void didUpdateWidget(covariant ZoneLegendWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.zones != oldWidget.zones) {
      _updateKeys();
    }
    if (widget.selectedZoneId != oldWidget.selectedZoneId) {
      _activeZoneId = widget.selectedZoneId;
      _scrollToActiveTab();
    }
  }

  void _updateKeys() {
    for (final zone in widget.zones) {
      _tabKeys.putIfAbsent(zone.id, () => GlobalKey());
    }
  }

  void _scrollToActiveTab() {
    final activeId = _activeZoneId;
    if (activeId == null) return;

    final key = _tabKeys[activeId];
    if (key == null) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final tabContext = key.currentContext;
      if (tabContext != null) {
        Scrollable.ensureVisible(
          tabContext,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOutCubic,
          alignment: 0.5, // Centrar la pestaña en el viewport horizontal
        );
      }
    });
  }

  void _onTabTapped(String zoneId) {
    setState(() {
      _activeZoneId = (_activeZoneId == zoneId) ? null : zoneId;
    });

    widget.onZoneSelected?.call(zoneId);

    if (_activeZoneId != null) {
      _scrollToActiveTab();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.zones.isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 46),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF11131A),
        border: Border(
          top: BorderSide(color: Colors.white.withAlpha(12)),
          bottom: BorderSide(color: Colors.white.withAlpha(12)),
        ),
      ),
      child: SingleChildScrollView(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(widget.zones.length, (index) {
            final zone = widget.zones[index];
            final theme = ZoneVisualTheme.fromZoneName(zone.name, index);
            final accent = theme.accentColor;
            final isSelected = _activeZoneId == zone.id;
            final key = _tabKeys[zone.id];

            return Padding(
              key: key,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  onTap: () => _onTabTapped(zone.id),
                  borderRadius: BorderRadius.circular(8),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutQuad,
                    constraints: const BoxConstraints(
                      minHeight: 40,
                      minWidth: 44,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: isSelected ? accent.withAlpha(55) : accent.withAlpha(20),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected ? accent : accent.withAlpha(75),
                        width: isSelected ? 1.5 : 1.0,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: accent.withAlpha(45),
                                blurRadius: 6,
                                offset: const Offset(0, 1),
                              ),
                            ]
                          : null,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          theme.icon,
                          size: 14,
                          color: isSelected ? Colors.white : accent,
                        ),
                        const SizedBox(width: 6),
                        // El nombre se visualiza completo sin elipsis ni recortes silenciosos
                        Text(
                          zone.name ?? zone.id.toUpperCase(),
                          softWrap: false,
                          overflow: TextOverflow.visible,
                          style: TextStyle(
                            color: isSelected ? Colors.white : Colors.white.withAlpha(215),
                            fontSize: 12,
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                            letterSpacing: 0.25,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
