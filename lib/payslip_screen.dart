import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:dio/dio.dart';
import 'package:pdf/pdf.dart' as pdf_lib;
import 'package:pdf/widgets.dart' as pw;

import 'api_config.dart';
import 'pdf_save_helper.dart';
import 'payslip_history_screen.dart';

class PayslipScreen extends StatefulWidget {
  const PayslipScreen({super.key});

  @override
  State<PayslipScreen> createState() => _PayslipScreenState();
}

class _PayslipScreenState extends State<PayslipScreen> {
  static const logoPath = 'assets/logo_cropped.png';
  static const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  static const years = [
    '2021',
    '2022',
    '2023',
    '2024',
    '2025',
    '2026',
    '2027',
    '2028',
  ];
  static const indianBanks = [
    'Axis Bank Limited',
    'Bandhan Bank Limited',
    'Bank of Baroda',
    'Bank of India',
    'Bank of Maharashtra',
    'Canara Bank',
    'Central Bank of India',
    'City Union Bank Limited',
    'CSB Bank Limited',
    'DCB Bank Limited',
    'Dhanlaxmi Bank Limited',
    'Federal Bank Limited',
    'HDFC Bank Limited',
    'ICICI Bank Limited',
    'IDBI Bank Limited',
    'IDFC FIRST Bank Limited',
    'Indian Bank',
    'Indian Overseas Bank',
    'IndusInd Bank Limited',
    'Jammu & Kashmir Bank Limited',
    'Karnataka Bank Limited',
    'Karur Vysya Bank Limited',
    'Kotak Mahindra Bank Limited',
    'Nainital Bank Limited',
    'Punjab & Sind Bank',
    'Punjab National Bank',
    'RBL Bank Limited',
    'South Indian Bank Limited',
    'State Bank of India',
    'Tamilnad Mercantile Bank Limited',
    'UCO Bank',
    'Union Bank of India',
    'YES Bank Limited',
  ];

  final package = TextEditingController();
  final paidSalary = TextEditingController();
  final totalDays = TextEditingController(text: '30');
  final presentDays = TextEditingController();
  final absentDays = TextEditingController();
  final employeeCode = TextEditingController();
  final name = TextEditingController();
  final designation = TextEditingController();
  final department = TextEditingController();
  final location = TextEditingController(text: 'Nagpur');
  final bankName = TextEditingController();
  final bankAccount = TextEditingController();
  final uan = TextEditingController();
  final pan = TextEditingController();
  final aadharNo = TextEditingController();
  final bankNameFocusNode = FocusNode();

  String? selectedMonth;
  String? selectedYear;
  String? message;
  bool showRequiredErrors = false;

  @override
  void dispose() {
    package.dispose();
    paidSalary.dispose();
    totalDays.dispose();
    presentDays.dispose();
    absentDays.dispose();
    employeeCode.dispose();
    name.dispose();
    designation.dispose();
    department.dispose();
    location.dispose();
    bankName.dispose();
    bankAccount.dispose();
    uan.dispose();
    pan.dispose();
    aadharNo.dispose();
    bankNameFocusNode.dispose();
    super.dispose();
  }

  SalaryBreakup get salary {
    final calculatePf = RegExp(r'^\d{12}$').hasMatch(uan.text.trim());
    final paidAmount = _num(paidSalary.text);

    if (paidAmount > 0) {
      return SalaryBreakup.fromPaidSalary(
        paidSalary: paidAmount,
        totalDays: _num(totalDays.text),
        presentDays: _num(presentDays.text),
        absentDays: _num(absentDays.text),
        calculatePf: calculatePf,
      );
    }

    return SalaryBreakup.fromInputs(
      annualPackage: _num(package.text),
      totalDays: _num(totalDays.text),
      presentDays: _num(presentDays.text),
      absentDays: _num(absentDays.text),
      calculatePf: calculatePf,
    );
  }

  String get payslipMonth {
    if (selectedMonth == null || selectedYear == null) return '';
    return '$selectedMonth $selectedYear';
  }

  double _num(String value) => double.tryParse(value.trim()) ?? 0;

  int? get _selectedMonthNumber {
    final month = selectedMonth;
    if (month == null) return null;
    final index = months.indexOf(month);
    return index == -1 ? null : index + 1;
  }

  int? get _selectedYearNumber => int.tryParse(selectedYear ?? '');

  void _syncTotalDaysFromSelectedMonth() {
    final monthNumber = _selectedMonthNumber;
    final yearNumber = _selectedYearNumber;
    if (monthNumber == null || yearNumber == null) {
      totalDays.clear();
      absentDays.clear();
      return;
    }

    final daysInMonth = DateTime(yearNumber, monthNumber + 1, 0).day;
    totalDays.text = daysInMonth.toString();
    _syncAbsentDaysFromPresentDays();
  }

  void _syncAbsentDaysFromPresentDays() {
    final total = int.tryParse(totalDays.text.trim());
    final present = int.tryParse(presentDays.text.trim());

    if (total == null || present == null) {
      absentDays.clear();
      return;
    }

    final absent = (total - present).clamp(0, total);
    absentDays.text = absent.toString();
  }

  Future<void> generatePDF() async {
    if (_hasMissingRequiredFields()) {
      setState(() {
        showRequiredErrors = true;
        message = 'Please fill all mandatory fields marked with *.';
      });
      return;
    }

    final attendanceValidationMessage = _validateAttendanceDetails();
    if (attendanceValidationMessage != null) {
      setState(() => message = attendanceValidationMessage);
      return;
    }

    final validationMessage = _validateStatutoryDetails();
    if (validationMessage != null) {
      setState(() => message = validationMessage);
      return;
    }

    final payslipFileName = _payslipFileName();
    final pdf = pw.Document(title: payslipFileName);
    final data = salary;
    final logoBytes = await rootBundle.load(logoPath);
    final logo = pw.MemoryImage(Uint8List.view(logoBytes.buffer));

    pdf.addPage(
      pw.Page(
        pageFormat: pdf_lib.PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(12),
        build: (context) => _pdfPayslip(data, logo),
      ),
    );

    final pdfBytes = await pdf.save();
    var resultMessage = 'PDF generated and saved to MongoDB.';

    try {
      await _uploadPayslip(pdfBytes, data);
    } catch (error) {
      resultMessage =
          'PDF generated, but MongoDB upload failed. Start the backend and check MongoDB connection.';
    }

    final saved = await savePdfBytes(
      bytes: pdfBytes,
      fileName: '$payslipFileName.pdf',
    );

    if (!mounted) return;

    setState(
      () => message = saved
          ? resultMessage
          : 'PDF generated, but save was cancelled.',
    );
  }

  Future<void> _uploadPayslip(Uint8List pdfBytes, SalaryBreakup data) async {
    final fileName = '${_payslipFileName()}.pdf';

    final formData = FormData.fromMap({
      'file': MultipartFile.fromBytes(
        pdfBytes,
        filename: fileName,
        contentType: DioMediaType('application', 'pdf'),
      ),
      'employeeId': employeeCode.text.trim(),
      'employeeName': name.text.trim(),
      'month': payslipMonth,
      'year': selectedYear ?? '',
      'designation': designation.text.trim(),
      'department': department.text.trim(),
      'location': location.text.trim(),
      'bankName': bankName.text.trim(),
      'bankAccount': bankAccount.text.trim(),
      'uan': uan.text.trim(),
      'pan': pan.text.trim(),
      'aadharNo': aadharNo.text.trim(),
      'annualPackage': data.annualPackage.toStringAsFixed(2),
      'monthlyPackage': data.monthlyPackage.toStringAsFixed(2),
      'netPay': data.netPay.toStringAsFixed(2),
      'presentDays': data.presentDays.toStringAsFixed(1),
      'totalDays': data.totalDays.toStringAsFixed(0),
    });

    await Dio().post(ApiConfig.payslipsUrl, data: formData);
  }

  String _safeFilePart(String value) {
    final cleaned = value
        .trim()
        .replaceAll(RegExp(r'[<>:"/\\|?*]+'), '')
        .replaceAll(RegExp(r'\s+'), ' ');
    return cleaned.isEmpty ? 'salary_slip' : cleaned;
  }

  String _payslipFileName() {
    final employeeName = _safeFilePart(name.text);
    final monthYear = _safeFilePart(
      '${selectedMonth ?? ''}${selectedYear ?? ''}',
    );
    return 'KIPL-$employeeName-$monthYear';
  }

  void _clearFormFields() {
    selectedMonth = null;
    selectedYear = null;
    showRequiredErrors = false;
    package.clear();
    paidSalary.clear();
    totalDays.clear();
    presentDays.clear();
    absentDays.clear();
    employeeCode.clear();
    name.clear();
    designation.clear();
    department.clear();
    location.text = 'Nagpur';
    bankName.clear();
    bankAccount.clear();
    uan.clear();
    pan.clear();
    aadharNo.clear();
  }

  String? _validateStatutoryDetails() {
    final trimmedUan = uan.text.trim();
    final trimmedAadhar = aadharNo.text.trim();
    final trimmedPan = pan.text.trim();

    if (trimmedUan.isNotEmpty && !RegExp(r'^\d{12}$').hasMatch(trimmedUan)) {
      return 'UAN must be a 12 digit number.';
    }
    if (trimmedAadhar.isNotEmpty &&
        !RegExp(r'^\d{12}$').hasMatch(trimmedAadhar)) {
      return 'Aadhar No must be a 12 digit number.';
    }
    if (trimmedPan.isNotEmpty &&
        !RegExp(r'^[A-Za-z0-9]{10}$').hasMatch(trimmedPan)) {
      return 'PAN must be a 10 character alphanumeric code.';
    }

    return null;
  }

  String? _validateAttendanceDetails() {
    return _presentDaysErrorText();
  }

  String? _presentDaysErrorText() {
    final total = int.tryParse(totalDays.text.trim());
    final present = int.tryParse(presentDays.text.trim());

    if (total != null && present != null && present > total) {
      return 'Present Days cannot be greater than Total Days.';
    }

    return null;
  }

  bool _hasMissingRequiredFields() {
    return selectedMonth == null ||
        selectedYear == null ||
        employeeCode.text.trim().isEmpty ||
        name.text.trim().isEmpty ||
        designation.text.trim().isEmpty ||
        department.text.trim().isEmpty ||
        package.text.trim().isEmpty ||
        aadharNo.text.trim().isEmpty ||
        pan.text.trim().isEmpty;
  }

  bool _requiredError(TextEditingController controller) {
    return showRequiredErrors && controller.text.trim().isEmpty;
  }

  String _requiredMessage(String label) {
    return '${label.replaceAll('*', '').trim()} is required';
  }

  @override
  Widget build(BuildContext context) {
    final data = salary;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compact = screenWidth < 430;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          compact ? 'Payslip Generator' : 'Kavya Infoweb Payslip Generator',
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          compact
              ? IconButton(
                  tooltip: 'Logout',
                  onPressed: () =>
                      Navigator.of(context).pushReplacementNamed('/'),
                  icon: const Icon(Icons.logout),
                )
              : TextButton.icon(
                  onPressed: () =>
                      Navigator.of(context).pushReplacementNamed('/'),
                  icon: const Icon(Icons.logout),
                  label: const Text('Logout'),
                ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          24 + MediaQuery.viewPaddingOf(context).bottom,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _pageHeader(),
                if (message != null) ...[
                  const SizedBox(height: 10),
                  Text(message!, style: const TextStyle(color: Colors.red)),
                ],
                const SizedBox(height: 18),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth > 820;
                    if (!wide) {
                      return Column(
                        children: [
                          _formCard(),
                          const SizedBox(height: 16),
                          _previewCard(data),
                        ],
                      );
                    }

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: _formCard()),
                        const SizedBox(width: 16),
                        Expanded(flex: 2, child: _previewCard(data)),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pageHeader() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 620;
        final logoWidth = compact && constraints.maxWidth < 280
            ? constraints.maxWidth
            : compact
            ? 260.0
            : 260.0;

        final historyButton = OutlinedButton.icon(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PayslipHistoryScreen()),
            );
          },
          icon: const Icon(Icons.history),
          label: const Text('History'),
        );

        final clearButton = OutlinedButton.icon(
          onPressed: () {
            setState(() {
              _clearFormFields();
              message = null;
            });
          },
          icon: const Icon(Icons.clear_all),
          label: const Text('Clear All'),
        );

        final generateButton = FilledButton.icon(
          onPressed: generatePDF,
          icon: const Icon(Icons.picture_as_pdf),
          label: Text(compact ? 'Generate PDF' : 'Generate Salary Slip PDF'),
        );

        final logo = Image.asset(
          logoPath,
          width: logoWidth,
          height: compact ? 96 : 120,
          fit: BoxFit.contain,
        );

        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: logo),
              const SizedBox(height: 12),
              clearButton,
              const SizedBox(height: 10),
              historyButton,
              const SizedBox(height: 10),
              generateButton,
            ],
          );
        }

        return Row(
          children: [
            logo,
            const Spacer(),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.end,
              children: [clearButton, historyButton, generateButton],
            ),
          ],
        );
      },
    );
  }

  Widget _formCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle('Employee Information'),
            _grid([
              _dropdown(
                'Month *',
                selectedMonth,
                months,
                (value) => setState(() {
                  selectedMonth = value;
                  _syncTotalDaysFromSelectedMonth();
                  message = null;
                }),
                requiredError: showRequiredErrors && selectedMonth == null,
              ),
              _dropdown(
                'Year *',
                selectedYear,
                years,
                (value) => setState(() {
                  selectedYear = value;
                  _syncTotalDaysFromSelectedMonth();
                  message = null;
                }),
                requiredError: showRequiredErrors && selectedYear == null,
              ),
              _input(
                'Employee Code *',
                employeeCode,
                alphanumeric: true,
                requiredError: _requiredError(employeeCode),
              ),
              _input('Name *', name, requiredError: _requiredError(name)),
              _input(
                'Designation *',
                designation,
                requiredError: _requiredError(designation),
              ),
              _input(
                'Department *',
                department,
                requiredError: _requiredError(department),
              ),
              _input('Location', location),
            ]),
            const SizedBox(height: 18),
            _sectionTitle('Attendance & Package'),
            _grid([
              _input(
                'Annual Package *',
                package,
                number: true,
                requiredError: _requiredError(package),
              ),
              _input('Paid Salary / Net Pay', paidSalary, number: true),
              _input('Total Days', totalDays, number: true, readOnly: true),
              _input(
                'Present Days',
                presentDays,
                number: true,
                onChanged: (_) => _syncAbsentDaysFromPresentDays(),
                errorText: _presentDaysErrorText(),
              ),
              _input('Absent Days', absentDays, number: true, readOnly: true),
            ]),
            const SizedBox(height: 18),
            _sectionTitle('Bank & Statutory Details'),
            _grid([
              _searchableDropdown(
                'Bank Name',
                bankName,
                bankNameFocusNode,
                indianBanks,
              ),
              _input('Bank Account No', bankAccount, number: true),
              _input('UAN', uan, number: true, maxLength: 12),
              _input(
                'Aadhar No *',
                aadharNo,
                number: true,
                maxLength: 12,
                requiredError: _requiredError(aadharNo),
              ),
              _input(
                'PAN *',
                pan,
                alphanumeric: true,
                maxLength: 10,
                requiredError: _requiredError(pan),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _previewCard(SalaryBreakup data) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Image.asset(
                  logoPath,
                  width: 190,
                  height: 92,
                  fit: BoxFit.contain,
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Monthly Salary Preview',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _smallLine('For Month', payslipMonth),
            _smallLine('Employee Code', employeeCode.text),
            _smallLine('Employee', name.text),
            _smallLine('Designation', designation.text),
            _smallLine('Annual Package', _money(data.annualPackage)),
            if (paidSalary.text.trim().isNotEmpty)
              _smallLine('Paid Salary Input', _money(_num(paidSalary.text))),
            _smallLine('Monthly Full', _money(data.monthlyPackage)),
            _smallLine('Effective Days', data.presentDays.toStringAsFixed(1)),
            const Divider(height: 28),
            _amountLine('Actual Earnings', data.actualEarnings),
            _amountLine('Deductions', data.totalDeductions, deduction: true),
            const Divider(height: 28),
            _amountLine('Net Pay', data.netPay, strong: true),
          ],
        ),
      ),
    );
  }

  Widget _grid(List<Widget> children) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth > 680
            ? (constraints.maxWidth - 12) / 2
            : constraints.maxWidth;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: children
              .map((child) => SizedBox(width: width, child: child))
              .toList(),
        );
      },
    );
  }

  Widget _input(
    String label,
    TextEditingController controller, {
    bool number = false,
    bool alphanumeric = false,
    int? maxLength,
    String? hint,
    bool readOnly = false,
    bool requiredError = false,
    String? errorText,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: controller,
      readOnly: readOnly,
      keyboardType: number ? TextInputType.number : TextInputType.text,
      textCapitalization: alphanumeric
          ? TextCapitalization.characters
          : TextCapitalization.none,
      inputFormatters: [
        if (number) FilteringTextInputFormatter.digitsOnly,
        if (alphanumeric)
          FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
        if (maxLength != null) LengthLimitingTextInputFormatter(maxLength),
        if (alphanumeric) UpperCaseTextFormatter(),
      ],
      onChanged: (value) => setState(() {
        onChanged?.call(value);
        message = null;
      }),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        errorText:
            errorText ?? (requiredError ? _requiredMessage(label) : null),
        border: const OutlineInputBorder(),
        counterText: '',
      ),
    );
  }

  Widget _searchableDropdown(
    String label,
    TextEditingController controller,
    FocusNode focusNode,
    List<String> options, {
    bool requiredError = false,
  }) {
    return RawAutocomplete<String>(
      textEditingController: controller,
      focusNode: focusNode,
      displayStringForOption: (option) => option,
      optionsBuilder: (textEditingValue) {
        final query = textEditingValue.text.trim().toLowerCase();
        if (query.isEmpty) return options;
        return options.where((option) => option.toLowerCase().contains(query));
      },
      onSelected: (option) => setState(() {
        controller.text = option;
        message = null;
      }),
      fieldViewBuilder:
          (context, fieldController, fieldFocusNode, onFieldSubmitted) {
            return TextField(
              controller: fieldController,
              focusNode: fieldFocusNode,
              onChanged: (_) => setState(() => message = null),
              decoration: InputDecoration(
                labelText: label,
                errorText: requiredError ? _requiredMessage(label) : null,
                border: const OutlineInputBorder(),
                suffixIcon: const Icon(Icons.search),
              ),
            );
          },
      optionsViewBuilder: (context, onSelected, filteredOptions) {
        final visibleOptions = filteredOptions.toList();
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240, maxWidth: 520),
              child: ListView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: visibleOptions.length,
                itemBuilder: (context, index) {
                  final option = visibleOptions[index];
                  return ListTile(
                    dense: true,
                    title: Text(option),
                    onTap: () => onSelected(option),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _dropdown(
    String label,
    String? value,
    List<String> options,
    ValueChanged<String?> onChanged, {
    bool requiredError = false,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      items: options
          .map(
            (option) =>
                DropdownMenuItem<String>(value: option, child: Text(option)),
          )
          .toList(),
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        errorText: requiredError ? _requiredMessage(label) : null,
        border: const OutlineInputBorder(),
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _smallLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(width: 120, child: Text(label)),
          Expanded(
            child: Text(
              value.isEmpty ? '-' : value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _amountLine(
    String label,
    double value, {
    bool deduction = false,
    bool strong = false,
  }) {
    final style = TextStyle(
      fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
      color: deduction ? Colors.red.shade700 : null,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: strong ? style : null)),
          Text(_money(value), style: style),
        ],
      ),
    );
  }

  pw.Widget _pdfPayslip(SalaryBreakup data, pw.ImageProvider logo) {
    return pw.Column(
      children: [
        pw.Container(
          decoration: pw.BoxDecoration(border: pw.Border.all(width: 1)),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              _pdfHeader(logo),
              _pdfEmployeeBankBlock(data),
              _pdfSalaryBlock(data),
              _pdfTotalsBlock(data),
            ],
          ),
        ),
        pw.SizedBox(height: 6),
        pw.Text(
          'This is a system generated payslip and does not require signature.',
          style: const pw.TextStyle(fontSize: 11),
        ),
      ],
    );
  }

  pw.Widget _pdfHeader(pw.ImageProvider logo) {
    return pw.Container(
      height: 112,
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(width: 1)),
      ),
      child: pw.Stack(
        children: [
          pw.Positioned(
            left: 18,
            top: 12,
            child: pw.Image(
              logo,
              width: 260,
              height: 92,
              fit: pw.BoxFit.contain,
            ),
          ),
          pw.Center(
            child: pw.Column(
              mainAxisSize: pw.MainAxisSize.min,
              children: [
                pw.Text(
                  'KAVYA INFOWEB PVT. LTD.',
                  style: pw.TextStyle(
                    fontSize: 17,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  'Flat 201, Manorama Apartment, Plot No 54, near Bharat Petroleum,',
                  style: const pw.TextStyle(fontSize: 10),
                ),
                pw.Text(
                  'kukde layout, Rameshwari, Nagpur, Maharashtra 440027',
                  style: const pw.TextStyle(fontSize: 10),
                ),
                pw.SizedBox(height: 10),
                pw.Text(
                  'Payslip for the month of ${payslipMonth.isEmpty ? '-' : payslipMonth}',
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _pdfEmployeeBankBlock(SalaryBreakup data) {
    return pw.Container(
      height: 150,
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(width: 1)),
      ),
      child: pw.Row(
        children: [
          pw.Expanded(
            child: pw.Padding(
              padding: const pw.EdgeInsets.fromLTRB(5, 5, 12, 5),
              child: pw.Column(
                children: [
                  _pdfInfoRow('Employee Code:', employeeCode.text),
                  _pdfInfoRow('Name:', name.text),
                  _pdfInfoRow('Designation:', designation.text),
                  _pdfInfoRow('Department:', department.text),
                  _pdfInfoRow('Location:', location.text),
                  _pdfInfoRow(
                    'Effective Work Days:',
                    data.presentDays.toStringAsFixed(1),
                  ),
                  _pdfInfoRow(
                    'Days In Month:',
                    data.totalDays.toStringAsFixed(0),
                  ),
                ],
              ),
            ),
          ),
          pw.Container(width: 1, color: pdf_lib.PdfColors.black),
          pw.Expanded(
            child: pw.Padding(
              padding: const pw.EdgeInsets.fromLTRB(5, 5, 12, 5),
              child: pw.Column(
                children: [
                  _pdfInfoRow('Bank Name:', bankName.text),
                  _pdfInfoRow('Bank Account No:', bankAccount.text),
                  _pdfInfoRow('UAN:', uan.text),
                  _pdfInfoRow('Aadhar No:', aadharNo.text),
                  _pdfInfoRow('PAN No:', pan.text),
                  _pdfInfoRow('LOP:', data.absentDays.toStringAsFixed(1)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _pdfSalaryBlock(SalaryBreakup data) {
    return pw.Container(
      height: 145,
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(width: 1)),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Expanded(
            child: pw.Column(
              children: [
                _pdfEarningsHeader(),
                _pdfEarningRow('BASIC', data.basicFull, data.basicActual),
                _pdfEarningRow('HRA', data.hraFull, data.hraActual),
                _pdfEarningRow(
                  'SPECIAL ALLOWANCE',
                  data.specialAllowanceFull,
                  data.specialAllowanceActual,
                ),
                _pdfEarningRow('CONV', data.convFull, data.convActual),
              ],
            ),
          ),
          pw.Container(width: 1, color: pdf_lib.PdfColors.black),
          pw.Expanded(
            child: pw.Column(
              children: [
                _pdfDeductionsHeader(),
                _pdfDeductionRow('PF', data.pf),
                _pdfDeductionRow('GRATUITY', data.gratuityActual),
                _pdfDeductionRow('PROF TAX', data.tax),
              ],
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _pdfTotalsBlock(SalaryBreakup data) {
    return pw.Column(
      children: [
        pw.Container(
          height: 25,
          decoration: const pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(width: 1)),
          ),
          child: pw.Row(
            children: [
              pw.Expanded(child: _pdfTotalEarningsRow(data)),
              pw.Container(width: 1, color: pdf_lib.PdfColors.black),
              pw.Expanded(child: _pdfTotalDeductionsRow(data)),
            ],
          ),
        ),
        pw.Container(
          height: 54,
          padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 8),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                children: [
                  pw.Text(
                    'Net Pay for the month ( Total Earnings - Total Deductions):',
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(width: 80),
                  pw.Text(
                    _amount(data.netPay),
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 10),
              pw.Text(
                '(${numberToWords(data.netPay.round())} Only)',
                style: pw.TextStyle(
                  fontSize: 11,
                  fontStyle: pw.FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  pw.Widget _pdfInfoRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 5),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 125,
            child: pw.Text(label, style: const pw.TextStyle(fontSize: 11)),
          ),
          pw.Expanded(
            child: pw.Text(
              value.trim().isEmpty ? '-' : value.trim(),
              style: const pw.TextStyle(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _pdfEarningsHeader() {
    return pw.Container(
      height: 22,
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(width: 1)),
      ),
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      child: pw.Row(
        children: [
          _pdfBold('Earnings', flex: 6),
          _pdfBold('Full', flex: 2, align: pw.TextAlign.right),
          _pdfBold('Actual', flex: 2, align: pw.TextAlign.right),
        ],
      ),
    );
  }

  pw.Widget _pdfDeductionsHeader() {
    return pw.Container(
      height: 22,
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(width: 1)),
      ),
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      child: pw.Row(
        children: [
          _pdfBold('Deductions', flex: 7),
          _pdfBold('Actual', flex: 3, align: pw.TextAlign.right),
        ],
      ),
    );
  }

  pw.Widget _pdfEarningRow(String label, double full, double actual) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3),
      child: pw.Row(
        children: [
          pw.Expanded(
            flex: 6,
            child: pw.Text(label, style: const pw.TextStyle(fontSize: 11)),
          ),
          pw.Expanded(
            flex: 2,
            child: pw.Text(
              _amount(full),
              textAlign: pw.TextAlign.right,
              style: const pw.TextStyle(fontSize: 11),
            ),
          ),
          pw.Expanded(
            flex: 2,
            child: pw.Text(
              _amount(actual),
              textAlign: pw.TextAlign.right,
              style: const pw.TextStyle(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _pdfDeductionRow(String label, double actual) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3),
      child: pw.Row(
        children: [
          pw.Expanded(
            flex: 7,
            child: pw.Text(label, style: const pw.TextStyle(fontSize: 11)),
          ),
          pw.Expanded(
            flex: 3,
            child: pw.Text(
              _amount(actual),
              textAlign: pw.TextAlign.right,
              style: const pw.TextStyle(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _pdfTotalEarningsRow(SalaryBreakup data) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
      child: pw.Row(
        children: [
          _pdfBold('Total Earnings:Rs.', flex: 6),
          _pdfBold(
            _amount(data.fullEarnings),
            flex: 2,
            align: pw.TextAlign.right,
          ),
          _pdfBold(
            _amount(data.actualEarnings),
            flex: 2,
            align: pw.TextAlign.right,
          ),
        ],
      ),
    );
  }

  pw.Widget _pdfTotalDeductionsRow(SalaryBreakup data) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
      child: pw.Row(
        children: [
          _pdfBold('Total Deductions:', flex: 7),
          _pdfBold('Rs.', flex: 1, align: pw.TextAlign.right),
          _pdfBold(
            _amount(data.totalDeductions),
            flex: 2,
            align: pw.TextAlign.right,
          ),
        ],
      ),
    );
  }

  pw.Widget _pdfBold(
    String text, {
    int flex = 1,
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Expanded(
      flex: flex,
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
      ),
    );
  }

  String _money(double value) => 'Rs. ${_amount(value)}';
  String _amount(double value) => value.toStringAsFixed(2);
}

class SalaryBreakup {
  const SalaryBreakup({
    required this.annualPackage,
    required this.monthlyPackage,
    required this.totalDays,
    required this.presentDays,
    required this.absentDays,
    required this.basicFull,
    required this.hraFull,
    required this.specialAllowanceFull,
    required this.convFull,
    required this.gratuityFull,
    required this.basicActual,
    required this.hraActual,
    required this.specialAllowanceActual,
    required this.convActual,
    required this.gratuityActual,
    required this.pf,
    required this.tax,
  });

  final double annualPackage;
  final double monthlyPackage;
  final double totalDays;
  final double presentDays;
  final double absentDays;
  final double basicFull;
  final double hraFull;
  final double specialAllowanceFull;
  final double convFull;
  final double gratuityFull;
  final double basicActual;
  final double hraActual;
  final double specialAllowanceActual;
  final double convActual;
  final double gratuityActual;
  final double pf;
  final double tax;

  double get fullEarnings =>
      basicFull + hraFull + specialAllowanceFull + convFull;
  double get actualEarnings =>
      basicActual + hraActual + specialAllowanceActual + convActual;
  double get totalDeductions => pf + gratuityActual + tax;
  double get netPay => actualEarnings - totalDeductions;

  factory SalaryBreakup.fromInputs({
    required double annualPackage,
    required double totalDays,
    required double presentDays,
    required double absentDays,
    required bool calculatePf,
  }) {
    final workingDays = totalDays <= 0 ? 30.0 : totalDays;
    final actualPresent = presentDays <= 0
        ? workingDays - absentDays
        : presentDays;
    final payableDays = actualPresent.clamp(0, workingDays).toDouble();
    final ratio = payableDays / workingDays;
    final monthlyPackage = annualPackage / 12;
    final payableMonthlyPackage = monthlyPackage * ratio;

    final basicFull = monthlyPackage * 0.50;
    final hraFull = monthlyPackage * 0.30;
    final convFull = monthlyPackage * 0.05;
    final gratuityFull = basicFull * 15 / 26 / 12;
    final specialAllowanceFull =
        monthlyPackage - (basicFull + hraFull + convFull);

    final basicActual = payableMonthlyPackage * 0.50;
    final hraActual = payableMonthlyPackage * 0.30;
    final convActual = payableMonthlyPackage * 0.05;
    final gratuityActual = basicActual * 15 / 26 / 12;
    final specialAllowanceActual =
        payableMonthlyPackage - (basicActual + hraActual + convActual);
    final pf = calculatePf ? basicActual * 0.12 : 0.0;
    final tax = monthlyPackage >= 15000 ? 200.0 : 0.0;

    return SalaryBreakup(
      annualPackage: annualPackage,
      monthlyPackage: monthlyPackage,
      totalDays: workingDays,
      presentDays: payableDays,
      absentDays: workingDays - payableDays,
      basicFull: basicFull,
      hraFull: hraFull,
      specialAllowanceFull: specialAllowanceFull,
      convFull: convFull,
      gratuityFull: gratuityFull,
      basicActual: basicActual,
      hraActual: hraActual,
      specialAllowanceActual: specialAllowanceActual,
      convActual: convActual,
      gratuityActual: gratuityActual,
      pf: pf,
      tax: tax,
    );
  }

  factory SalaryBreakup.fromPaidSalary({
    required double paidSalary,
    required double totalDays,
    required double presentDays,
    required double absentDays,
    required bool calculatePf,
  }) {
    final workingDays = totalDays <= 0 ? 30.0 : totalDays;
    final actualPresent = presentDays <= 0
        ? workingDays - absentDays
        : presentDays;
    final payableDays = actualPresent.clamp(0, workingDays).toDouble();
    final ratio = payableDays / workingDays;
    final pfRate = calculatePf ? 0.06 : 0.0;
    const gratuityRate = 0.50 * 15 / 26 / 12;
    final netMultiplier = ratio * (1 - pfRate - gratuityRate);

    if (paidSalary <= 0 || netMultiplier <= 0) {
      return SalaryBreakup.fromInputs(
        annualPackage: 0,
        totalDays: workingDays,
        presentDays: payableDays,
        absentDays: workingDays - payableDays,
        calculatePf: calculatePf,
      );
    }

    final candidates = <double>[];
    final monthlyWithoutTax = paidSalary / netMultiplier;
    if (monthlyWithoutTax < 15000) {
      candidates.add(monthlyWithoutTax);
    }

    final monthlyWithTax = (paidSalary + 200) / netMultiplier;
    if (monthlyWithTax >= 15000) {
      candidates.add(monthlyWithTax);
    }

    if (candidates.isEmpty) {
      candidates.add(monthlyWithoutTax);
      candidates.add(monthlyWithTax);
    }

    SalaryBreakup? closest;
    var smallestDifference = double.infinity;

    for (final monthlyPackage in candidates) {
      final breakup = SalaryBreakup.fromInputs(
        annualPackage: monthlyPackage * 12,
        totalDays: workingDays,
        presentDays: payableDays,
        absentDays: workingDays - payableDays,
        calculatePf: calculatePf,
      );
      final difference = (breakup.netPay - paidSalary).abs();
      if (difference < smallestDifference) {
        smallestDifference = difference;
        closest = breakup;
      }
    }

    return closest!;
  }
}

class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}

String numberToWords(int number) {
  if (number == 0) return 'Rupees Zero';

  const ones = [
    '',
    'One',
    'Two',
    'Three',
    'Four',
    'Five',
    'Six',
    'Seven',
    'Eight',
    'Nine',
    'Ten',
    'Eleven',
    'Twelve',
    'Thirteen',
    'Fourteen',
    'Fifteen',
    'Sixteen',
    'Seventeen',
    'Eighteen',
    'Nineteen',
  ];
  const tens = [
    '',
    '',
    'Twenty',
    'Thirty',
    'Forty',
    'Fifty',
    'Sixty',
    'Seventy',
    'Eighty',
    'Ninety',
  ];

  String belowHundred(int value) {
    if (value < 20) return ones[value];
    final ten = tens[value ~/ 10];
    final one = ones[value % 10];
    return one.isEmpty ? ten : '$ten $one';
  }

  String belowThousand(int value) {
    if (value < 100) return belowHundred(value);
    final rest = value % 100;
    final prefix = '${ones[value ~/ 100]} Hundred';
    return rest == 0 ? prefix : '$prefix ${belowHundred(rest)}';
  }

  final parts = <String>[];
  var remaining = number;

  final crore = remaining ~/ 10000000;
  if (crore > 0) {
    parts.add('${belowThousand(crore)} Crore');
    remaining %= 10000000;
  }

  final lakh = remaining ~/ 100000;
  if (lakh > 0) {
    parts.add('${belowThousand(lakh)} Lakh');
    remaining %= 100000;
  }

  final thousand = remaining ~/ 1000;
  if (thousand > 0) {
    parts.add('${belowThousand(thousand)} Thousand');
    remaining %= 1000;
  }

  if (remaining > 0) {
    parts.add(belowThousand(remaining));
  }

  return 'Rupees ${parts.join(' ')}';
}
