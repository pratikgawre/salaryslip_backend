import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'api_config.dart';
import 'pdf_open_helper.dart';

class PayslipHistoryScreen extends StatefulWidget {
  const PayslipHistoryScreen({super.key});

  @override
  State<PayslipHistoryScreen> createState() => _PayslipHistoryScreenState();
}

class _PayslipHistoryScreenState extends State<PayslipHistoryScreen> {
  final search = TextEditingController();
  final filterName = TextEditingController();
  final filterEmployeeCode = TextEditingController();
  final filterDesignation = TextEditingController();
  final filterMonth = TextEditingController();
  final filterYear = TextEditingController();
  final dio = Dio();

  Timer? _debounce;
  bool loading = true;
  String? error;
  List<PayslipHistoryItem> payslips = const [];

  @override
  void initState() {
    super.initState();
    _loadPayslips();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    search.dispose();
    filterName.dispose();
    filterEmployeeCode.dispose();
    filterDesignation.dispose();
    filterMonth.dispose();
    filterYear.dispose();
    super.dispose();
  }

  bool get hasFilters =>
      filterName.text.trim().isNotEmpty ||
      filterEmployeeCode.text.trim().isNotEmpty ||
      filterDesignation.text.trim().isNotEmpty ||
      filterMonth.text.trim().isNotEmpty ||
      filterYear.text.trim().isNotEmpty;

  Future<void> _loadPayslips() async {
    if (!mounted) return;

    setState(() {
      loading = true;
      error = null;
    });

    try {
      final response = await dio.get<List<dynamic>>(
        ApiConfig.payslipsUrl,
        queryParameters: {
          if (search.text.trim().isNotEmpty) 'search': search.text.trim(),
          if (filterName.text.trim().isNotEmpty) 'name': filterName.text.trim(),
          if (filterEmployeeCode.text.trim().isNotEmpty)
            'employeeId': filterEmployeeCode.text.trim(),
          if (filterDesignation.text.trim().isNotEmpty)
            'designation': filterDesignation.text.trim(),
          if (filterMonth.text.trim().isNotEmpty)
            'month': filterMonth.text.trim(),
          if (filterYear.text.trim().isNotEmpty) 'year': filterYear.text.trim(),
        },
      );

      final rows = response.data ?? const [];
      if (!mounted) return;

      final filterNameText = filterName.text.trim().toLowerCase();
      final filterEmployeeCodeText = filterEmployeeCode.text
          .trim()
          .toLowerCase();
      final filterDesignationText = filterDesignation.text.trim().toLowerCase();
      final filterMonthText = filterMonth.text.trim().toLowerCase();
      final filterYearText = filterYear.text.trim().toLowerCase();
      final searchText = search.text.trim().toLowerCase();
      setState(() {
        payslips = rows
            .whereType<Map<String, dynamic>>()
            .map(PayslipHistoryItem.fromJson)
            .where(
              (item) =>
                  _matchesSearch(item, searchText) &&
                  _matchesFilter(item.employeeName, filterNameText) &&
                  _matchesFilter(item.employeeId, filterEmployeeCodeText) &&
                  _matchesFilter(item.designation, filterDesignationText) &&
                  _matchesFilter(item.month, filterMonthText) &&
                  _matchesFilter(item.month, filterYearText),
            )
            .toList();
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        error =
            'Unable to load saved salary slips. Start the backend and check MongoDB.';
      });
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  void _onSearchChanged(String _) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _loadPayslips);
  }

  bool _matchesFilter(String value, String filter) {
    return filter.isEmpty || value.toLowerCase().contains(filter);
  }

  bool _matchesSearch(PayslipHistoryItem item, String searchText) {
    if (searchText.isEmpty) return true;

    final searchableText = [
      item.employeeName,
      item.employeeId,
      item.month,
      item.designation,
      item.department,
      item.fileName,
      item.netPay.toStringAsFixed(2),
    ].join(' ').toLowerCase();

    return searchableText.contains(searchText);
  }

  Future<void> _showFilterDialog() async {
    final filters = await showDialog<_PayslipFilterValues>(
      context: context,
      builder: (_) => _PayslipFilterDialog(
        name: filterName.text,
        employeeCode: filterEmployeeCode.text,
        designation: filterDesignation.text,
        month: filterMonth.text,
        year: filterYear.text,
      ),
    );

    if (filters != null) {
      filterName.text = filters.name;
      filterEmployeeCode.text = filters.employeeCode;
      filterDesignation.text = filters.designation;
      filterMonth.text = filters.month;
      filterYear.text = filters.year;
      await _loadPayslips();
    }
  }

  void _clearFilters() {
    filterName.clear();
    filterEmployeeCode.clear();
    filterDesignation.clear();
    filterMonth.clear();
    filterYear.clear();
    _loadPayslips();
  }

  Future<void> _openPayslip(PayslipHistoryItem item) async {
    final uri = Uri.parse(
      '${ApiConfig.payslipsUrl}/${item.pdfFileId}/pdf',
    ).replace(queryParameters: {'download': '1'});

    try {
      await openPayslipPdf(uri.toString(), item.fileName);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to open the selected PDF.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Salary Slip History'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loadPayslips,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: search,
                        onChanged: _onSearchChanged,
                        decoration: InputDecoration(
                          labelText:
                              'Search by name, code, designation, month, department, or file name',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: search.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  onPressed: () {
                                    search.clear();
                                    _loadPayslips();
                                  },
                                  icon: const Icon(Icons.clear),
                                ),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      onPressed: _showFilterDialog,
                      icon: const Icon(Icons.filter_alt),
                      label: Text(hasFilters ? 'Filtered' : 'Filter'),
                    ),
                  ],
                ),
                if (hasFilters) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (filterName.text.trim().isNotEmpty)
                        Chip(label: Text('Name: ${filterName.text.trim()}')),
                      if (filterEmployeeCode.text.trim().isNotEmpty)
                        Chip(
                          label: Text(
                            'Employee Code: ${filterEmployeeCode.text.trim()}',
                          ),
                        ),
                      if (filterDesignation.text.trim().isNotEmpty)
                        Chip(
                          label: Text(
                            'Designation: ${filterDesignation.text.trim()}',
                          ),
                        ),
                      if (filterMonth.text.trim().isNotEmpty)
                        Chip(label: Text('Month: ${filterMonth.text.trim()}')),
                      if (filterYear.text.trim().isNotEmpty)
                        Chip(label: Text('Year: ${filterYear.text.trim()}')),
                      TextButton.icon(
                        onPressed: _clearFilters,
                        icon: const Icon(Icons.close),
                        label: const Text('Clear filters'),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                if (loading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (error != null)
                  Text(error!, style: const TextStyle(color: Colors.red))
                else if (payslips.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('No saved salary slips found.'),
                    ),
                  )
                else
                  ...payslips.map(
                    (item) => Card(
                      child: ListTile(
                        onTap: () => _openPayslip(item),
                        leading: const Icon(Icons.picture_as_pdf),
                        title: Text(
                          item.employeeName.isEmpty
                              ? item.fileName
                              : item.employeeName,
                        ),
                        subtitle: Text(item.details),
                        trailing: IconButton(
                          tooltip: 'Open and download PDF',
                          onPressed: () => _openPayslip(item),
                          icon: const Icon(Icons.download),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PayslipFilterDialog extends StatefulWidget {
  const _PayslipFilterDialog({
    required this.name,
    required this.employeeCode,
    required this.designation,
    required this.month,
    required this.year,
  });

  final String name;
  final String employeeCode;
  final String designation;
  final String month;
  final String year;

  @override
  State<_PayslipFilterDialog> createState() => _PayslipFilterDialogState();
}

class _PayslipFilterDialogState extends State<_PayslipFilterDialog> {
  late final TextEditingController name;
  late final TextEditingController employeeCode;
  late final TextEditingController designation;
  late final TextEditingController month;
  late final TextEditingController year;

  @override
  void initState() {
    super.initState();
    name = TextEditingController(text: widget.name);
    employeeCode = TextEditingController(text: widget.employeeCode);
    designation = TextEditingController(text: widget.designation);
    month = TextEditingController(text: widget.month);
    year = TextEditingController(text: widget.year);
  }

  @override
  void dispose() {
    name.dispose();
    employeeCode.dispose();
    designation.dispose();
    month.dispose();
    year.dispose();
    super.dispose();
  }

  void _apply() {
    Navigator.of(context).pop(
      _PayslipFilterValues(
        name: name.text.trim(),
        employeeCode: employeeCode.text.trim(),
        designation: designation.text.trim(),
        month: month.text.trim(),
        year: year.text.trim(),
      ),
    );
  }

  void _clear() {
    name.clear();
    employeeCode.clear();
    designation.clear();
    month.clear();
    year.clear();
    _apply();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Filter Salary Slips'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(
                  labelText: 'Employee name',
                  prefixIcon: Icon(Icons.person_search),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: employeeCode,
                decoration: const InputDecoration(
                  labelText: 'Employee code',
                  prefixIcon: Icon(Icons.badge),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: designation,
                decoration: const InputDecoration(
                  labelText: 'Designation',
                  prefixIcon: Icon(Icons.work),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: month,
                decoration: const InputDecoration(
                  labelText: 'Month',
                  hintText: 'April',
                  prefixIcon: Icon(Icons.calendar_month),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: year,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Year',
                  hintText: '2026',
                  prefixIcon: Icon(Icons.event),
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _apply(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _clear, child: const Text('Clear')),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _apply, child: const Text('Apply')),
      ],
    );
  }
}

class _PayslipFilterValues {
  const _PayslipFilterValues({
    required this.name,
    required this.employeeCode,
    required this.designation,
    required this.month,
    required this.year,
  });

  final String name;
  final String employeeCode;
  final String designation;
  final String month;
  final String year;
}

class PayslipHistoryItem {
  const PayslipHistoryItem({
    required this.pdfFileId,
    required this.fileName,
    required this.employeeId,
    required this.employeeName,
    required this.month,
    required this.designation,
    required this.department,
    required this.netPay,
  });

  final String pdfFileId;
  final String fileName;
  final String employeeId;
  final String employeeName;
  final String month;
  final String designation;
  final String department;
  final double netPay;

  String get details {
    final parts = [
      if (employeeId.isNotEmpty) employeeId,
      if (month.isNotEmpty) month,
      if (designation.isNotEmpty) designation,
      if (department.isNotEmpty) department,
      if (netPay > 0) 'Net Pay: Rs. ${netPay.toStringAsFixed(2)}',
    ];

    return parts.isEmpty ? fileName : parts.join('  |  ');
  }

  factory PayslipHistoryItem.fromJson(Map<String, dynamic> json) {
    return PayslipHistoryItem(
      pdfFileId: _string(json['pdfFileId']),
      fileName: _string(json['fileName'], fallback: 'salary-slip.pdf'),
      employeeId: _string(json['employeeId']),
      employeeName: _string(json['employeeName']),
      month: _string(json['month']),
      designation: _string(json['designation']),
      department: _string(json['department']),
      netPay: _double(json['netPay']),
    );
  }

  static String _string(Object? value, {String fallback = ''}) {
    final text = value?.toString() ?? fallback;
    return text.trim().isEmpty ? fallback : text.trim();
  }

  static double _double(Object? value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}
