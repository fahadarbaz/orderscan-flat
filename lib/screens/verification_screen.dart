import 'dart:io';
import 'package:flutter/material.dart';
import 'package:excel/excel.dart' hide Border;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/order_models.dart';
import '../services/verification_service.dart';
import 'home_screen.dart';

class VerificationScreen extends StatefulWidget {
  const VerificationScreen({super.key});
  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> with SingleTickerProviderStateMixin {
  final _verifier = VerificationService();
  late TabController _tabs;
  VerificationResult? _result;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _runVerification());
  }

  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  Future<void> _runVerification() async {
    final ocr = AppState.ocrSheet;
    final voice = AppState.voiceSheet;
    if (ocr == null || voice == null) { Navigator.pop(context); return; }
    await Future.delayed(const Duration(milliseconds: 400));
    final result = _verifier.verify(ocr, voice);
    AppState.lastResult = result;
    setState(() => _result = result);
  }

  Future<void> _exportExcel() async {
    if (_result == null) return;
    setState(() => _exporting = true);
    try {
      final wb = Excel.createExcel();
      _buildSheet(wb, 'Summary', _result!);
      _buildDataSheet(wb, _result!.ocrSheet, 'OCR Data');
      _buildDataSheet(wb, _result!.voiceSheet, 'Voice Data');
      _buildDiscSheet(wb, _result!);
      wb.delete('Sheet1');
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/verification_${DateTime.now().millisecondsSinceEpoch}.xlsx');
      final bytes = wb.save();
      if (bytes != null) {
        await file.writeAsBytes(bytes);
        await Share.shareXFiles([XFile(file.path)], text: 'OrderScan Verification Report');
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Export failed: $e')));
    } finally {
      setState(() => _exporting = false);
    }
  }

  void _buildSheet(Excel wb, String name, VerificationResult r) {
    final ws = wb[name]; int row = 0;
    void kv(String k, String v) {
      ws.cell(CellIndex.indexByColumnRow(columnIndex:0,rowIndex:row)).value = TextCellValue(k);
      ws.cell(CellIndex.indexByColumnRow(columnIndex:1,rowIndex:row)).value = TextCellValue(v);
      row++;
    }
    kv('Marka', r.ocrSheet.header.marka);
    kv('Match Score', '${r.matchScore.toStringAsFixed(1)}%');
    kv('Critical Issues', r.criticalCount.toString());
    kv('Warnings', r.warningCount.toString());
    kv('OCR Rows', r.ocrSheet.rowCount.toString());
    kv('Voice Rows', r.voiceSheet.rowCount.toString());
    kv('OCR Total Qty', r.ocrSheet.totalQuantity.toString());
    kv('Voice Total Qty', r.voiceSheet.totalQuantity.toString());
  }

  void _buildDataSheet(Excel wb, OrderSheet sheet, String name) {
    final ws = wb[name];
    final headers = ['PKG No','Weight','CH No','Buyer','Supplier','Item','Qty'];
    for (var i=0;i<headers.length;i++) ws.cell(CellIndex.indexByColumnRow(columnIndex:i,rowIndex:0)).value = TextCellValue(headers[i]);
    for (var ri=0;ri<sheet.rows.length;ri++) {
      final row = sheet.rows[ri];
      final vals = [row.pkgNo,row.weight,row.chNo,row.buyer,row.supplier,row.item,row.quantity.toString()];
      for (var ci=0;ci<vals.length;ci++) ws.cell(CellIndex.indexByColumnRow(columnIndex:ci,rowIndex:ri+1)).value = TextCellValue(vals[ci]);
    }
  }

  void _buildDiscSheet(Excel wb, VerificationResult r) {
    final ws = wb['Discrepancies'];
    final headers = ['PKG No','Type','Field','OCR Value','Voice Value','Description'];
    for (var i=0;i<headers.length;i++) ws.cell(CellIndex.indexByColumnRow(columnIndex:i,rowIndex:0)).value = TextCellValue(headers[i]);
    for (var ri=0;ri<r.discrepancies.length;ri++) {
      final d = r.discrepancies[ri];
      final vals = [d.pkgNo,d.type.label,d.field,d.ocrValue,d.voiceValue,d.description];
      for (var ci=0;ci<vals.length;ci++) ws.cell(CellIndex.indexByColumnRow(columnIndex:ci,rowIndex:ri+1)).value = TextCellValue(vals[ci]);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_result == null) {
      return Scaffold(body: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const SizedBox(width:50,height:50,child:CircularProgressIndicator(color:Color(0xFF8AABFF),strokeWidth:3)),
        const SizedBox(height:20),
        const Text('Running Verification…',style:TextStyle(fontFamily:'monospace',fontSize:15)),
        const SizedBox(height:6),
        const Text('Comparing OCR vs Voice',style:TextStyle(color:Color(0xFF666666),fontSize:12)),
      ])));
    }

    final r = _result!;
    final sc = r.matchScore>=95?const Color(0xFF50D2A0):r.matchScore>=80?const Color(0xFFF0C040):const Color(0xFFFF5252);

    return Scaffold(
      appBar: AppBar(
        title: const Text('VERIFICATION REPORT'),
        actions: [IconButton(
          icon: _exporting ? const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)) : const Icon(Icons.share),
          onPressed: _exporting ? null : _exportExcel,
          tooltip: 'Export Excel',
        )],
        bottom: TabBar(controller:_tabs,indicatorColor:const Color(0xFF8AABFF),labelColor:const Color(0xFF8AABFF),unselectedLabelColor:const Color(0xFF666666),labelStyle:const TextStyle(fontFamily:'monospace',fontSize:10),tabs:const [Tab(text:'SUMMARY'),Tab(text:'ISSUES'),Tab(text:'ROWS')]),
      ),
      body: TabBarView(controller: _tabs, children: [

        // SUMMARY
        SingleChildScrollView(padding:const EdgeInsets.all(16),child:Column(children:[
          Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(color:const Color(0xFF141414),borderRadius:BorderRadius.circular(12),border:Border.all(color:sc.withOpacity(0.3))),child:Column(children:[
            Stack(alignment:Alignment.center,children:[
              SizedBox(width:90,height:90,child:CircularProgressIndicator(value:r.matchScore/100,color:sc,backgroundColor:sc.withOpacity(0.1),strokeWidth:8)),
              Text('${r.matchScore.toStringAsFixed(0)}%',style:TextStyle(fontSize:26,fontWeight:FontWeight.w800,color:sc,fontFamily:'monospace')),
            ]),
            const SizedBox(height:12),
            Text(r.isPerfectMatch?'✓ Perfect Match':'Match Score',style:TextStyle(fontSize:16,fontWeight:FontWeight.w700,color:sc)),
            if(!r.isPerfectMatch) Text('${r.criticalCount} critical · ${r.warningCount} warnings',style:const TextStyle(color:Color(0xFF888888),fontSize:12)),
          ])),
          const SizedBox(height:14),
          // Export
          Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:const Color(0xFF141414),borderRadius:BorderRadius.circular(12),border:Border.all(color:const Color(0xFF222222))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('EXPORT',style:TextStyle(fontSize:9,color:Color(0xFF555555),fontWeight:FontWeight.w700,letterSpacing:0.06)),
            const SizedBox(height:10),
            SizedBox(width:double.infinity,child:ElevatedButton.icon(
              onPressed:_exporting?null:_exportExcel,
              icon:_exporting?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2,color:Colors.black)):const Icon(Icons.table_chart,size:18),
              label:Text(_exporting?'Generating…':'Download Excel & Share'),
              style:ElevatedButton.styleFrom(backgroundColor:const Color(0xFF50D2A0),foregroundColor:Colors.black),
            )),
          ])),
          const SizedBox(height:14),
          Row(children:[
            _statCard('OCR Rows',r.ocrSheet.rowCount.toString(),const Color(0xFFF0C040)),
            const SizedBox(width:10),
            _statCard('Voice Rows',r.voiceSheet.rowCount.toString(),r.ocrSheet.rowCount==r.voiceSheet.rowCount?const Color(0xFF50D2A0):const Color(0xFFFF5252)),
          ]),
          const SizedBox(height:10),
          Row(children:[
            _statCard('OCR Total Qty',r.ocrSheet.totalQuantity.toString(),const Color(0xFFF0C040)),
            const SizedBox(width:10),
            _statCard('Voice Total Qty',r.voiceSheet.totalQuantity.toString(),r.ocrSheet.totalQuantity==r.voiceSheet.totalQuantity?const Color(0xFF50D2A0):const Color(0xFFFF5252)),
          ]),
          const SizedBox(height:14),
          SizedBox(width:double.infinity,child:OutlinedButton(
            onPressed:()=>Navigator.pushNamedAndRemoveUntil(context,'/',(route)=>false),
            style:OutlinedButton.styleFrom(foregroundColor:const Color(0xFF666666),side:const BorderSide(color:Color(0xFF2A2A2A))),
            child:const Text('🏠 Back to Home'),
          )),
        ])),

        // ISSUES
        r.discrepancies.isEmpty
          ? const Center(child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(Icons.check_circle,size:64,color:Color(0xFF50D2A0)),SizedBox(height:16),Text('No discrepancies!',style:TextStyle(fontSize:18,color:Color(0xFF50D2A0)))]))
          : ListView.separated(padding:const EdgeInsets.all(14),itemCount:r.discrepancies.length,separatorBuilder:(_,__)=>const SizedBox(height:10),itemBuilder:(ctx,i){
              final d=r.discrepancies[i]; final c=d.type.color;
              return Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:c.withOpacity(0.06),borderRadius:BorderRadius.circular(10),border:Border.all(color:c.withOpacity(0.25))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Row(children:[Icon(d.type.icon,size:15,color:c),const SizedBox(width:6),Text(d.type.label,style:TextStyle(fontSize:11,color:c,fontWeight:FontWeight.w700)),const Spacer(),Container(padding:const EdgeInsets.symmetric(horizontal:6,vertical:2),decoration:BoxDecoration(color:c.withOpacity(0.15),borderRadius:BorderRadius.circular(4)),child:Text('PKG ${d.pkgNo}',style:TextStyle(fontSize:10,color:c,fontFamily:'monospace')))]),
                const SizedBox(height:10),
                Row(children:[
                  Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('OCR',style:TextStyle(fontSize:8,color:const Color(0xFFF0C040).withOpacity(0.7))),Text(d.ocrValue.isEmpty?'(missing)':d.ocrValue,style:const TextStyle(fontSize:14,color:Color(0xFFF0C040),fontWeight:FontWeight.w700))]),
                  const Padding(padding:EdgeInsets.symmetric(horizontal:12),child:Icon(Icons.arrow_forward,size:14,color:Color(0xFF444444))),
                  Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('VOICE',style:TextStyle(fontSize:8,color:const Color(0xFF50D2A0).withOpacity(0.7))),Text(d.voiceValue.isEmpty?'(missing)':d.voiceValue,style:TextStyle(fontSize:14,color:d.ocrValue!=d.voiceValue?c:const Color(0xFF50D2A0),fontWeight:FontWeight.w700))]),
                ]),
                const SizedBox(height:8),
                Text(d.description,style:const TextStyle(fontSize:10,color:Color(0xFF888888),height:1.4)),
              ]));
            }),

        // ROWS
        SingleChildScrollView(scrollDirection:Axis.horizontal,child:SingleChildScrollView(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[_hcell('PKG',w:45),_hcell('Item OCR'),_hcell('Item Voice'),_hcell('Qty OCR',w:70),_hcell('Qty Voice',w:70),_hcell('Status',w:75)]),
          const Divider(color:Color(0xFF222222)),
          ...(){
            final discPkgs=r.discrepancies.map((d)=>d.pkgNo).toSet();
            final allPkgs={...r.ocrSheet.rows.map((x)=>x.pkgNo),...r.voiceSheet.rows.map((x)=>x.pkgNo)}.toList();
            return allPkgs.map((pkg){
              final ocr=r.ocrSheet.rows.where((x)=>x.pkgNo==pkg).firstOrNull;
              final voice=r.voiceSheet.rows.where((x)=>x.pkgNo==pkg).firstOrNull;
              final hasIssue=discPkgs.contains(pkg);
              return Container(color:hasIssue?const Color(0xFFFF5252).withOpacity(0.04):Colors.transparent,child:Row(children:[
                _dcell(pkg,w:45,bold:true),
                _dcell(ocr?.item??'—',muted:ocr==null),
                _dcell(voice?.item??'—',muted:voice==null),
                _dcell(ocr?.quantity.toString()??'—',w:70,color:hasIssue?const Color(0xFFF0C040):null),
                _dcell(voice?.quantity.toString()??'—',w:70,color:hasIssue?const Color(0xFFFF5252):null),
                _dcell(hasIssue?'⚠ Issue':'✓ OK',w:75,color:hasIssue?const Color(0xFFFF5252):const Color(0xFF50D2A0)),
              ]));
            });
          }().toList(),
        ]))),
      ]),
    );
  }

  Widget _statCard(String l,String v,Color c)=>Expanded(child:Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:const Color(0xFF141414),borderRadius:BorderRadius.circular(10),border:Border.all(color:c.withOpacity(0.2))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(l,style:const TextStyle(fontSize:9,color:Color(0xFF555555))),const SizedBox(height:4),Text(v,style:TextStyle(fontSize:22,fontWeight:FontWeight.w800,color:c,fontFamily:'monospace'))])));
  Widget _hcell(String t,{double w=110})=>SizedBox(width:w,child:Padding(padding:const EdgeInsets.symmetric(horizontal:6,vertical:8),child:Text(t,style:const TextStyle(fontSize:9,fontFamily:'monospace',fontWeight:FontWeight.w700,color:Color(0xFFF0C040),letterSpacing:0.06))));
  Widget _dcell(String t,{double w=110,Color? color,bool bold=false,bool muted=false})=>SizedBox(width:w,child:Padding(padding:const EdgeInsets.symmetric(horizontal:6,vertical:8),child:Text(t,style:TextStyle(fontSize:11,fontFamily:'monospace',color:muted?const Color(0xFF444444):color??const Color(0xFFBBBBBB),fontWeight:bold?FontWeight.w700:FontWeight.normal))));
}
