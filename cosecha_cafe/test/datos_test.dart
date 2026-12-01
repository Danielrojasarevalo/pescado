import 'package:cosecha_pescado/datos.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('agrega, pesa y paga', () async {
    final d = Datos();
    d.agregarTrabajador('Juan', '123');
    final t = d.trabajadores.first;

    d.ponerLibras(t, 12.5);
    d.ponerPrecio(3000);

    expect(d.libras(t), 12.5);
    expect(d.librasTotales, 12.5);
    expect(d.librasTotales * d.precio, 37500);

    d.eliminarTrabajador(t);
    expect(d.trabajadores, isEmpty);
    expect(d.librasTotales, 0);
  });
}
