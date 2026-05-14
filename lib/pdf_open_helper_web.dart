import 'package:web/web.dart' as web;

Future<void> openPayslipPdfImpl(String url, String fileName) async {
  web.HTMLAnchorElement()
    ..href = url
    ..target = '_blank'
    ..download = fileName
    ..click();
}
