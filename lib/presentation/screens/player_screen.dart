import 'package:coach_app/config/constants/environment.dart';
import 'package:coach_app/infrastructure/services/dashboard_service.dart';
import 'package:coach_app/infrastructure/services/jugador_api_service.dart';
import 'package:coach_app/infrastructure/services/mi_perfil_service.dart';
import 'package:coach_app/presentation/providers/profile_incomplete_provider.dart';
import 'package:coach_app/presentation/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

class PlayerScreen extends StatefulWidget {
  static const String name = '/player_screen';
  const PlayerScreen({super.key});

  @override
  State<PlayerScreen> createState() => _PlayerScreenPageState();
}

class _PlayerScreenPageState extends State<PlayerScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, _) {
        if (ref.watch(openProfileDrawerProvider)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            ref.read(openProfileDrawerProvider.notifier).state = false;
            _scaffoldKey.currentState?.openEndDrawer();
          });
        }
        return SafeArea(
          top: false,
          child: Scaffold(
            key: _scaffoldKey,
            backgroundColor: const Color.fromRGBO(249, 248, 247, 1),
            appBar: const CustomAppbar(title: 'Jugador'),
            endDrawer: const ProfileDrawer(),
            bottomNavigationBar: const CustomBottomAppbar(),
            floatingActionButton: const CustomFloatingActionButton(),
            floatingActionButtonLocation:
                FloatingActionButtonLocation.centerDocked,
            body: const _PlayerScreen(),
          ),
        );
      },
    );
  }
}

class _PlayerScreen extends ConsumerStatefulWidget {
  const _PlayerScreen();

  @override
  ConsumerState<_PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<_PlayerScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkProfileIncomplete();
    });
  }

  void _checkProfileIncomplete() {
    if (ref.read(showProfileIncompleteModalProvider)) {
      ref.read(showProfileIncompleteModalProvider.notifier).state = false;
      if (!context.mounted) return;
      CustomModal.showProfileIncomplete(
        context: context,
        onCompleteProfile: () => context.push('/new_player_screen'),
        onSkip: () {},
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileComplete = ref.watch(currentUserProfileCompleteProvider);
    final displayName = ref.watch(currentUserDisplayNameProvider).trim();
    final miPerfilData = ref.watch(miPerfilProvider).valueOrNull;
    final dashboardAsync = ref.watch(jugadorDashboardProvider);
    final partidosAsync = ref.watch(jugadorPartidosPasadosProvider);
    final dashboardValue = dashboardAsync.valueOrNull;
    final jugadorMap = _dashboardJugador(dashboardValue);
    String? jugadorName;
    if (jugadorMap != null) {
      jugadorName =
          (jugadorMap['nombre_completo'] ??
                  _joinNameParts(jugadorMap) ??
                  jugadorMap['nombre'])
              ?.toString();
    }
    final dashboardData = dashboardValue;
    final resolvedName =
        (jugadorName ?? '').trim().isNotEmpty
            ? jugadorName!.trim()
            : (displayName.isNotEmpty && displayName != 'Usuario'
                ? displayName
                : 'Jugador');
    final photoUrl = _resolvePlayerPhotoUrl(
      dashboardData: dashboardData,
      miPerfilData: miPerfilData,
    );
    final dorsal = _extractText(jugadorMap, const [
      'dorsal',
      'numero',
      'numero_camiseta',
    ]);
    final categoria = _dashboardCategoria(dashboardData);
    final equipo = _dashboardEquipo(dashboardData);
    final asistencia = _dashboardAttendancePercent(dashboardData);
    final latestResults =
        profileComplete
            ? _extractLatestResults(partidosAsync.valueOrNull).take(3).toList()
            : const <_PlayerResult>[];

    return Stack(
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 112),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(leading: const Icon(Icons.calendar_month), title: const Text('Planificación semanal'), onTap: () => context.push('/weekly_planning')),
              if (!profileComplete)
                _ProfileIncompleteBanner(
                  onCompleteProfile: () => context.push('/new_player_screen'),
                  onDismiss: () {
                    ref
                        .read(showProfileIncompleteModalProvider.notifier)
                        .state = false;
                  },
                ),
              if (!profileComplete) const SizedBox(height: 18),

              _PlayerProfileCard(
                name: resolvedName,
                photoUrl: photoUrl,
                dorsal: dorsal,
                category: categoria,
                team: equipo,
              ),

              const SizedBox(height: 30),
              const _SectionTitle('Rendimiento'),
              const SizedBox(height: 14),
              _PerformanceCard(
                attendance: asistencia,
                isLoading: dashboardAsync.isLoading,
                onTap: () => context.push('/assistance_screen'),
              ),
              const SizedBox(height: 14),
              const _PhysicalMetricsCard(),

              const SizedBox(height: 30),
              const _SectionTitle('Próximo encuentro'),
              const SizedBox(height: 14),
              _NextMatchCard(
                isPreview: !profileComplete,
                dashboardData: dashboardData,
              ),

              if (latestResults.isNotEmpty) ...[
                const SizedBox(height: 30),
                _LatestResultsSection(results: latestResults),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfileIncompleteBanner extends StatelessWidget {
  const _ProfileIncompleteBanner({
    required this.onCompleteProfile,
    required this.onDismiss,
  });

  final VoidCallback onCompleteProfile;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color.fromRGBO(224, 214, 200, 1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFFD94929).withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.star_rounded,
              color: Color(0xFFD94929),
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Casi estas listo',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0B1926),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Completa tu perfil para desbloquear toda la experiencia.',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    color: const Color(0xFF6B7280),
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: onCompleteProfile,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 2,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Completar ahora',
                          style: GoogleFonts.inter(
                            color: const Color(0xFFD94929),
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: Color(0xFFD94929),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onDismiss,
            icon: const Icon(Icons.close_rounded, size: 18),
            color: const Color(0xFF9CA3AF),
            splashRadius: 18,
            tooltip: 'Ocultar',
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════
//  HELPERS
// ══════════════════════════════════════════════════════════

Map<String, dynamic>? _dashboardJugador(Map<String, dynamic>? d) {
  if (d == null) return null;
  final raw = d['jugador'] ?? d['player'];
  if (raw is Map) return Map<String, dynamic>.from(raw);
  return null;
}

String? _extractText(Map<String, dynamic>? source, List<String> keys) {
  if (source == null) return null;
  for (final key in keys) {
    final value = source[key];
    final text = value?.toString().trim();
    if (text != null && text.isNotEmpty && text.toLowerCase() != 'null') {
      return text;
    }
  }
  return null;
}

String? _joinNameParts(Map<String, dynamic> source) {
  final nombre = source['nombre']?.toString().trim() ?? '';
  final apellido = source['apellido']?.toString().trim() ?? '';
  final fullName = [
    nombre,
    apellido,
  ].where((part) => part.isNotEmpty).join(' ');
  return fullName.isEmpty ? null : fullName;
}

String? _dashboardCategoria(Map<String, dynamic>? d) {
  if (d == null) return null;
  final rawEq = d['equipo_actual'] ?? d['equipo'];
  if (rawEq is Map) {
    final eq = Map<String, dynamic>.from(rawEq);
    return _extractText(eq, const [
      'categoria',
      'categoria_nombre',
      'nombre_categoria',
    ]);
  }
  return _extractText(d, const ['categoria', 'categoria_nombre']);
}

String? _dashboardEquipo(Map<String, dynamic>? d) {
  if (d == null) return null;
  final rawEq = d['equipo_actual'] ?? d['equipo'];
  if (rawEq is Map) {
    final eq = Map<String, dynamic>.from(rawEq);
    return _extractText(eq, const ['nombre', 'equipo', 'nombre_equipo']);
  }
  return _extractText(d, const ['equipo', 'equipo_nombre']);
}

int? _dashboardAttendancePercent(Map<String, dynamic>? d) {
  if (d == null) return null;
  final asistencia = d['asistencia'];
  if (asistencia is num) return asistencia.round();
  if (asistencia is Map) {
    final map = Map<String, dynamic>.from(asistencia);
    final raw =
        map['porcentaje'] ??
        map['porcentaje_asistencia'] ??
        map['asistencia_porcentaje'];
    if (raw is num) return raw.round();
    return int.tryParse(raw?.toString().replaceAll('%', '').trim() ?? '');
  }
  final raw = d['porcentaje_asistencia'] ?? d['asistencia_porcentaje'];
  if (raw is num) return raw.round();
  return int.tryParse(raw?.toString().replaceAll('%', '').trim() ?? '');
}

_NextMatchData _nextMatchData(Map<String, dynamic>? d) {
  if (d == null) return const _NextMatchData();
  final raw =
      d['proximo_encuentro'] ??
      d['proximo_partido'] ??
      d['proximo_entrenamiento'];
  if (raw is! Map) return const _NextMatchData();
  final m = Map<String, dynamic>.from(raw);
  final equipo =
      d['equipo_actual'] is Map
          ? Map<String, dynamic>.from(d['equipo_actual'] as Map)
          : d['equipo'] is Map
          ? Map<String, dynamic>.from(d['equipo'] as Map)
          : const <String, dynamic>{};
  final local = m['equipo_local'];
  final visitante = m['equipo_visitante'];
  final localMap = local is Map ? Map<String, dynamic>.from(local) : null;
  final visitanteMap =
      visitante is Map ? Map<String, dynamic>.from(visitante) : null;
  final esLocal = m['es_local'];
  final condicion =
      _extractText(m, const ['condicion', 'localia', 'tipo_localia']) ??
      (esLocal is bool ? (esLocal ? 'Local' : 'Visitante') : null);
  final equipoPropio =
      _extractText(equipo, const ['nombre', 'equipo', 'nombre_equipo']) ??
      _extractText(m, const ['equipo_propio', 'equipo_nombre']);
  final rival =
      _extractText(m, const [
        'rival',
        'rival_nombre',
        'equipo_rival',
        'oponente',
      ]) ??
      _extractText(esLocal == true ? visitanteMap : localMap, const [
        'nombre',
        'equipo',
        'nombre_equipo',
      ]);

  return _NextMatchData(
    evento: _extractText(m, const [
      'evento',
      'titulo',
      'nombre',
      'competencia',
    ]),
    fecha: _extractText(m, const ['fecha']),
    hora: _extractText(m, const ['hora', 'hora_inicio']),
    lugar: _extractText(m, const ['lugar', 'cancha', 'estadio']),
    equipoPropio: equipoPropio,
    rival: rival,
    condicion: condicion,
  );
}

List<_PlayerResult> _extractLatestResults(Map<String, dynamic>? data) {
  if (data == null) return const [];
  final source = _firstNonEmptyList(data, const [
    'items',
    'partidos',
    'resultados',
    'ultimos_resultados',
  ]);
  if (source is! List) return const [];

  final results = <_PlayerResult>[];
  for (final item in source) {
    if (item is! Map) continue;
    final row = Map<String, dynamic>.from(item);

    final estadoRaw =
        row['resultado'] ??
        row['estado_resultado'] ??
        row['resultado_propio'] ??
        row['estado'];
    final estado = estadoRaw?.toString().toUpperCase();
    if (estado == null ||
        (!estado.contains('GAN') &&
            !estado.contains('VICTOR') &&
            !estado.contains('EMP') &&
            !estado.contains('PER') &&
            !estado.contains('DER'))) {
      continue;
    }

    final golesPropio = _extractInt(row, const [
      'goles_propio',
      'goles_favor',
      'marcador_propio',
      'propio',
    ]);
    final golesRival = _extractInt(row, const [
      'goles_rival',
      'goles_contra',
      'marcador_rival',
      'rival',
    ]);
    final marcador =
        row['marcador'] is Map
            ? Map<String, dynamic>.from(row['marcador'] as Map)
            : null;
    final golesPropioFinal =
        golesPropio ??
        _extractInt(marcador, const ['propio', 'favor', 'equipo_propio']);
    final golesRivalFinal =
        golesRival ??
        _extractInt(marcador, const ['rival', 'contra', 'equipo_rival']);

    results.add(
      _PlayerResult(
        result: estado,
        score:
            golesPropioFinal != null && golesRivalFinal != null
                ? '$golesPropioFinal-$golesRivalFinal'
                : null,
      ),
    );
  }
  return results;
}

List<dynamic>? _firstNonEmptyList(
  Map<String, dynamic> data,
  List<String> keys,
) {
  List<dynamic>? fallback;
  for (final key in keys) {
    final value = data[key];
    if (value is List) {
      if (value.isNotEmpty) return value;
      fallback ??= value;
    }
  }
  return fallback;
}

int? _extractInt(Map<String, dynamic>? source, List<String> keys) {
  if (source == null) return null;
  for (final key in keys) {
    final value = source[key];
    if (value is num) return value.toInt();
    final parsed = int.tryParse(value?.toString() ?? '');
    if (parsed != null) return parsed;
  }
  return null;
}

class _PlayerResult {
  const _PlayerResult({required this.result, this.score});

  final String result;
  final String? score;

  bool get isWin => result.contains('GAN') || result.contains('VICTOR');
  bool get isDraw => result.contains('EMP');
  bool get isLoss => result.contains('PER') || result.contains('DER');

  String get letter {
    if (isWin) return 'V';
    if (isDraw) return 'E';
    if (isLoss) return 'D';
    return '-';
  }

  String get label {
    if (isWin) return 'Victoria';
    if (isDraw) return 'Empate';
    if (isLoss) return 'Derrota';
    return 'Resultado';
  }

  Color get color {
    if (isWin) return const Color.fromRGBO(79, 166, 38, 1);
    if (isDraw) return const Color(0xFF34495E);
    if (isLoss) return const Color(0xFFD94929);
    return const Color(0xFFD94929);
  }
}

// ══════════════════════════════════════════════════════════
//  WIDGETS
// ══════════════════════════════════════════════════════════

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: GoogleFonts.beVietnamPro(
        color: const Color(0xFF34495E),
        fontSize: 21,
        fontWeight: FontWeight.w900,
        letterSpacing: -0.3,
        height: 1,
      ),
    );
  }
}

/// Card de perfil del jugador con foto y nombre.
class _PlayerProfileCard extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final String? dorsal;
  final String? category;
  final String? team;

  const _PlayerProfileCard({
    required this.name,
    this.photoUrl,
    this.dorsal,
    this.category,
    this.team,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 118,
                height: 118,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.14),
                      blurRadius: 18,
                      offset: const Offset(0, 9),
                    ),
                  ],
                ),
                child: ClipOval(
                  child:
                      (photoUrl ?? '').isNotEmpty
                          ? Image.network(
                            photoUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _initialsAvatar(name),
                          )
                          : _initialsAvatar(name),
                ),
              ),
              if ((dorsal ?? '').isNotEmpty)
                Positioned(
                  right: -2,
                  bottom: 2,
                  child: Container(
                    width: 42,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color.fromRGBO(19, 124, 8, 1),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.18),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Text(
                      dorsal!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.beVietnamPro(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            name,
            style: GoogleFonts.beVietnamPro(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: const Color(0xFF9F1F0A),
              letterSpacing: -0.6,
              height: 1.05,
            ),
            textAlign: TextAlign.center,
          ),
          if ((team ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            _PlayerInfoPill(
              text: team!,
              background: const Color.fromRGBO(217, 73, 41, 0.13),
              foreground: const Color(0xFF9F1F0A),
            ),
          ],
          if ((category ?? '').isNotEmpty) ...[
            const SizedBox(height: 6),
            _PlayerInfoPill(
              text: 'Cat. $category',
              background: const Color.fromRGBO(139, 230, 112, 1),
              foreground: const Color.fromRGBO(27, 100, 18, 1),
              showDot: true,
            ),
          ],
        ],
      ),
    );
  }

  static String _initialsFromName(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'JG';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  static Widget _initialsAvatar(String name) {
    return Container(
      color: const Color.fromRGBO(214, 229, 239, 1),
      alignment: Alignment.center,
      child: Text(
        _initialsFromName(name),
        style: GoogleFonts.inter(
          fontSize: 34,
          fontWeight: FontWeight.w800,
          color: const Color(0xFF22423A),
        ),
      ),
    );
  }
}

class _PlayerInfoPill extends StatelessWidget {
  const _PlayerInfoPill({
    required this.text,
    required this.background,
    required this.foreground,
    this.showDot = false,
  });

  final String text;
  final Color background;
  final Color foreground;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 240),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: foreground,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              text.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: FontWeight.w900,
                color: foreground,
                letterSpacing: 0.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PerformanceCard extends StatelessWidget {
  const _PerformanceCard({
    required this.attendance,
    required this.isLoading,
    required this.onTap,
  });

  final int? attendance;
  final bool isLoading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final value = attendance?.clamp(0, 100);
    final label = value == null ? '--' : '$value%';

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: const Border(
              left: BorderSide(color: Color.fromRGBO(79, 166, 38, 1), width: 4),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 14,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: Color.fromRGBO(139, 230, 112, 0.5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.calendar_month_outlined,
                  color: Color.fromRGBO(79, 166, 38, 1),
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ASISTENCIA TOTAL',
                      style: GoogleFonts.inter(
                        color: const Color(0xFF34495E),
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    if (isLoading)
                      const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      Text(
                        label,
                        style: GoogleFonts.beVietnamPro(
                          color: const Color(0xFF0B1926),
                          fontSize: 27,
                          fontWeight: FontWeight.w900,
                          height: 1,
                        ),
                      ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF9CA3AF),
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhysicalMetricsCard extends StatelessWidget {
  const _PhysicalMetricsCard();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: () => context.push('/physical_metrics_screen'),
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: const Border(
              left: BorderSide(color: Color(0xFFD94929), width: 4),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 14,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: Color.fromRGBO(217, 73, 41, 0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.monitor_heart_outlined,
                  color: Color(0xFFD94929),
                  size: 25,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MÉTRICAS FÍSICAS',
                      style: GoogleFonts.inter(
                        color: const Color(0xFF34495E),
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Ver evolución',
                      style: GoogleFonts.beVietnamPro(
                        color: const Color(0xFF0B1926),
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF9CA3AF),
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String? _resolvePlayerPhotoUrl({
  required Map<String, dynamic>? dashboardData,
  required Map<String, dynamic>? miPerfilData,
}) {
  String? raw;

  final jug = dashboardData?['jugador'];
  if (jug is Map) {
    raw = jug['foto_url']?.toString();
  }

  if ((raw ?? '').trim().isEmpty) {
    final user = miPerfilData?['usuario'];
    if (user is Map) {
      raw = user['foto_url']?.toString();
    }
  }

  if ((raw ?? '').trim().isEmpty) {
    final jugador = miPerfilData?['jugador'];
    if (jugador is Map) {
      raw = jugador['foto_url']?.toString();
    }
  }

  return _normalizeImageUrl(raw);
}

String? _normalizeImageUrl(String? raw) {
  final v = (raw ?? '').trim();
  if (v.isEmpty || v.toLowerCase() == 'null') return null;
  if (v.startsWith('http://localhost')) {
    return v.replaceFirst(
      'http://localhost',
      '${Environment.backendScheme}://${Environment.backendHost}:${Environment.backendPort}',
    );
  }
  if (v.startsWith('https://localhost')) {
    return v.replaceFirst(
      'https://localhost',
      '${Environment.backendScheme}://${Environment.backendHost}:${Environment.backendPort}',
    );
  }
  if (v.startsWith('http://') || v.startsWith('https://')) return v;
  if (v.startsWith('/')) return '${Environment.baseUrl}$v';
  return '${Environment.baseUrl}/$v';
}

class _LatestResultsSection extends StatelessWidget {
  const _LatestResultsSection({required this.results});

  final List<_PlayerResult> results;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Últimos resultados',
          style: GoogleFonts.beVietnamPro(
            color: const Color(0xFF34495E),
            fontSize: 21,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            for (var i = 0; i < results.length; i++) ...[
              Expanded(child: _ResultCard(result: results[i])),
              if (i < results.length - 1) const SizedBox(width: 12),
            ],
          ],
        ),
      ],
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result});

  final _PlayerResult result;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 13),
      decoration: BoxDecoration(
        color: result.color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: result.color.withValues(alpha: 0.28)),
      ),
      child: Column(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: result.color,
              shape: BoxShape.circle,
            ),
            child: Text(
              result.letter,
              style: GoogleFonts.beVietnamPro(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            result.label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              color: result.color,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
            ),
          ),
          if ((result.score ?? '').isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              result.score!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.beVietnamPro(
                color: result.color,
                fontSize: 22,
                fontWeight: FontWeight.w900,
                height: 1,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NextMatchData {
  const _NextMatchData({
    this.evento,
    this.fecha,
    this.hora,
    this.lugar,
    this.equipoPropio,
    this.rival,
    this.condicion,
  });

  final String? evento;
  final String? fecha;
  final String? hora;
  final String? lugar;
  final String? equipoPropio;
  final String? rival;
  final String? condicion;

  bool get hasData => [
    evento,
    fecha,
    hora,
    lugar,
    equipoPropio,
    rival,
    condicion,
  ].any((value) => (value ?? '').trim().isNotEmpty);
}

/// Tarjeta de Próximo Encuentro.
class _NextMatchCard extends StatelessWidget {
  const _NextMatchCard({this.isPreview = false, this.dashboardData});

  final bool isPreview;
  final Map<String, dynamic>? dashboardData;

  @override
  Widget build(BuildContext context) {
    final match = _nextMatchData(dashboardData);

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: const Border(
          left: BorderSide(color: Color(0xFF9F1F0A), width: 5),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child:
          match.hasData
              ? _MatchContent(match: match)
              : _EmptyMatch(isPreview: isPreview),
    );
  }
}

class _MatchContent extends StatelessWidget {
  const _MatchContent({required this.match});

  final _NextMatchData match;

  @override
  Widget build(BuildContext context) {
    final localName = _displayOrFallback(match.equipoPropio, 'Mi equipo');
    final rivalName = _displayOrFallback(match.rival, match.evento ?? 'Rival');

    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: _TeamBadge(
                name: localName,
                icon: Icons.shield_outlined,
                color: const Color(0xFF9F1F0A),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                children: [
                  Text(
                    'VS',
                    style: GoogleFonts.beVietnamPro(
                      color: const Color.fromRGBO(166, 143, 133, 0.7),
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      height: 1,
                    ),
                  ),
                  if ((match.condicion ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFB72810),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        match.condicion!.toUpperCase(),
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: _TeamBadge(
                name: rivalName,
                icon: Icons.star_border_rounded,
                color: const Color(0xFF34495E),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: const Color.fromRGBO(245, 239, 229, 1),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color.fromRGBO(226, 216, 201, 1)),
          ),
          child: Row(
            children: [
              if ((match.fecha ?? '').trim().isNotEmpty ||
                  (match.hora ?? '').trim().isNotEmpty)
                Expanded(
                  child: _MatchInfo(
                    icon: Icons.calendar_month_outlined,
                    title: match.fecha ?? '',
                    subtitle: match.hora ?? '',
                  ),
                ),
              if (((match.fecha ?? '').trim().isNotEmpty ||
                      (match.hora ?? '').trim().isNotEmpty) &&
                  (match.lugar ?? '').trim().isNotEmpty)
                const SizedBox(width: 12),
              if ((match.lugar ?? '').trim().isNotEmpty)
                Expanded(
                  child: _MatchInfo(
                    icon: Icons.location_on_outlined,
                    title: match.lugar!,
                    subtitle: '',
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TeamBadge extends StatelessWidget {
  const _TeamBadge({
    required this.name,
    required this.icon,
    required this.color,
  });

  final String name;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 70,
          height: 70,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.11),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 34),
        ),
        const SizedBox(height: 10),
        Text(
          name.toUpperCase(),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            color: const Color(0xFF111827),
            fontSize: 12,
            fontWeight: FontWeight.w900,
            height: 1.1,
          ),
        ),
      ],
    );
  }
}

class _MatchInfo extends StatelessWidget {
  const _MatchInfo({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF9F1F0A), size: 25),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (title.trim().isNotEmpty)
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: const Color(0xFF111827),
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
              if (subtitle.trim().isNotEmpty)
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: const Color(0xFF9F1F0A),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EmptyMatch extends StatelessWidget {
  const _EmptyMatch({required this.isPreview});

  final bool isPreview;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color.fromRGBO(249, 248, 247, 1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        isPreview
            ? 'Completa tu perfil para ver tu próximo encuentro.'
            : 'No hay próximos encuentros disponibles.',
        style: GoogleFonts.inter(
          color: const Color(0xFF6B7280),
          fontSize: 13,
          fontWeight: FontWeight.w700,
          height: 1.3,
        ),
      ),
    );
  }
}

String _displayOrFallback(String? value, String fallback) {
  final text = (value ?? '').trim();
  return text.isEmpty ? fallback : text;
}
