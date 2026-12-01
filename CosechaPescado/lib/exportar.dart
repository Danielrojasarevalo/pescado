import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import 'datos.dart';

const _mimeXlsx = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

String nombreArchivoExcel() => 'Cosecha_Pescado_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.xlsx';

/// Crea el archivo de Excel (.xlsx) con la única tabla de la app.
Uint8List crearExcel(Datos datos) {
  final trabajadores = datos.trabajadores;
  final precio = datos.precio;

  final excel = Excel.createExcel();
  final nombreHoja = 'Cosecha de Pescado';
  excel.rename(excel.getDefaultSheet() ?? 'Sheet1', nombreHoja);
  final hoja = excel[nombreHoja];

  // ---------- Estilos ----------
  final azul = ExcelColor.fromHexString('FF1565C0');
  final azulClaro = ExcelColor.fromHexString('FFE3F2FD');
  final borde = Border(borderStyle: BorderStyle.Thin, borderColorHex: ExcelColor.fromHexString('FF90CAF9'));
  const formatoLb = CustomNumericNumFormat(formatCode: '#,##0.0');
  const formatoPesos = CustomNumericNumFormat(formatCode: '"\$" #,##0');

  CellStyle celda({
    bool negrita = false,
    ExcelColor? fondo,
    ExcelColor? letra,
    NumFormat numero = NumFormat.standard_0,
    HorizontalAlign alinear = HorizontalAlign.Left,
  }) =>
      CellStyle(
        bold: negrita,
        backgroundColorHex: fondo ?? ExcelColor.none,
        fontColorHex: letra ?? ExcelColor.black,
        numberFormat: numero,
        horizontalAlign: alinear,
        verticalAlign: VerticalAlign.Center,
        leftBorder: borde,
        rightBorder: borde,
        topBorder: borde,
        bottomBorder: borde,
      );

  void poner(int col, int fila, CellValue? valor, [CellStyle? estilo]) =>
      hoja.updateCell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: fila), valor, cellStyle: estilo);

  // ---------- Encabezado del documento ----------
  poner(0, 0, TextCellValue('Cosecha de Pescado · Libras de los pescadores'),
      CellStyle(bold: true, fontSize: 16, fontColorHex: azul));
  poner(0, 1, TextCellValue('Precio por libra:'), CellStyle(bold: true));
  poner(1, 1, DoubleCellValue(precio), CellStyle(bold: true, numberFormat: formatoPesos, fontColorHex: azul));

  // ---------- Encabezados de la tabla ----------
  const filaTitulos = 3;
  final estiloTitulo =
      celda(negrita: true, fondo: azul, letra: ExcelColor.white, alinear: HorizontalAlign.Center);
  const titulos = ['Pescador', 'Cédula', 'Libras', 'A pagar'];
  for (var c = 0; c < titulos.length; c++) {
    poner(c, filaTitulos, TextCellValue(titulos[c]), estiloTitulo);
  }

  // ---------- Filas de pescadores ----------
  var fila = filaTitulos + 1;
  for (final t in trabajadores) {
    final lb = datos.libras(t);
    poner(0, fila, TextCellValue(t.nombre), celda());
    poner(1, fila, TextCellValue(t.cedula), celda());
    poner(2, fila, DoubleCellValue(lb), celda(numero: formatoLb));
    poner(3, fila, DoubleCellValue(lb * precio), celda(negrita: true, numero: formatoPesos, letra: azul));
    fila++;
  }

  // ---------- Fila de totales ----------
  final totalLb = datos.librasTotales;
  final estiloTotal = celda(negrita: true, fondo: azulClaro, numero: formatoLb);
  poner(0, fila, TextCellValue('TOTAL'), celda(negrita: true, fondo: azulClaro));
  poner(1, fila, TextCellValue('${trabajadores.length} pescadores'), celda(fondo: azulClaro));
  poner(2, fila, DoubleCellValue(totalLb), estiloTotal);
  poner(3, fila, DoubleCellValue(totalLb * precio),
      celda(negrita: true, fondo: azulClaro, numero: formatoPesos, letra: azul));

  // ---------- Pie ----------
  poner(0, fila + 2, TextCellValue('Exportado el ${DateFormat('d/MM/yyyy HH:mm').format(DateTime.now())}'),
      CellStyle(italic: true, fontColorHex: ExcelColor.grey));
  poner(0, fila + 3, TextCellValue('Hecho por Daniel Rojas Arevalo'), CellStyle(bold: true, fontColorHex: azul));

  // ---------- Anchos de columna ----------
  hoja.setColumnWidth(0, 26);
  hoja.setColumnWidth(1, 15);
  hoja.setColumnWidth(2, 11);
  hoja.setColumnWidth(3, 15);

  return Uint8List.fromList(excel.encode()!);
}

/// Crea el Excel de la tabla y abre el menú de compartir del celular
/// (WhatsApp, Drive, Archivos...). En el navegador lo descarga.
Future<ShareResult> compartirExcel(Datos datos) {
  final nombre = nombreArchivoExcel();
  final bytes = crearExcel(datos);
  return SharePlus.instance.share(ShareParams(
    files: [XFile.fromData(bytes, name: nombre, mimeType: _mimeXlsx)],
    fileNameOverrides: [nombre],
    title: 'Cosecha de Pescado',
    subject: 'Libras de los pescadores',
    downloadFallbackEnabled: true,
  ));
}
