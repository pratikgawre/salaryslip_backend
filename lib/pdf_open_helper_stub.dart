import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:printing/printing.dart';

Future<void> openPayslipPdfImpl(String url, String fileName) async {
  final response = await Dio().get<List<int>>(
    url,
    options: Options(responseType: ResponseType.bytes),
  );

  final bytes = Uint8List.fromList(response.data ?? const <int>[]);
  await Printing.sharePdf(bytes: bytes, filename: fileName);
}
