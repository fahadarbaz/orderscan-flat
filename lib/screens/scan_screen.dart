import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/claude_vision_service.dart';
import '../services/mlkit_ocr_service.dart';
import '../services/ocr_service.dart';
import '../models/order_models.dart';
import 'home_screen.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});
  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _picker = ImagePicker();
  final _claude = ClaudeVisionService();
  final _mlkit = MlKitOcrService();

  List<File> _imageFiles = [];
  bool _processing = false;
  String _status = '';
  String _statusDetail = '';
  bool _hasApiKey = false;
  int _currentPage = 0; // which page is being processed

  @override
  void initState() {
    super.initState();
    _checkApiKey();
  }

  @override
  void dispose() { _mlkit.dispose(); super.dispose(); }

  Future<void> _checkApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _hasApiKey = (prefs.getString('claude_api_key') ?? '').isNotEmpty);
  }

  // ── Pick single from camera ───────────────────────────────────────────────
  Future<void> _pickCamera() async {
    final picked = await _picker.pickImage(source: ImageSource.camera, imageQuality: 95, maxWidth: 2500);
    if (picked == null) return;
    setState(() {
      _imageFiles.add(File(picked.path));
      _status = ''; _statusDetail = '';
    });
  }

  // ── Pick multiple from gallery ────────────────────────────────────────────
  Future<void> _pickGallery() async {
    final picked = await _picker.pickMultiImage(imageQuality: 95, maxWidth: 2500);
    if (picked.isEmpty) return;
    setState(() {
      _imageFiles.addAll(picked.map((x) => File(x.path)));
      _status = ''; _statusDetail = '';
    });
  }

  // ── Remove a page ─────────────────────────────────────────────────────────
  void _removePage(int index) {
    setState(() => _imageFiles.removeAt(index));
  }

  // ── Reorder pages ─────────────────────────────────────────────────────────
  void _reorder(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex--;
    setState(() {
      final item = _imageFiles.removeAt(oldIndex);
      _imageFiles.insert(newIndex, item);
    });
  }

  // ── Process all pages ─────────────────────────────────────────────────────
  Future<void> _processImages() async {
    if (_imageFiles.isEmpty) return;
    setState(() { _processing = true; _status = 'Processing ${_imageFiles.length} page(s)…'; _currentPage = 0; });

    try {
      if (_hasApiKey) {
        await _processWithClaude();
      } else {
        await _processWithMlKit();
      }
    } catch (e) {
      setState(() { _status = '✕ Failed: $e'; _processing = false; });
    }
  }

  Future<void> _processWithClaude() async {
    final allRows = <OrderRow>[];
    SheetHeader? header;
    int totalPages = _imageFiles.length;

    for (int i = 0; i < totalPages; i++) {
      setState(() {
        _currentPage = i + 1;
        _status = 'Claude Vision — Page ${i+1} of $totalPages…';
        _statusDetail = 'Reading handwriting with AI';
      });

      try {
        final sheet = await _claude.extractFromImage(_imageFiles[i]);
        // Take header from first page only
        if (i == 0) header = sheet.header;
        // Merge all rows
        allRows.addAll(sheet.rows);
      } catch (e) {
        final msg = e.toString();
        if (msg.contains('NO_API_KEY')) { _showNoKeyDialog(); return; }
        if (msg.contains('INVALID_API_KEY')) { setState(() { _status = '✕ Invalid API key'; _processing = false; }); return; }
        // Skip failed page and continue
        setState(() => _statusDetail = 'Page ${i+1} failed — skipping');
        await Future.delayed(const Duration(milliseconds: 500));
      }
    }

    final combined = OrderSheet(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      header: header ?? SheetHeader(),
      rows: allRows,
      capturedAt: DateTime.now(),
      source: 'claude_vision',
    );

    AppState.ocrSheet = combined;
    setState(() {
      _status = '✓ Extracted ${combined.rowCount} rows from $totalPages page(s)';
      _statusDetail = 'Total qty: ${combined.totalQuantity} pcs · Cost: ~\$${(totalPages * 0.006).toStringAsFixed(3)}';
      _processing = false;
    });

    await Future.delayed(const Duration(milliseconds: 800));
    if (mounted) Navigator.pushReplacementNamed(context, '/edit-ocr');
  }

  Future<void> _processWithMlKit() async {
    final allRows = <OrderRow>[];
    SheetHeader? header;
    int totalPages = _imageFiles.length;

    for (int i = 0; i < totalPages; i++) {
      setState(() {
        _currentPage = i + 1;
        _status = 'ML Kit — Page ${i+1} of $totalPages…';
        _statusDetail = 'Offline OCR';
      });
      try {
        final sheet = await _mlkit.extractFromImage(_imageFiles[i]);
        if (i == 0) header = sheet.header;
        allRows.addAll(sheet.rows);
      } catch (_) {}
    }

    final combined = OrderSheet(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      header: header ?? SheetHeader(),
      rows: allRows,
      capturedAt: DateTime.now(),
      source: 'mlkit',
    );

    AppState.ocrSheet = combined;
    setState(() {
      _status = '✓ Extracted ${combined.rowCount} rows from $totalPages page(s)';
      _statusDetail = 'Add Claude API key in Settings for better accuracy';
      _processing = false;
    });

    await Future.delayed(const Duration(milliseconds: 800));
    if (mounted) Navigator.pushReplacementNamed(context, '/edit-ocr');
  }

  void _showNoKeyDialog() {
    setState(() => _processing = false);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text('No API Key', style: TextStyle(fontSize: 16)),
        content: const Text('Add your Claude API key in Settings for accurate OCR.\n\nOr use ML Kit (free, offline).', style: TextStyle(color: Color(0xFF888888), fontSize: 13, height: 1.5)),
        actions: [
          TextButton(onPressed: () { Navigator.pop(ctx); _processWithMlKit(); }, child: const Text('Use ML Kit')),
          ElevatedButton(onPressed: () { Navigator.pop(ctx); Navigator.pushNamed(context, '/settings').then((_) => _checkApiKey()); }, child: const Text('Add API Key')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('STEP 1 — SCAN SHEET'),
        actions: [
          IconButton(icon: const Icon(Icons.settings), onPressed: () => Navigator.pushNamed(context, '/settings').then((_) => _checkApiKey()), tooltip: 'Settings'),
        ],
      ),
      body: SafeArea(child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [

          // Mode badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: _hasApiKey ? const Color(0xFF50D2A0).withOpacity(0.08) : const Color(0xFFF0C040).withOpacity(0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _hasApiKey ? const Color(0xFF50D2A0).withOpacity(0.3) : const Color(0xFFF0C040).withOpacity(0.3)),
            ),
            child: Row(children: [
              Icon(_hasApiKey ? Icons.auto_awesome : Icons.offline_bolt, size: 13,
                  color: _hasApiKey ? const Color(0xFF50D2A0) : const Color(0xFFF0C040)),
              const SizedBox(width: 7),
              Expanded(child: Text(
                _hasApiKey ? 'Claude Vision · 95%+ accuracy · ~\$0.006/page' : 'ML Kit · Offline · Add API key for better results',
                style: TextStyle(fontSize: 10, color: _hasApiKey ? const Color(0xFF50D2A0) : const Color(0xFFF0C040), fontFamily: 'monospace'),
              )),
              if (!_hasApiKey)
                GestureDetector(
                  onTap: () => Navigator.pushNamed(context, '/settings').then((_) => _checkApiKey()),
                  child: const Text('Add →', style: TextStyle(fontSize: 10, color: Color(0xFFF0C040), fontWeight: FontWeight.w700)),
                ),
            ]),
          ),

          // Pages grid or placeholder
          Expanded(child: _imageFiles.isEmpty ? _buildPlaceholder() : _buildPageGrid()),

          const SizedBox(height: 12),

          // Status
          if (_status.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(11),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: _status.contains('✓') ? const Color(0xFF50D2A0).withOpacity(0.1) : const Color(0xFF1A1A1A),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _status.contains('✓') ? const Color(0xFF50D2A0).withOpacity(0.4) : const Color(0xFF2A2A2A)),
              ),
              child: Row(children: [
                if (_processing) ...[
                  SizedBox(
                    width: 14, height: 14,
                    child: CircularProgressIndicator(
                      value: _imageFiles.isNotEmpty ? _currentPage / _imageFiles.length : null,
                      strokeWidth: 2, color: const Color(0xFFF0C040),
                    ),
                  ),
                  const SizedBox(width: 8),
                ] else ...[
                  Icon(_status.contains('✓') ? Icons.check_circle : Icons.error_outline,
                      size: 15, color: _status.contains('✓') ? const Color(0xFF50D2A0) : const Color(0xFFFF5252)),
                  const SizedBox(width: 8),
                ],
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_status, style: TextStyle(fontSize: 11, fontFamily: 'monospace',
                      color: _status.contains('✓') ? const Color(0xFF50D2A0) : const Color(0xFFAAAAAA), fontWeight: FontWeight.w600)),
                  if (_statusDetail.isNotEmpty) Text(_statusDetail, style: const TextStyle(fontSize: 10, color: Color(0xFF555555))),
                ])),
              ]),
            ),

          // Action buttons row
          Row(children: [
            // Camera
            Expanded(child: OutlinedButton.icon(
              onPressed: _processing ? null : _pickCamera,
              icon: const Icon(Icons.camera_alt, size: 16),
              label: const Text('Camera', style: TextStyle(fontSize: 12)),
              style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFF0C040), side: const BorderSide(color: Color(0xFFF0C040)), padding: const EdgeInsets.symmetric(vertical: 12)),
            )),
            const SizedBox(width: 8),
            // Gallery (multi-select)
            Expanded(child: OutlinedButton.icon(
              onPressed: _processing ? null : _pickGallery,
              icon: const Icon(Icons.photo_library, size: 16),
              label: Text(_imageFiles.isEmpty ? 'Gallery' : '+ Add More', style: const TextStyle(fontSize: 12)),
              style: OutlinedButton.styleFrom(foregroundColor: Colors.white70, side: const BorderSide(color: Color(0xFF2A2A2A)), padding: const EdgeInsets.symmetric(vertical: 12)),
            )),
          ]),

          const SizedBox(height: 8),

          // Process button
          if (_imageFiles.isNotEmpty)
            SizedBox(width: double.infinity, child: ElevatedButton.icon(
              onPressed: _processing ? null : _processImages,
              icon: _processing
                ? SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2,color:Colors.black,value:_imageFiles.isNotEmpty?_currentPage/_imageFiles.length:null))
                : Icon(_hasApiKey ? Icons.auto_awesome : Icons.document_scanner, size: 18),
              label: Text(_processing
                ? 'Processing page $_currentPage of ${_imageFiles.length}…'
                : 'Scan ${_imageFiles.length} Page${_imageFiles.length > 1 ? "s" : ""} →'),
            )),
        ]),
      )),
    );
  }

  // ── Pages grid ─────────────────────────────────────────────────────────────
  Widget _buildPageGrid() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text('${_imageFiles.length} page${_imageFiles.length > 1 ? "s" : ""} added',
            style: const TextStyle(fontSize: 11, color: Color(0xFF888888), fontFamily: 'monospace')),
        const Spacer(),
        const Text('Hold to reorder', style: TextStyle(fontSize: 10, color: Color(0xFF444444))),
      ]),
      const SizedBox(height: 8),
      Expanded(child: ReorderableListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _imageFiles.length + 1, // +1 for add button
        onReorder: (oldIndex, newIndex) {
          if (oldIndex < _imageFiles.length && newIndex <= _imageFiles.length) _reorder(oldIndex, newIndex);
        },
        itemBuilder: (ctx, i) {
          // Last item = Add page button
          if (i == _imageFiles.length) {
            return GestureDetector(
              key: const ValueKey('add_btn'),
              onTap: _pickCamera,
              child: Container(
                width: 100, margin: const EdgeInsets.only(right: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF141414),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF2A2A2A), style: BorderStyle.solid),
                ),
                child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.add, color: Color(0xFF444444), size: 28),
                  SizedBox(height: 6),
                  Text('Add page', style: TextStyle(fontSize: 10, color: Color(0xFF444444))),
                ]),
              ),
            );
          }
          // Page thumbnail
          return Stack(
            key: ValueKey(_imageFiles[i].path),
            children: [
              Container(
                width: 110, margin: const EdgeInsets.only(right: 10),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFF2A2A2A))),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: Column(children: [
                    Expanded(child: Image.file(_imageFiles[i], fit: BoxFit.cover, width: double.infinity)),
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      color: const Color(0xFF141414),
                      child: Text('Page ${i+1}', textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 10, color: Color(0xFF888888), fontFamily: 'monospace')),
                    ),
                  ]),
                ),
              ),
              // Delete button
              Positioned(top: 5, right: 15,
                child: GestureDetector(
                  onTap: () => _removePage(i),
                  child: Container(
                    width: 22, height: 22,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFFF5252).withOpacity(0.9)),
                    child: const Icon(Icons.close, size: 13, color: Colors.white),
                  ),
                ),
              ),
            ],
          );
        },
      )),
    ]);
  }

  // ── Empty placeholder ──────────────────────────────────────────────────────
  Widget _buildPlaceholder() {
    return Container(
      decoration: BoxDecoration(color: const Color(0xFF141414), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFF222222))),
      child: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(width:72,height:72,decoration:BoxDecoration(color:const Color(0xFFF0C040).withOpacity(0.08),borderRadius:BorderRadius.circular(16),border:Border.all(color:const Color(0xFFF0C040).withOpacity(0.2))),child:const Icon(Icons.document_scanner,size:36,color:Color(0xFFF0C040))),
        const SizedBox(height:16),
        const Text('Add order sheet pages', style: TextStyle(color: Color(0xFF888888), fontSize: 14, fontWeight: FontWeight.w600)),
        const SizedBox(height:6),
        const Text('Supports multiple pages\nAll pages merged into one Excel', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF444444), fontSize: 11, height: 1.5)),
        const SizedBox(height:20),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _tipChip(Icons.camera_alt, 'Camera'),
          const SizedBox(width: 8),
          _tipChip(Icons.photo_library, 'Gallery (multi-select)'),
        ]),
      ])),
    );
  }

  Widget _tipChip(IconData icon, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF2A2A2A))),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 13, color: const Color(0xFF666666)),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF666666))),
    ]),
  );
}
