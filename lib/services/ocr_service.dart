import '../models/order_models.dart';
class OcrService {
  OrderSheet parseVoiceTranscript(String transcript) {
    final lines = transcript.split(RegExp(r'[,\n;]')).map((l)=>l.trim()).where((l)=>l.isNotEmpty).toList();
    final rows = <OrderRow>[]; String marka='',reference='';
    for(final line in lines){
      final lower=line.toLowerCase();
      if(lower.contains('marka')){marka=_ext(line,'marka');continue;}
      if(lower.contains('ref')){reference=_ext(line,'ref');continue;}
      final row=_parseLine(line,rows.length);
      if(row!=null) rows.add(row);
    }
    return OrderSheet(id:DateTime.now().millisecondsSinceEpoch.toString(),header:SheetHeader(marka:marka,reference:reference),rows:rows,capturedAt:DateTime.now(),source:'voice');
  }
  OrderRow? _parseLine(String line,int index){
    final nums=RegExp(r'\d+').allMatches(line).map((m)=>m.group(0)!).toList();
    if(nums.isEmpty)return null;
    String pkgNo=_ext(line,'pkg')??nums.first;
    final qtyM=RegExp(r'(\d+)\s*(pc|pcs|pieces?|qty|quantity)',caseSensitive:false).firstMatch(line);
    int qty=qtyM!=null?int.tryParse(qtyM.group(1)!)??0:0;
    if(qty==0&&nums.length>=2)qty=int.tryParse(nums.last)??0;
    return OrderRow(id:'v_${index}_${DateTime.now().millisecondsSinceEpoch}',pkgNo:pkgNo,item:_ext(line,'item')??'',buyer:_ext(line,'buyer')??'',supplier:_ext(line,'supplier')??'',quantity:qty,rawQuantity:qty.toString());
  }
  String _ext(String line,String kw){final m=RegExp('$kw\\s*[:\\-]?\\s*(\\w[\\w\\s]*)',caseSensitive:false).firstMatch(line);return m?.group(1)?.trim()??'';}
}
