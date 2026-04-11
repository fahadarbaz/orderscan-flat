import 'package:flutter/material.dart';
class SheetHeader {
  final String marka, reference, date;
  final Map<String, String> extraFields;
  SheetHeader({this.marka='',this.reference='',this.date='',this.extraFields=const{}});
  SheetHeader copyWith({String? marka,String? reference,String? date})=>SheetHeader(marka:marka??this.marka,reference:reference??this.reference,date:date??this.date,extraFields:extraFields);
  Map<String,dynamic> toJson()=>{'marka':marka,'reference':reference,'date':date};
  factory SheetHeader.fromJson(Map<String,dynamic> j)=>SheetHeader(marka:j['marka']??'',reference:j['reference']??'',date:j['date']??'');
}
class OrderRow {
  final String id,pkgNo,weight,chNo,buyer,supplier,item,rawQuantity;
  final int quantity;
  final bool isDitto;
  OrderRow({required this.id,this.pkgNo='',this.weight='',this.chNo='',this.buyer='',this.supplier='',this.item='',this.quantity=0,this.rawQuantity='',this.isDitto=false});
  OrderRow copyWith({String? pkgNo,String? weight,String? chNo,String? buyer,String? supplier,String? item,int? quantity})=>OrderRow(id:id,pkgNo:pkgNo??this.pkgNo,weight:weight??this.weight,chNo:chNo??this.chNo,buyer:buyer??this.buyer,supplier:supplier??this.supplier,item:item??this.item,quantity:quantity??this.quantity,rawQuantity:rawQuantity,isDitto:isDitto);
  Map<String,dynamic> toJson()=>{'id':id,'pkg_no':pkgNo,'weight':weight,'ch_no':chNo,'buyer':buyer,'supplier':supplier,'item':item,'quantity':quantity,'raw_quantity':rawQuantity,'is_ditto':isDitto};
  factory OrderRow.fromJson(Map<String,dynamic> j)=>OrderRow(id:j['id']??'',pkgNo:j['pkg_no']??'',weight:j['weight']??'',chNo:j['ch_no']??'',buyer:j['buyer']??'',supplier:j['supplier']??'',item:j['item']??'',quantity:_pq(j['quantity']),rawQuantity:j['raw_quantity']??'',isDitto:j['is_ditto']??false);
  static int _pq(dynamic v){if(v==null)return 0;if(v is int)return v;if(v is double)return v.toInt();final s=v.toString().replaceAll(RegExp(r'[^0-9]'),'');return int.tryParse(s)??0;}
}
class OrderSheet {
  final String id,source;
  final SheetHeader header;
  final List<OrderRow> rows;
  final DateTime capturedAt;
  OrderSheet({required this.id,required this.header,required this.rows,required this.capturedAt,required this.source});
  int get totalQuantity=>rows.fold(0,(s,r)=>s+r.quantity);
  int get rowCount=>rows.length;
  Map<String,dynamic> toJson()=>{'id':id,'header':header.toJson(),'rows':rows.map((r)=>r.toJson()).toList(),'captured_at':capturedAt.toIso8601String(),'source':source};
  factory OrderSheet.fromJson(Map<String,dynamic> j)=>OrderSheet(id:j['id']??'',header:SheetHeader.fromJson(j['header']??{}),rows:(j['rows'] as List? ?? []).map((r)=>OrderRow.fromJson(r)).toList(),capturedAt:DateTime.tryParse(j['captured_at']??'')??DateTime.now(),source:j['source']??'ocr');
}
enum DiscrepancyType{quantityMismatch,itemMismatch,missingInOcr,missingInVoice,headerMismatch,buyerMismatch,supplierMismatch}
extension DiscrepancyTypeExt on DiscrepancyType{
  String get label{switch(this){case DiscrepancyType.quantityMismatch:return'Quantity Mismatch';case DiscrepancyType.itemMismatch:return'Item Mismatch';case DiscrepancyType.missingInOcr:return'Missing in OCR';case DiscrepancyType.missingInVoice:return'Missing in Voice';case DiscrepancyType.headerMismatch:return'Header Mismatch';case DiscrepancyType.buyerMismatch:return'Buyer Mismatch';case DiscrepancyType.supplierMismatch:return'Supplier Mismatch';}}
  Color get color{switch(this){case DiscrepancyType.quantityMismatch:return const Color(0xFFFF5252);case DiscrepancyType.itemMismatch:return const Color(0xFFFF9800);case DiscrepancyType.missingInOcr:return const Color(0xFF9C27B0);case DiscrepancyType.missingInVoice:return const Color(0xFF2196F3);case DiscrepancyType.headerMismatch:return const Color(0xFFFF5722);case DiscrepancyType.buyerMismatch:return const Color(0xFF607D8B);case DiscrepancyType.supplierMismatch:return const Color(0xFF795548);}}
  IconData get icon{switch(this){case DiscrepancyType.quantityMismatch:return Icons.numbers;case DiscrepancyType.itemMismatch:return Icons.inventory_2;case DiscrepancyType.missingInOcr:return Icons.document_scanner;case DiscrepancyType.missingInVoice:return Icons.mic_off;case DiscrepancyType.headerMismatch:return Icons.title;case DiscrepancyType.buyerMismatch:return Icons.person;case DiscrepancyType.supplierMismatch:return Icons.business;}}
}
class Discrepancy {
  final String pkgNo,field,ocrValue,voiceValue,description;
  final DiscrepancyType type;
  final double severity;
  Discrepancy({required this.pkgNo,required this.type,required this.field,required this.ocrValue,required this.voiceValue,required this.description,this.severity=1.0});
}
class VerificationResult {
  final OrderSheet ocrSheet,voiceSheet;
  final List<Discrepancy> discrepancies;
  final DateTime verifiedAt;
  final double matchScore;
  VerificationResult({required this.ocrSheet,required this.voiceSheet,required this.discrepancies,required this.verifiedAt,required this.matchScore});
  bool get isPerfectMatch=>discrepancies.isEmpty;
  int get criticalCount=>discrepancies.where((d)=>d.severity>=0.8).length;
  int get warningCount=>discrepancies.where((d)=>d.severity<0.8).length;
}
