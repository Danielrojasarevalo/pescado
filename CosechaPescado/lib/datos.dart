import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Un pescador recolector de pesca.
class Trabajador {
  final String id;
  String nombre;
  String cedula;

  Trabajador({required this.id, required this.nombre, required this.cedula});

  Map<String, dynamic> toJson() => {'id': id, 'nombre': nombre, 'cedula': cedula};

  factory Trabajador.fromJson(Map<String, dynamic> j) =>
      Trabajador(id: j['id'], nombre: j['nombre'], cedula: j['cedula']);
}

int _contadorIds = 0;
String _nuevoId() => '${DateTime.now().microsecondsSinceEpoch}-${_contadorIds++}';

/// Guarda todos los datos de la app en el teléfono (shared_preferences).
///
/// Es una sola lista de trabajadores: una única tabla, no por semanas.
/// Cada trabajador guarda sus libras de pesca.
class Datos extends ChangeNotifier {
  static const _clave = 'cosecha_pescado_v1';

  /// Única lista de trabajadores.
  final List<Trabajador> _trabajadores = [];

  /// Libras por trabajador. Clave: idTrabajador.
  final Map<String, double> _pesos = {};

  /// Precio por libra (COP). Un solo precio para toda la tabla.
  double _precio = 0;

  Future<void> cargar() async {
    try {
      await _leer();
    } catch (e) {
      // Datos guardados dañados: se empieza vacío en lugar de cerrar la app.
      debugPrint('No se pudieron leer los datos guardados: $e');
      _trabajadores.clear();
      _pesos.clear();
      _precio = 0;
    }
    notifyListeners();
  }

  Future<void> _leer() async {
    final prefs = await SharedPreferences.getInstance();
    final texto = prefs.getString(_clave);
    if (texto == null) return;
    final j = jsonDecode(texto) as Map<String, dynamic>;
    _pesos
      ..clear()
      ..addAll((j['pesos'] as Map).map((k, v) => MapEntry(k as String, (v as num).toDouble())));
    _precio = (j['precio'] as num?)?.toDouble() ?? 0;
    _trabajadores.clear();
    if (j['trabajadores'] != null) {
      _trabajadores.addAll((j['trabajadores'] as List).map((e) => Trabajador.fromJson(e)));
    }
  }

  Future<void> _guardar() async {
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _clave,
      jsonEncode({
        'trabajadores': _trabajadores.map((t) => t.toJson()).toList(),
        'pesos': _pesos,
        'precio': _precio,
      }),
    );
  }

  // ---------- Trabajadores ----------

  List<Trabajador> get trabajadores => List.unmodifiable(_trabajadores);

  bool cedulaExiste(String cedula, {String? exceptoId}) =>
      _trabajadores.any((t) => t.cedula == cedula && t.id != exceptoId);

  void agregarTrabajador(String nombre, String cedula) {
    _trabajadores.add(Trabajador(id: _nuevoId(), nombre: nombre, cedula: cedula));
    _guardar();
  }

  void editarTrabajador(Trabajador t, String nombre, String cedula) {
    t.nombre = nombre;
    t.cedula = cedula;
    _guardar();
  }

  void eliminarTrabajador(Trabajador t) {
    _trabajadores.removeWhere((x) => x.id == t.id);
    _pesos.remove(t.id);
    _guardar();
  }

  // ---------- Libras ----------

  double libras(Trabajador t) => _pesos[t.id] ?? 0;

  void ponerLibras(Trabajador t, double? lb) {
    if (lb == null || lb <= 0) {
      _pesos.remove(t.id);
    } else {
      _pesos[t.id] = lb;
    }
    _guardar();
  }

  double get librasTotales => _trabajadores.fold(0.0, (s, t) => s + libras(t));

  // ---------- Precio por libra ----------

  double get precio => _precio;

  void ponerPrecio(double precio) {
    _precio = precio;
    _guardar();
  }
}
