import 'package:coach_app/infrastructure/services/jugador_api_service.dart';
import 'package:coach_app/infrastructure/services/mi_perfil_service.dart';
import 'package:coach_app/presentation/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

class PhysicalMetricsScreen extends ConsumerStatefulWidget {
  static const String name = '/physical_metrics_screen';
  const PhysicalMetricsScreen({super.key});

  @override
  ConsumerState<PhysicalMetricsScreen> createState() =>
      _PhysicalMetricsScreenState();
}

class _PhysicalMetricsScreenState extends ConsumerState<PhysicalMetricsScreen> {
  int? _selectedMetricId;

  @override
  Widget build(BuildContext context) {
    final measurementsAsync = ref.watch(jugadorMedicionesProvider);
    final profileAsync = ref.watch(miPerfilProvider);

    return SafeArea(
      top: false,
      child: Scaffold(
        backgroundColor: const Color.fromRGBO(249, 248, 247, 1),
        appBar: const CustomAppbar(title: 'Métricas físicas'),
        bottomNavigationBar: const CustomBottomAppbar(),
        floatingActionButton: const CustomFloatingActionButton(),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
        body: measurementsAsync.when(
          loading:
              () => profileAsync.when(
                loading:
                    () => const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFFD94929),
                      ),
                    ),
                error: (_, __) => const _NoMetricsInfo(),
                data:
                    (profile) => _MetricsView(
                      response: null,
                      profile: profile,
                      selectedMetricId: _selectedMetricId,
                      onRefresh: _refresh,
                      onMetricSelected: _selectMetric,
                      isLoadingMeasurements: true,
                    ),
              ),
          error:
              (_, __) => _MetricsView(
                response: null,
                profile: profileAsync.valueOrNull,
                selectedMetricId: _selectedMetricId,
                onRefresh: _refresh,
                onMetricSelected: _selectMetric,
                measurementsLoadFailed: true,
              ),
          data:
              (data) => _MetricsView(
                response: data,
                profile: profileAsync.valueOrNull,
                selectedMetricId: _selectedMetricId,
                onRefresh: _refresh,
                onMetricSelected: _selectMetric,
              ),
        ),
      ),
    );
  }

  Future<void> _refresh() async {
    await Future.wait([
      ref.refresh(jugadorMedicionesProvider.future),
      ref.refresh(miPerfilProvider.future),
    ]);
  }

  void _selectMetric(int metricId) {
    setState(() => _selectedMetricId = metricId);
  }
}

class _MetricsView extends StatelessWidget {
  const _MetricsView({
    required this.response,
    required this.profile,
    required this.selectedMetricId,
    required this.onRefresh,
    required this.onMetricSelected,
    this.isLoadingMeasurements = false,
    this.measurementsLoadFailed = false,
  });

  final Map<String, dynamic>? response;
  final Map<String, dynamic>? profile;
  final int? selectedMetricId;
  final Future<void> Function() onRefresh;
  final ValueChanged<int> onMetricSelected;
  final bool isLoadingMeasurements;
  final bool measurementsLoadFailed;

  @override
  Widget build(BuildContext context) {
    final metrics = _metricsFromResponse(response);
    final physicalProfile = _PhysicalProfile.fromResponse(profile);
    final selected =
        metrics.isEmpty
            ? null
            : metrics.firstWhere(
              (metric) => metric.id == selectedMetricId,
              orElse: () => metrics.first,
            );
    final relatedMetrics =
        selected == null
            ? const <_PhysicalMetric>[]
            : metrics
                .where((metric) => metric.id != selected.id)
                .take(3)
                .toList();

    return Stack(
      children: [
        const Positioned.fill(child: _MetricsBackground()),
        RefreshIndicator(
          color: const Color(0xFFD94929),
          onRefresh: onRefresh,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 26, 16, 112),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _PhysicalSnapshot(profile: physicalProfile),
                const SizedBox(height: 18),
                if (metrics.isNotEmpty) ...[
                  _MetricSelector(
                    metrics: metrics,
                    selectedMetricId: selected!.id,
                    onSelected: onMetricSelected,
                  ),
                  const SizedBox(height: 18),
                  _MetricEvolutionCard(metric: selected),
                  if (relatedMetrics.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _RelatedMetricsGrid(metrics: relatedMetrics),
                  ],
                ] else if (isLoadingMeasurements) ...[
                  const SizedBox(height: 18),
                  const Center(
                    child: CircularProgressIndicator(color: Color(0xFFD94929)),
                  ),
                ] else if (measurementsLoadFailed) ...[
                  const SizedBox(height: 18),
                  _MetricsRetryCard(onRetry: onRefresh),
                ] else ...[
                  const SizedBox(height: 18),
                  const _NoHistoricalMetricsCard(),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MetricsBackground extends StatelessWidget {
  const _MetricsBackground();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _MetricsBackgroundPainter());
  }
}

class _MetricsBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFFCF8EF),
    );
    final line =
        Paint()
          ..color = const Color(0xFFB98B52).withValues(alpha: 0.10)
          ..strokeWidth = 1;
    for (double x = 15; x < size.width; x += 17) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PhysicalSnapshot extends StatelessWidget {
  const _PhysicalSnapshot({required this.profile});

  final _PhysicalProfile profile;

  @override
  Widget build(BuildContext context) {
    final cards = [
      _ProfileMetricCardData(
        label: 'PESO ACTUAL',
        value:
            profile.weight == null
                ? '--'
                : '${_formatValue(profile.weight!)} kg',
        icon: Icons.monitor_weight_outlined,
        accent: const Color(0xFFD94929),
      ),
      _ProfileMetricCardData(
        label: 'ALTURA',
        value:
            profile.height == null
                ? '--'
                : '${_formatValue(profile.height!)} cm',
        icon: Icons.height_rounded,
        accent: const Color(0xFF34495E),
      ),
      _ProfileMetricCardData(
        label: 'IMC',
        value: profile.bmi == null ? '--' : _formatValue(profile.bmi!),
        icon: Icons.calculate_outlined,
        accent: const Color.fromRGBO(27, 124, 8, 1),
      ),
      _ProfileMetricCardData(
        label: 'EDAD',
        value: profile.age == null ? '--' : '${profile.age} años',
        icon: Icons.cake_outlined,
        accent: const Color(0xFF9F1F0A),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'FICHA FÍSICA',
          style: GoogleFonts.beVietnamPro(
            color: const Color(0xFF34495E),
            fontSize: 20,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 11),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: cards.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.85,
          ),
          itemBuilder:
              (context, index) => _ProfileMetricCard(data: cards[index]),
        ),
        if (profile.position != null || profile.dominantFoot != null) ...[
          const SizedBox(height: 12),
          _ProfileHighlights(profile: profile),
        ],
        const SizedBox(height: 24),
        Text(
          'EVOLUCIÓN',
          style: GoogleFonts.beVietnamPro(
            color: const Color(0xFF34495E),
            fontSize: 20,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }
}

class _ProfileMetricCardData {
  const _ProfileMetricCardData({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accent;
}

class _ProfileMetricCard extends StatelessWidget {
  const _ProfileMetricCard({required this.data});

  final _ProfileMetricCardData data;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: data.accent, width: 3)),
        boxShadow: [_cardShadow],
      ),
      child: Row(
        children: [
          Icon(data.icon, color: data.accent, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  data.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: const Color(0xFF6B7280),
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  data.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.beVietnamPro(
                    color: const Color(0xFF0B1926),
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    height: 1,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileHighlights extends StatelessWidget {
  const _ProfileHighlights({required this.profile});

  final _PhysicalProfile profile;

  @override
  Widget build(BuildContext context) {
    final highlights = <_ProfileHighlightData>[
      if (profile.position != null)
        _ProfileHighlightData(
          label: 'POSICIÓN',
          value: profile.position!,
          icon: Icons.sports_soccer_rounded,
          accent: const Color(0xFF34495E),
        ),
      if (profile.dominantFoot != null)
        _ProfileHighlightData(
          label: 'PIERNA HÁBIL',
          value: profile.dominantFoot!,
          icon: Icons.directions_run_rounded,
          accent: const Color.fromRGBO(27, 124, 8, 1),
        ),
    ];

    return Row(
      children: [
        for (var index = 0; index < highlights.length; index++) ...[
          Expanded(child: _ProfileHighlightCard(data: highlights[index])),
          if (index < highlights.length - 1) const SizedBox(width: 10),
        ],
      ],
    );
  }
}

class _ProfileHighlightData {
  const _ProfileHighlightData({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accent;
}

class _ProfileHighlightCard extends StatelessWidget {
  const _ProfileHighlightCard({required this.data});

  final _ProfileHighlightData data;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border(left: BorderSide(color: data.accent, width: 4)),
        boxShadow: [_cardShadow],
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: data.accent.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(data.icon, color: data.accent, size: 21),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: const Color(0xFF6B7280),
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.25,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  data.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.beVietnamPro(
                    color: const Color(0xFF0B1926),
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    height: 1,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoHistoricalMetricsCard extends StatelessWidget {
  const _NoHistoricalMetricsCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: const Border(
          left: BorderSide(color: Color(0xFFD94929), width: 3),
        ),
        boxShadow: [_cardShadow],
      ),
      child: Text(
        'Aún no hay mediciones históricas para generar gráficas. Tus valores actuales están disponibles arriba.',
        style: _supportStyle,
      ),
    );
  }
}

class _MetricsRetryCard extends StatelessWidget {
  const _MetricsRetryCard({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: const Border(
          left: BorderSide(color: Color(0xFFD94929), width: 3),
        ),
        boxShadow: [_cardShadow],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('No fue posible cargar las gráficas.', style: _supportStyle),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => onRetry(),
            child: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }
}

class _MetricSelector extends StatelessWidget {
  const _MetricSelector({
    required this.metrics,
    required this.selectedMetricId,
    required this.onSelected,
  });

  final List<_PhysicalMetric> metrics;
  final int selectedMetricId;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: metrics.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final metric = metrics[index];
          final selected = metric.id == selectedMetricId;
          return ChoiceChip(
            label: Text(metric.name.toUpperCase()),
            selected: selected,
            onSelected: (_) => onSelected(metric.id),
            backgroundColor: const Color.fromRGBO(245, 239, 229, 1),
            selectedColor: const Color(0xFFD94929),
            side: BorderSide.none,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            labelStyle: GoogleFonts.inter(
              color: selected ? Colors.white : const Color(0xFF34495E),
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.2,
            ),
          );
        },
      ),
    );
  }
}

class _MetricEvolutionCard extends StatelessWidget {
  const _MetricEvolutionCard({required this.metric});

  final _PhysicalMetric metric;

  @override
  Widget build(BuildContext context) {
    final latest = metric.latestValue;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: const Border(
          left: BorderSide(color: Color(0xFFD94929), width: 4),
        ),
        boxShadow: [_cardShadow],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'EVOLUCIÓN DE ${metric.name.toUpperCase()}',
                  style: GoogleFonts.inter(
                    color: const Color(0xFF34495E),
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.45,
                  ),
                ),
              ),
              if (metric.changeLabel != null)
                _ChangePill(label: metric.changeLabel!),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            latest == null
                ? 'Sin registros'
                : '${_formatValue(latest)} ${metric.unit}'.trim(),
            style: GoogleFonts.beVietnamPro(
              color: const Color(0xFF0B1926),
              fontSize: 28,
              fontWeight: FontWeight.w900,
              height: 1,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 170,
            child:
                metric.points.length > 1
                    ? SfCartesianChart(
                      margin: EdgeInsets.zero,
                      plotAreaBorderWidth: 0,
                      primaryXAxis: CategoryAxis(
                        majorGridLines: const MajorGridLines(width: 0),
                        axisLine: const AxisLine(width: 0),
                        labelStyle: GoogleFonts.inter(
                          color: const Color(0xFF7B8492),
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      primaryYAxis: NumericAxis(
                        isVisible: false,
                        majorGridLines: MajorGridLines(
                          width: 1,
                          color: const Color(
                            0xFF34495E,
                          ).withValues(alpha: 0.08),
                        ),
                      ),
                      series: <CartesianSeries<_MetricPoint, String>>[
                        SplineAreaSeries<_MetricPoint, String>(
                          dataSource: metric.points,
                          xValueMapper: (point, _) => point.label,
                          yValueMapper: (point, _) => point.value,
                          color: const Color(
                            0xFFD94929,
                          ).withValues(alpha: 0.14),
                          borderColor: const Color(0xFFD94929),
                          borderWidth: 2.2,
                          markerSettings: const MarkerSettings(
                            isVisible: true,
                            color: Color(0xFFD94929),
                            borderColor: Colors.white,
                            borderWidth: 2,
                          ),
                        ),
                      ],
                    )
                    : _SingleMeasurementChartState(metric: metric),
          ),
        ],
      ),
    );
  }
}

class _SingleMeasurementChartState extends StatelessWidget {
  const _SingleMeasurementChartState({required this.metric});

  final _PhysicalMetric metric;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        metric.points.isEmpty
            ? 'Aún no hay mediciones para esta métrica.'
            : 'Se necesita una nueva medición para mostrar la evolución.',
        textAlign: TextAlign.center,
        style: _supportStyle,
      ),
    );
  }
}

class _ChangePill extends StatelessWidget {
  const _ChangePill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color.fromRGBO(139, 230, 112, 0.26),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          color: const Color.fromRGBO(27, 100, 18, 1),
          fontSize: 10,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _RelatedMetricsGrid extends StatelessWidget {
  const _RelatedMetricsGrid({required this.metrics});

  final List<_PhysicalMetric> metrics;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final halfWidth = (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (var index = 0; index < metrics.length; index++)
              SizedBox(
                width: index == 2 ? constraints.maxWidth : halfWidth,
                child: _RelatedMetricCard(
                  metric: metrics[index],
                  accent:
                      index.isEven
                          ? const Color(0xFFD94929)
                          : const Color.fromRGBO(27, 124, 8, 1),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _RelatedMetricCard extends StatelessWidget {
  const _RelatedMetricCard({required this.metric, required this.accent});

  final _PhysicalMetric metric;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final value = metric.latestValue;
    return Container(
      height: 106,
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border(left: BorderSide(color: accent, width: 3)),
        boxShadow: [_cardShadow],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            metric.name.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              color: const Color(0xFF34495E),
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.25,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value == null
                ? '--'
                : '${_formatValue(value)} ${metric.unit}'.trim(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.beVietnamPro(
              color: const Color(0xFF0B1926),
              fontSize: 21,
              fontWeight: FontWeight.w900,
              height: 1,
            ),
          ),
          const Spacer(),
          _MetricMiniTrend(
            values: metric.points.map((point) => point.value).toList(),
            color: accent,
          ),
        ],
      ),
    );
  }
}

class _MetricMiniTrend extends StatelessWidget {
  const _MetricMiniTrend({required this.values, required this.color});

  final List<double> values;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (values.length < 2) {
      return Container(
        width: double.infinity,
        height: 3,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.20),
          borderRadius: BorderRadius.circular(8),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      height: 24,
      child: CustomPaint(
        painter: _MetricMiniTrendPainter(values: values, color: color),
      ),
    );
  }
}

class _MetricMiniTrendPainter extends CustomPainter {
  const _MetricMiniTrendPainter({required this.values, required this.color});

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final min = values.reduce((a, b) => a < b ? a : b);
    final max = values.reduce((a, b) => a > b ? a : b);
    final range = (max - min).abs() < 0.0001 ? 1.0 : max - min;
    final path = Path();
    for (var index = 0; index < values.length; index++) {
      final x = size.width * index / (values.length - 1);
      final normalized = (values[index] - min) / range;
      final y = size.height - 3 - normalized * (size.height - 6);
      if (index == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _MetricMiniTrendPainter oldDelegate) {
    return oldDelegate.values != values || oldDelegate.color != color;
  }
}

class _NoMetricsInfo extends StatelessWidget {
  const _NoMetricsInfo();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [_cardShadow],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.monitor_heart_outlined,
                color: Color(0xFFD94929),
                size: 42,
              ),
              const SizedBox(height: 12),
              Text(
                'Aún no hay métricas físicas registradas.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  color: const Color(0xFF0B1926),
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Cuando tu entrenador registre una medición, podrás consultar su evolución aquí.',
                textAlign: TextAlign.center,
                style: _supportStyle,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhysicalMetric {
  const _PhysicalMetric({
    required this.id,
    required this.name,
    required this.unit,
    required this.points,
    required this.latestValue,
    required this.bestValue,
    required this.totalMeasurements,
  });

  final int id;
  final String name;
  final String unit;
  final List<_MetricPoint> points;
  final double? latestValue;
  final double? bestValue;
  final int totalMeasurements;

  String? get changeLabel {
    if (points.length < 2) return null;
    final delta = points.last.value - points[points.length - 2].value;
    if (delta == 0) return 'SIN CAMBIOS';
    return '${delta > 0 ? '+' : ''}${_formatValue(delta)} $unit';
  }
}

class _PhysicalProfile {
  const _PhysicalProfile({
    this.weight,
    this.height,
    this.birthDate,
    this.position,
    this.dominantFoot,
  });

  final double? weight;
  final double? height;
  final DateTime? birthDate;
  final String? position;
  final String? dominantFoot;

  double? get bmi {
    if (weight == null || height == null || height! <= 0) return null;
    final heightMeters = height! / 100;
    return weight! / (heightMeters * heightMeters);
  }

  int? get age {
    if (birthDate == null) return null;
    final today = DateTime.now();
    var years = today.year - birthDate!.year;
    if (today.month < birthDate!.month ||
        (today.month == birthDate!.month && today.day < birthDate!.day)) {
      years--;
    }
    return years < 0 ? null : years;
  }

  factory _PhysicalProfile.fromResponse(Map<String, dynamic>? response) {
    final raw = response?['jugador'];
    if (raw is! Map) return const _PhysicalProfile();
    final player = Map<String, dynamic>.from(raw);
    final rawPosition = player['posicion'];
    final positionMap =
        rawPosition is Map ? Map<String, dynamic>.from(rawPosition) : null;
    final position = positionMap?['nombre']?.toString().trim();
    final dominantFoot = player['pie_habil']?.toString().trim();
    return _PhysicalProfile(
      weight: _asDouble(player['peso_kg']),
      height: _asDouble(player['altura_cm']),
      birthDate: DateTime.tryParse(
        player['fecha_nacimiento']?.toString() ?? '',
      ),
      position: position?.isEmpty ?? true ? null : position,
      dominantFoot: dominantFoot?.isEmpty ?? true ? null : dominantFoot,
    );
  }
}

class _MetricPoint {
  const _MetricPoint({
    required this.date,
    required this.value,
    required this.label,
    required this.dateLabel,
  });

  final DateTime date;
  final double value;
  final String label;
  final String dateLabel;
}

List<_PhysicalMetric> _metricsFromResponse(Map<String, dynamic>? response) {
  if (response == null) return const [];
  final rawMeasurements = response['mediciones'];
  final rawSummary = response['resumen_por_metrica'];
  final grouped = <int, List<_MetricPoint>>{};
  final metadata = <int, _MetricMetadata>{};

  if (rawMeasurements is List) {
    for (final raw in rawMeasurements) {
      if (raw is! Map) continue;
      final row = Map<String, dynamic>.from(raw);
      final type = row['tipo_metrica'];
      final typeMap = type is Map ? Map<String, dynamic>.from(type) : null;
      final id = _asInt(typeMap?['id'] ?? row['tipo_metrica_id']);
      final value = _asDouble(row['valor']);
      final date = DateTime.tryParse(row['fecha']?.toString() ?? '');
      if (id == null || value == null || date == null) continue;
      final name = typeMap?['nombre']?.toString().trim();
      final unit = typeMap?['unidad']?.toString().trim();
      if ((name ?? '').isNotEmpty) {
        metadata[id] = _MetricMetadata(name: name!, unit: unit ?? '');
      }
      grouped
          .putIfAbsent(id, () => [])
          .add(
            _MetricPoint(
              date: date,
              value: value,
              label: DateFormat.MMM('es').format(date).replaceAll('.', ''),
              dateLabel: DateFormat('dd MMM yyyy', 'es').format(date),
            ),
          );
    }
  }

  final summaries = <int, _MetricSummary>{};
  if (rawSummary is List) {
    for (final raw in rawSummary) {
      if (raw is! Map) continue;
      final row = Map<String, dynamic>.from(raw);
      final id = _asInt(row['tipo_metrica_id'] ?? row['id']);
      if (id == null) continue;
      final name = row['nombre']?.toString().trim();
      final unit = row['unidad']?.toString().trim();
      if ((name ?? '').isNotEmpty) {
        metadata[id] = _MetricMetadata(name: name!, unit: unit ?? '');
      }
      summaries[id] = _MetricSummary(
        latest: _asDouble(row['ultima_medicion']),
        best: _asDouble(row['mejor_marca']),
        total: _asInt(row['total_mediciones']) ?? grouped[id]?.length ?? 0,
      );
    }
  }

  final metrics = <_PhysicalMetric>[];
  for (final entry in metadata.entries) {
    final points = [...?grouped[entry.key]]
      ..sort((a, b) => a.date.compareTo(b.date));
    final summary = summaries[entry.key];
    metrics.add(
      _PhysicalMetric(
        id: entry.key,
        name: entry.value.name,
        unit: entry.value.unit,
        points: points,
        latestValue:
            summary?.latest ?? (points.isEmpty ? null : points.last.value),
        bestValue: summary?.best,
        totalMeasurements: summary?.total ?? points.length,
      ),
    );
  }
  metrics.sort((a, b) => a.name.compareTo(b.name));
  return metrics;
}

class _MetricMetadata {
  const _MetricMetadata({required this.name, required this.unit});

  final String name;
  final String unit;
}

class _MetricSummary {
  const _MetricSummary({
    required this.latest,
    required this.best,
    required this.total,
  });

  final double? latest;
  final double? best;
  final int total;
}

int? _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '');
}

double? _asDouble(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString().replaceAll(',', '.') ?? '');
}

String _formatValue(double value) {
  if (value == value.roundToDouble()) return value.toInt().toString();
  return value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

final _supportStyle = GoogleFonts.inter(
  color: const Color(0xFF6B7280),
  fontSize: 13,
  fontWeight: FontWeight.w600,
  height: 1.35,
);

final _cardShadow = BoxShadow(
  color: Colors.black.withValues(alpha: 0.08),
  blurRadius: 14,
  offset: const Offset(0, 7),
);
