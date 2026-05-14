import 'pdf_open_helper_stub.dart'
    if (dart.library.html) 'pdf_open_helper_web.dart';

Future<void> openPayslipPdf(String url, String fileName) {
  return openPayslipPdfImpl(url, fileName);
}
