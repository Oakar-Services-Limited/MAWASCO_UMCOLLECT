import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:um_collect/components/Utils.dart';

class CheckBill extends StatefulWidget {
  const CheckBill({super.key});

  @override
  State<CheckBill> createState() => _CheckBillState();
}

class _CheckBillState extends State<CheckBill> {
  final _accountController = TextEditingController();
  bool _loading = false;
  String? _error;
  Map<String, dynamic>? _result;

  @override
  void dispose() {
    _accountController.dispose();
    super.dispose();
  }

  Future<void> _lookup() async {
    final accountNo = _accountController.text.trim();
    if (accountNo.length < 3) {
      setState(() {
        _error = 'Enter the account number from your water bill.';
        _result = null;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final uri = Uri.parse(
        '${getUrl()}bl/customer-billing/check?accountNo=${Uri.encodeQueryComponent(accountNo)}',
      );
      final response = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 25));
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body is Map && body['success'] == true) {
        setState(() {
          _result = Map<String, dynamic>.from(body['data'] as Map);
          _error = null;
        });
      } else {
        setState(() {
          _result = null;
          _error = (body is Map ? body['message'] : null)?.toString() ??
              'No billing record found for that account number.';
        });
      }
    } catch (_) {
      setState(() {
        _result = null;
        _error = 'Could not reach the billing service. Try again.';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _money(dynamic value) {
    if (value == null || value == '') return '—';
    final n = num.tryParse(value.toString());
    if (n == null) return '—';
    return 'KSh ${n.toStringAsFixed(2)}';
  }

  String _volume(dynamic value) {
    if (value == null || value == '') return '—';
    final n = num.tryParse(value.toString());
    if (n == null) return '—';
    return '${n.toStringAsFixed(1)} m³';
  }

  String _reading(dynamic value) {
    if (value == null || value == '') return '—';
    final n = num.tryParse(value.toString());
    if (n == null) return value.toString();
    return n.toStringAsFixed(n % 1 == 0 ? 0 : 1);
  }

  String _text(dynamic value) {
    final s = (value ?? '').toString().trim();
    return s.isEmpty ? '—' : s;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Check Your Bill',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: const Color(0xff0288D1),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, Color(0xFFE3F2FD)],
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Enter your MAWASCO account number to view previous and current meter readings and balances. No login is required.',
                style: TextStyle(fontSize: 15, color: Colors.black54, height: 1.4),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _accountController,
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _lookup(),
                decoration: InputDecoration(
                  labelText: 'Account number',
                  hintText: 'e.g. 12345',
                  prefixIcon: const Icon(Icons.badge_outlined),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: _loading ? null : _lookup,
                  icon: _loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.search),
                  label: Text(_loading ? 'Checking…' : 'Check bill'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xff0288D1),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
              if (_result != null) ...[
                const SizedBox(height: 24),
                _accountHeader(_result!),
                const SizedBox(height: 16),
                _periodCard(
                  title: 'Current bill',
                  period: _result!['current'] as Map<String, dynamic>?,
                  accent: const Color(0xff0288D1),
                ),
                const SizedBox(height: 12),
                _periodCard(
                  title: 'Previous bill',
                  period: _result!['previous'] as Map<String, dynamic>?,
                  accent: Colors.teal,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _accountHeader(Map<String, dynamic> data) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFBBDEFB)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _text(data['name']),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xff0288D1),
              ),
            ),
            const SizedBox(height: 8),
            Text('Account: ${_text(data['accountNo'])}'),
            Text('Meter: ${_text(data['meterNo'])}'),
            Text('Zone: ${_text(data['zone'])}  ·  Route: ${_text(data['route'])}'),
          ],
        ),
      ),
    );
  }

  Widget _periodCard({
    required String title,
    required Map<String, dynamic>? period,
    required Color accent,
  }) {
    if (period == null) {
      return Card(
        elevation: 0,
        child: ListTile(
          title: Text(title),
          subtitle: const Text('No earlier bill on file.'),
        ),
      );
    }

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: accent.withValues(alpha: 0.25)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: accent,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Bill date: ${_text(period['billDate'])}  ·  Due: ${_text(period['dueDate'])}',
              style: const TextStyle(fontSize: 13, color: Colors.black54),
            ),
            const Divider(height: 24),
            _kv('Previous reading', _reading(period['previousMeterReading'])),
            _kv('Current reading', _reading(period['currentMeterReading'])),
            _kv('Consumption', _volume(period['consumptionM3'])),
            const SizedBox(height: 8),
            _kv('Previous balance', _money(period['previousBalance'])),
            _kv('Current bill', _money(period['currentBill'])),
            _kv('Outstanding balance', _money(period['outstandingBalance'])),
          ],
        ),
      ),
    );
  }

  Widget _kv(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(color: Colors.black54)),
          ),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
