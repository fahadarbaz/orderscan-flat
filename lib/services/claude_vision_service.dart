import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/order_models.dart';

class ClaudeVisionService {
  static const _model = 'claude-sonnet-4-20250514';
  static const _apiUrl = 'https://api.anthropic.com/v1/messages';

  Future<String?> getApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('claude_api_key');
  }

  Future<bool> hasApiKey() async {
    final key = await getApiKey();
    return key != null && key.isNotEmpty;
  }

  Future<OrderSheet> extractFromImage(File imageFile) async {
    final apiKey = await getApiKey();
    if (apiKey == null || apiKey.isEmpty) {
      throw Exception('No API key set. Please add your Claude API key in Settings.');
    }

    final bytes = await imageFile.readAsBytes();
    final base64Image = base64Encode(bytes);
    final ext = imageFile.path.split('.').last.toLowerCase();
    final mimeType = ext == 'png' ? 'image/png' : 'image/jpeg';

    final response = await http.post(
      Uri.parse(_apiUrl),
      headers: {
        'Content-Type': 'application/json',
        'x-api-key': apiKey,
        'anthropic-version': '2023-06-01',
      },
      body: jsonEncode({
        'model': _model,
        'max_tokens': 4096,
        'messages': [
          {
            'role': 'user',
            'content': [
              {
                'type': 'image',
                'source': {
                  'type': 'base64',
                  'media_type': mimeType,
                  'data': base64Image,
                },
              },
              {
                'type': 'text',
                'text': '''Analyze this handwritten order book sheet carefully.

Extract ALL data and return ONLY valid JSON, no explanation:

{
  "marka": "...",
  "reference": "...",
  "date": "...",
  "rows": [
    {
      "pkg_no": "1",
      "weight": "56/600",
      "ch_no": "1",
      "buyer": "Habib BA",
      "supplier": "Bhumika Creation",
      "item": "Saree",
      "quantity": 37,
      "notes": ""
    }
  ]
}

IMPORTANT RULES:
- Expand ALL ditto marks (", //, same) — copy the actual value from the row above
- Parse quantities: "37pc" = 37, "37 pcs" = 37
- Include ALL rows including unnumbered ones (like - or —)
- Capture any notes (like "2 Pay", "No Bill", "1 Pay")
- Weight format: keep as written (e.g. "56/600")
- If a field is truly empty, use ""
- Return ONLY the JSON object, nothing else'''
              },
            ],
          }
        ],
      }),
    ).timeout(const Duration(seconds: 60));

    if (response.statusCode != 200) {
      final error = jsonDecode(response.body);
      throw Exception('API Error: ${error['error']?['message'] ?? response.statusCode}');
    }

    final data = jsonDecode(response.body);
    final text = (data['content'] as List).map((b) => b['text'] ?? '').join('');
    final clean = text.replaceAll(RegExp(r'```json|```'), '').trim();
    final parsed = jsonDecode(clean);

    final rowsRaw = parsed['rows'] as List? ?? [];
    final rows = rowsRaw.asMap().entries.map((e) {
      final r = e.value as Map<String, dynamic>;
      return OrderRow(
        id: '${e.key}_${DateTime.now().millisecondsSinceEpoch}',
        pkgNo: r['pkg_no']?.toString() ?? '',
        weight: r['weight']?.toString() ?? '',
        chNo: r['ch_no']?.toString() ?? '',
        buyer: r['buyer']?.toString() ?? '',
        supplier: r['supplier']?.toString() ?? '',
        item: r['item']?.toString() ?? '',
        quantity: _parseInt(r['quantity']),
        rawQuantity: r['quantity']?.toString() ?? '',
      );
    }).toList();

    return OrderSheet(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      header: SheetHeader(
        marka: parsed['marka']?.toString() ?? '',
        reference: parsed['reference']?.toString() ?? '',
        date: parsed['date']?.toString() ?? '',
      ),
      rows: rows,
      capturedAt: DateTime.now(),
      source: 'claude_vision',
    );
  }

  int _parseInt(dynamic val) {
    if (val == null) return 0;
    if (val is int) return val;
    if (val is double) return val.toInt();
    final s = val.toString().replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(s) ?? 0;
  }
}
