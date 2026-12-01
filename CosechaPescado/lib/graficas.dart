import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'datos.dart';
import 'widgets.dart';

const azulOscuro = Color(0xFF0D47A1);
const azul = Color(0xFF1565C0);

const _duracion = Duration(milliseconds: 750);
const _curva = Curves.easeOutCubic;

double _techo(double max) {
  if (max <= 0) return 10;
  final paso = max <= 20 ? 5.0 : (max <= 100 ? 20.0 : 50.0);
  return (max * 1.15 / paso).ceil() * paso;
}

FlTitlesData _titulos(BuildContext context, double maxY) {
  final cs = Theme.of(context).colorScheme;
  final estilo = TextStyle(fontSize: 11, color: cs.onSurfaceVariant, fontWeight: FontWeight.w500);
  return FlTitlesData(
    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    leftTitles: AxisTitles(
      axisNameWidget: Text('lb', style: estilo),
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 38,
        interval: maxY / 5,
        getTitlesWidget: (v, meta) =>
            SideTitleWidget(meta: meta, child: Text(fmtLb.format(v), style: estilo)),
      ),
    ),
    bottomTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
  );
}

FlGridData _rejilla(BuildContext context, double maxY) {
  final c = Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.6);
  return FlGridData(
    horizontalInterval: maxY / 5,
    getDrawingHorizontalLine: (_) => FlLine(color: c, strokeWidth: 1, dashArray: [5, 5]),
  );
}

FlBorderData _borde(BuildContext context) {
  final c = Theme.of(context).colorScheme.outlineVariant;
  return FlBorderData(
    show: true,
    border: Border(bottom: BorderSide(color: c), left: BorderSide(color: c)),
  );
}

/// Gráfica con todos los pescadores: una barra por pescador con sus libras.
class GraficaTodos extends StatelessWidget {
  final Datos datos;
  const GraficaTodos({super.key, required this.datos});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ts = datos.trabajadores;
    if (ts.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Column(children: [
            Icon(Icons.insights_rounded, size: 48, color: cs.outline),
            const SizedBox(height: 8),
            Text('Agregue pescadores para ver la gráfica.', style: TextStyle(color: cs.onSurfaceVariant)),
          ]),
        ),
      );
    }
    final maxY = _techo(ts.map((t) => datos.libras(t)).reduce(max));

    return SizedBox(
      height: 270,
      child: Padding(
        padding: const EdgeInsets.only(right: 8, top: 8),
        child: BarChart(
          duration: _duracion,
          curve: _curva,
          BarChartData(
            minY: 0,
            maxY: maxY,
            titlesData: _titulos(context, maxY),
            gridData: _rejilla(context, maxY),
            borderData: _borde(context),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => cs.inverseSurface,
                tooltipBorderRadius: BorderRadius.circular(12),
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipItem: (g, _, rod, _) => BarTooltipItem(
                  '${ts[g.x.round()].nombre}: ${fmtLb.format(rod.toY)} lb',
                  const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < ts.length; i++)
                BarChartGroupData(x: i, barRods: [
                  BarChartRodData(
                    toY: datos.libras(ts[i]),
                    width: 22,
                    gradient: const LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Color(0xFF42A5F5), azulOscuro],
                    ),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                    backDrawRodData: BackgroundBarChartRodData(
                      show: true,
                      toY: maxY,
                      color: azul.withValues(alpha: 0.06),
                    ),
                  ),
                ]),
            ],
          ),
        ),
      ),
    );
  }
}

/// Gráfica de un solo pescador: sus libras y su pago.
class GraficaTrabajador extends StatelessWidget {
  final Datos datos;
  final Trabajador trabajador;
  final Color color;
  const GraficaTrabajador({
    super.key,
    required this.datos,
    required this.trabajador,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final totalLb = datos.libras(trabajador);
    final pago = totalLb * datos.precio;

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 18, offset: const Offset(0, 6)),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            AvatarTrabajador(nombre: trabajador.nombre, color: color, radio: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(trabajador.nombre,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                Text('C.C. ${trabajador.cedula}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            Pildora(icono: Icons.scale_rounded, texto: '${fmtLb.format(totalLb)} lb', color: color),
            Pildora(icono: Icons.payments_rounded, texto: fmtPesos.format(pago), color: azul),
          ]),
        ],
      ),
    );
  }
}
