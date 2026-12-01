import 'dart:io' show exit;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart' show ShareResultStatus;

import 'datos.dart';
import 'exportar.dart';
import 'graficas.dart';
import 'widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final datos = Datos();
  await datos.cargar();
  runApp(CosechaApp(datos: datos));
}

double? leerNumero(String texto) => double.tryParse(texto.trim().replaceAll('.', '').replaceAll(',', '.'));
double? leerLibras(String texto) => double.tryParse(texto.trim().replaceAll(',', '.'));

/// Versión visible en la app (debe coincidir con `version:` en pubspec.yaml).
const versionApp = '1.6.0';

const azulOscuro = Color(0xFF0D47A1);
const azul = Color(0xFF1565C0);
const azulClaro = Color(0xFF42A5F5);

ThemeData _tema(Brightness brillo) {
  final cs = ColorScheme.fromSeed(seedColor: azul, brightness: brillo);
  return ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    scaffoldBackgroundColor: brillo == Brightness.light ? const Color(0xFFF1F5FB) : cs.surface,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: cs.surfaceContainerHigh,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: cs.primary, width: 2),
      ),
    ),
    dialogTheme: DialogThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28))),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
  );
}

class CosechaApp extends StatelessWidget {
  final Datos datos;
  const CosechaApp({super.key, required this.datos});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cosecha de Pescado',
      debugShowCheckedModeBanner: false,
      theme: _tema(Brightness.light),
      darkTheme: _tema(Brightness.dark),
      home: PantallaPrincipal(datos: datos),
    );
  }
}

class PantallaPrincipal extends StatefulWidget {
  final Datos datos;
  const PantallaPrincipal({super.key, required this.datos});

  @override
  State<PantallaPrincipal> createState() => _PantallaPrincipalState();
}

class _PantallaPrincipalState extends State<PantallaPrincipal> {
  Datos get datos => widget.datos;
  ColorScheme get cs => Theme.of(context).colorScheme;

  void _avisar(IconData icono, String texto) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        duration: const Duration(seconds: 2),
        content: Row(children: [
          Icon(icono, color: Colors.white),
          const SizedBox(width: 12),
          Expanded(child: Text(texto)),
        ]),
      ));
  }

  // ======================= Diálogos =======================

  Future<void> _dialogoTrabajador({Trabajador? t}) async {
    final nombreCtrl = TextEditingController(text: t?.nombre ?? '');
    final cedulaCtrl = TextEditingController(text: t?.cedula ?? '');
    final formKey = GlobalKey<FormState>();

    final guardar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(t == null ? Icons.person_add_alt_1_rounded : Icons.manage_accounts_rounded, size: 36),
        title: Text(t == null ? 'Nuevo pescador' : 'Editar pescador'),
        content: Form(
          key: formKey,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: nombreCtrl,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nombre completo', prefixIcon: Icon(Icons.person_rounded)),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Escriba el nombre' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: cedulaCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'Cédula', prefixIcon: Icon(Icons.badge_rounded)),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Escriba la cédula';
                if (datos.cedulaExiste(v.trim(), exceptoId: t?.id)) {
                  return 'Esa cédula ya está en la tabla';
                }
                return null;
              },
            ),
          ]),
        ),
        actions: [
          if (t != null)
            IconButton(
              tooltip: 'Eliminar pescador',
              onPressed: () async {
                final borrar = await _confirmar(Icons.delete_forever_rounded, '¿Eliminar a ${t.nombre}?',
                    'Se borrarán también todas sus libras registradas.');
                if (borrar && ctx.mounted) {
                  datos.eliminarTrabajador(t);
                  Navigator.pop(ctx, false);
                  _avisar(Icons.delete_rounded, '${t.nombre} fue eliminado');
                }
              },
              icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
            ),
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton.icon(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            icon: const Icon(Icons.check_rounded),
            label: const Text('Guardar'),
          ),
        ],
      ),
    );

    if (guardar == true) {
      final nombre = nombreCtrl.text.trim();
      final cedula = cedulaCtrl.text.trim();
      if (t == null) {
        datos.agregarTrabajador(nombre, cedula);
        _avisar(Icons.how_to_reg_rounded, '$nombre fue agregado');
      } else {
        datos.editarTrabajador(t, nombre, cedula);
        _avisar(Icons.check_circle_rounded, 'Datos actualizados');
      }
    }
  }

  Future<void> _dialogoPrecio() async {
    final actual = datos.precio;
    final ctrl = TextEditingController(text: actual > 0 ? actual.toStringAsFixed(0) : '');
    final precio = await showDialog<double>(
      context: context,
      builder: (ctx) {
        void aceptar() {
          final v = leerNumero(ctrl.text);
          if (v != null && v >= 0) Navigator.pop(ctx, v);
        }

        return AlertDialog(
          icon: const Icon(Icons.price_change_rounded, size: 36),
          title: const Text('Precio por libra'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: ctrl,
              autofocus: true,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                prefixText: '\$ ',
                suffixText: 'COP/lb',
                hintText: '0',
              ),
              onSubmitted: (_) => aceptar(),
            ),
            const SizedBox(height: 8),
            Text('Pesos colombianos que se pagan por cada libra de pescado',
                textAlign: TextAlign.center, style: Theme.of(ctx).textTheme.bodySmall),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton.icon(onPressed: aceptar, icon: const Icon(Icons.check_rounded), label: const Text('Guardar')),
          ],
        );
      },
    );
    if (precio != null) {
      datos.ponerPrecio(precio);
      _avisar(Icons.payments_rounded, 'Precio: ${fmtPesos.format(precio)} por libra');
    }
  }

  Future<void> _dialogoLibras(Trabajador t, int indice) async {
    final actual = datos.libras(t);
    final ctrl = TextEditingController(text: actual == 0 ? '' : actual.toStringAsFixed(1).replaceAll('.0', ''));
    final resultado = await showDialog<String>(
      context: context,
      builder: (ctx) {
        void aceptar() => Navigator.pop(ctx, ctrl.text);
        return AlertDialog(
          icon: AvatarTrabajador(nombre: t.nombre, color: colorDe(indice), radio: 26),
          title: Text(t.nombre),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: ctrl,
              autofocus: true,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              decoration: const InputDecoration(
                hintText: '0',
                suffixText: 'lb',
                prefixIcon: Icon(Icons.scale_rounded),
              ),
              onSubmitted: (_) => aceptar(),
            ),
            const SizedBox(height: 8),
            Text('Libras de pescado registradas', style: Theme.of(ctx).textTheme.bodySmall),
          ]),
          actions: [
            if (actual > 0)
              TextButton(
                onPressed: () => Navigator.pop(ctx, ''),
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                child: const Text('Borrar'),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton.icon(onPressed: aceptar, icon: const Icon(Icons.check_rounded), label: const Text('Guardar')),
          ],
        );
      },
    );
    if (resultado == null) return;
    HapticFeedback.lightImpact();
    datos.ponerLibras(t, resultado.trim().isEmpty ? null : leerLibras(resultado));
  }

  Future<bool> _confirmar(IconData icono, String titulo, String mensaje) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(icono, size: 36),
        title: Text(titulo),
        content: Text(mensaje, textAlign: TextAlign.center),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sí')),
        ],
      ),
    );
    return r ?? false;
  }

  Future<void> _salir() async {
    if (!await _confirmar(Icons.logout_rounded, 'Salir', '¿Desea salir de la aplicación?')) return;
    if (kIsWeb) {
      _avisar(Icons.info_rounded, 'Para salir, cierre la pestaña o deslice la app hacia arriba.');
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      SystemNavigator.pop();
    } else {
      exit(0);
    }
  }

  // ======================= Pantalla =======================

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: datos,
      builder: (context, _) {
        final precio = datos.precio;
        final totalLb = datos.librasTotales;

        return Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _encabezado()),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(14, 16, 14, 24),
                sliver: SliverList.list(children: [
                  Aparecer(retrasoMs: 100, child: _botonesPrincipales(precio)),
                  const SizedBox(height: 14),
                  Aparecer(retrasoMs: 200, child: _indicadores(totalLb, precio)),
                  const SizedBox(height: 14),
                  Aparecer(
                    retrasoMs: 300,
                    child: Seccion(
                      icono: Icons.table_chart_rounded,
                      titulo: 'Libras de los pescadores',
                      subtitulo: 'Toque la casilla para escribir las libras',
                      relleno: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      accion: _botonExcel(),
                      child: _contenidoTabla(precio),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Aparecer(
                    retrasoMs: 400,
                    child: Seccion(
                      icono: Icons.show_chart_rounded,
                      titulo: 'Libras de cada pescador',
                      subtitulo: 'Libras de pescado registradas',
                      child: GraficaTodos(datos: datos),
                    ),
                  ),
                  const SizedBox(height: 28),
                  _creditos(),
                ]),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _encabezado() {
    const blanco70 = Color(0xB3FFFFFF);
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [azulOscuro, azul, azulClaro],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
        boxShadow: [BoxShadow(color: Color(0x331565C0), blurRadius: 24, offset: Offset(0, 10))],
      ),
      child: Stack(children: [
        // Olas decorativas de fondo
        Positioned(
          right: -30,
          top: -20,
          child: Icon(Icons.waves_rounded, size: 170, color: Colors.white.withValues(alpha: 0.07)),
        ),
        Positioned(
          left: -25,
          bottom: -35,
          child: Icon(Icons.set_meal_rounded, size: 130, color: Colors.white.withValues(alpha: 0.06)),
        ),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 14, 20),
            child: Column(children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(Icons.set_meal_rounded, color: Colors.white, size: 28),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Cosecha de Pescado',
                        style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
                    Text('Control de pesca y pagos', style: TextStyle(color: blanco70, fontSize: 13)),
                  ]),
                ),
                Presionable(
                  child: FilledButton.icon(
                    onPressed: _salir,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.18),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: const Text('Salir'),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _botonesPrincipales(double precio) {
    final n = datos.trabajadores.length;
    return Row(children: [
      Expanded(
        child: _botonGrande(
          icono: Icons.person_add_alt_1_rounded,
          titulo: 'Agregar pescador',
          subtitulo: n == 0 ? 'Ninguno en la tabla' : '$n en la tabla',
          colores: const [Color(0xFF01579B), Color(0xFF0288D1)],
          onTap: () => _dialogoTrabajador(),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: _botonGrande(
          icono: Icons.price_change_rounded,
          titulo: 'Precio por libra',
          subtitulo: precio > 0 ? '${fmtPesos.format(precio)} / lb' : 'Sin definir',
          colores: const [azul, azulClaro],
          onTap: _dialogoPrecio,
        ),
      ),
    ]);
  }

  Widget _botonGrande({
    required IconData icono,
    required String titulo,
    required String subtitulo,
    required List<Color> colores,
    required VoidCallback onTap,
  }) {
    final radio = BorderRadius.circular(24);
    return Presionable(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: radio,
          boxShadow: [BoxShadow(color: colores.first.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8))],
        ),
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: radio,
              gradient: LinearGradient(colors: colores, begin: Alignment.topLeft, end: Alignment.bottomRight),
            ),
            child: InkWell(
              onTap: onTap,
              borderRadius: radio,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), shape: BoxShape.circle),
                      child: Icon(icono, color: Colors.white, size: 26),
                    ),
                    const Spacer(),
                    Icon(Icons.arrow_forward_rounded, color: Colors.white.withValues(alpha: 0.7)),
                  ]),
                  const SizedBox(height: 14),
                  Text(titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 2),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: Text(subtitulo,
                        key: ValueKey(subtitulo),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Color(0xDDFFFFFF), fontSize: 13)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _indicadores(double totalLb, double precio) {
    return Row(children: [
      _indicador(Icons.scale_rounded, 'Libras totales', totalLb, (v) => '${fmtLb.format(v)} lb', const Color(0xFF0277BD)),
      const SizedBox(width: 10),
      _indicador(Icons.sell_rounded, 'Precio / lb', precio, (v) => fmtPesos.format(v), const Color(0xFF1E88E5)),
      const SizedBox(width: 10),
      _indicador(Icons.account_balance_wallet_rounded, 'Total a pagar', totalLb * precio,
          (v) => fmtPesos.format(v), azul),
    ]);
  }

  Widget _indicador(IconData icono, String etiqueta, double valor, String Function(double) f, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.25)),
          boxShadow: [BoxShadow(color: color.withValues(alpha: 0.08), blurRadius: 14, offset: const Offset(0, 6))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
            child: Icon(icono, color: color, size: 20),
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: NumeroAnimado(
              valor: valor,
              formato: f,
              estilo: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: cs.onSurface),
            ),
          ),
          Text(etiqueta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
        ]),
      ),
    );
  }

  Future<void> _quitarTrabajador(Trabajador t) async {
    final lb = datos.libras(t);
    final borrar = await _confirmar(
      Icons.delete_forever_rounded,
      '¿Quitar a ${t.nombre}?',
      lb > 0
          ? 'Se quitará de la tabla junto con sus ${fmtLb.format(lb)} lb registradas.'
          : 'Se quitará de la tabla.',
    );
    if (!borrar) return;
    datos.eliminarTrabajador(t);
    _avisar(Icons.delete_rounded, '${t.nombre} fue quitado de la tabla');
  }

  bool _exportando = false;

  Widget _botonExcel() {
    final hay = datos.trabajadores.isNotEmpty;
    final ancho = MediaQuery.sizeOf(context).width;
    const azulExcel = Color(0xFF0D47A1);
    final icono = _exportando
        ? const SizedBox(
            width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
        : const Icon(Icons.grid_on_rounded, size: 20);
    final estilo = FilledButton.styleFrom(
      backgroundColor: azulExcel,
      padding: EdgeInsets.symmetric(horizontal: ancho < 420 ? 12 : 16, vertical: 12),
    );
    final alTocar = hay && !_exportando ? _exportarExcel : null;
    return Presionable(
      child: Tooltip(
        message: hay ? 'Exportar la tabla a Excel' : 'No hay pescadores para exportar',
        child: FilledButton.icon(onPressed: alTocar, style: estilo, icon: icono, label: const Text('Excel')),
      ),
    );
  }

  Future<void> _exportarExcel() async {
    setState(() => _exportando = true);
    try {
      final r = await compartirExcel(datos);
      if (r.status == ShareResultStatus.success) {
        _avisar(Icons.check_circle_rounded, 'Excel listo: ${nombreArchivoExcel()}');
      }
    } catch (e) {
      _avisar(Icons.error_outline_rounded, 'No se pudo exportar el Excel: $e');
    } finally {
      if (mounted) setState(() => _exportando = false);
    }
  }

  Widget _contenidoTabla(double precio) {
    if (datos.trabajadores.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Column(children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: cs.primaryContainer, shape: BoxShape.circle),
              child: Icon(Icons.groups_rounded, size: 44, color: cs.onPrimaryContainer),
            ),
            const SizedBox(height: 12),
            const Text('No hay pescadores en la tabla',
                textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 4),
            Text('Agregue los pescadores que van a registrar su pesca',
                textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => _dialogoTrabajador(),
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Agregar pescador'),
            ),
          ]),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: _tabla(precio)),
      ),
      const SizedBox(height: 14),
      _totalPagoTodos(precio),
      const SizedBox(height: 8),
    ]);
  }

  /// Recuadro aparte, debajo de la tabla, con el pago total de todos los pescadores.
  Widget _totalPagoTodos(double precio) {
    final n = datos.trabajadores.length;
    final totalLb = datos.librasTotales;
    final total = totalLb * precio;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [azulOscuro, azul],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [BoxShadow(color: azul.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), shape: BoxShape.circle),
          child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 26),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Pago total de todos los pescadores',
                style: TextStyle(color: Color(0xDDFFFFFF), fontWeight: FontWeight.w600, fontSize: 13)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(fmtPesos.format(total),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 26)),
            ),
            const SizedBox(height: 2),
            Text(
              precio > 0
                  ? '${n == 1 ? '1 pescador' : '$n pescadores'} · ${fmtLb.format(totalLb)} lb × ${fmtPesos.format(precio)}'
                  : 'Defina el precio por libra para calcular el pago',
              style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 12),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _tabla(double precio) {
    const negrita = TextStyle(fontWeight: FontWeight.w800);
    final totalLb = datos.librasTotales;

    return DataTable(
      headingRowColor: WidgetStatePropertyAll(cs.primaryContainer.withValues(alpha: 0.6)),
      columnSpacing: 18,
      horizontalMargin: 12,
      dataRowMinHeight: 58,
      dataRowMaxHeight: 62,
      headingRowHeight: 58,
      dividerThickness: 0.5,
      columns: const [
        DataColumn(label: Text('Pescador', style: negrita)),
        DataColumn(label: Text('Cédula', style: negrita)),
        DataColumn(numeric: true, label: Text('Libras', textAlign: TextAlign.center, style: negrita)),
        DataColumn(numeric: true, label: Text('A pagar', style: negrita)),
        DataColumn(label: Text('Quitar', style: negrita)),
      ],
      rows: [
        for (var i = 0; i < datos.trabajadores.length; i++)
          _filaTrabajador(datos.trabajadores[i], i, precio),
        DataRow(
          color: WidgetStatePropertyAll(cs.secondaryContainer.withValues(alpha: 0.6)),
          cells: [
            const DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.functions_rounded, size: 18),
              SizedBox(width: 6),
              Text('TOTAL', style: negrita),
            ])),
            const DataCell(Text('')),
            DataCell(Text(fmtLb.format(totalLb), style: negrita)),
            DataCell(Text(fmtPesos.format(totalLb * precio), style: negrita.copyWith(color: azul))),
            const DataCell(Text('')),
          ],
        ),
      ],
    );
  }

  DataRow _filaTrabajador(Trabajador t, int indice, double precio) {
    final lb = datos.libras(t);
    final color = colorDe(indice);
    return DataRow(cells: [
      DataCell(
        Row(mainAxisSize: MainAxisSize.min, children: [
          AvatarTrabajador(nombre: t.nombre, color: color),
          const SizedBox(width: 8),
          Text(t.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(width: 4),
          Icon(Icons.edit_rounded, size: 14, color: cs.outline),
        ]),
        onTap: () => _dialogoTrabajador(t: t),
      ),
      DataCell(Text(t.cedula, style: TextStyle(color: cs.onSurfaceVariant))),
      DataCell(_casillaLibras(t, indice)),
      DataCell(Pildora(icono: Icons.payments_rounded, texto: fmtPesos.format(lb * precio), color: azul)),
      DataCell(
        Presionable(
          child: IconButton(
            tooltip: 'Quitar a ${t.nombre}',
            onPressed: () => _quitarTrabajador(t),
            style: IconButton.styleFrom(backgroundColor: Colors.red.withValues(alpha: 0.1)),
            icon: Icon(Icons.delete_outline_rounded, color: Colors.red.shade700),
          ),
        ),
      ),
    ]);
  }

  Widget _casillaLibras(Trabajador t, int indice) {
    final lb = datos.libras(t);
    final color = colorDe(indice);
    final lleno = lb > 0;
    return Presionable(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _dialogoLibras(t, indice),
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOut,
            width: 90,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: lleno ? color.withValues(alpha: 0.13) : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: lleno ? color.withValues(alpha: 0.45) : cs.outlineVariant),
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: lleno
                  ? Text('${fmtLb.format(lb)} lb',
                      key: ValueKey(lb),
                      style: TextStyle(fontWeight: FontWeight.w800, color: Color.lerp(color, cs.onSurface, 0.3)))
                  : Icon(Icons.add_rounded, key: const ValueKey('vacio'), size: 18, color: cs.outline),
            ),
          ),
        ),
      ),
    );
  }

  Widget _creditos() => Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            color: azul.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(30),
          ),
          child: const Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.set_meal_rounded, color: azul, size: 18),
            SizedBox(width: 8),
            Text('Hecho por Daniel Rojas Arevalo',
                style: TextStyle(color: azul, fontWeight: FontWeight.w800, fontSize: 15)),
            SizedBox(width: 10),
            Text('v$versionApp', style: TextStyle(color: azul, fontSize: 12)),
          ]),
        ),
      );
}
