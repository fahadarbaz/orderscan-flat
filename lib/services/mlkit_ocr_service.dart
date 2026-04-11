import 'dart:io';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../models/order_models.dart';
class MlKitOcrService {
  final _recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  Future<OrderSheet> extractFromImage(File imageFile) async {
    final inputImage = InputImage.fromFile(imageFile);
    final recognized = await _recognizer.processImage(inputImage);
    final allText = recognized.text;
    final lines = allText.split('\n').where((l)=>l.trim().isNotEmpty).toList();
    String marka='';
    for(final line in lines){if(line.toLowerCase().contains('marka')){marka=line.replaceAll(RegExp(r'marka\s*:?\s*',caseSensitive:false),'').trim();break;}}
    final rows = <OrderRow>[];
    final numRegex = RegExp(r'^\s*(\d+|[-])\s');
    for(int i=0;i<lines.length;i++){
      final line = lines[i];
      if(!numRegex.hasMatch(line)) continue;
      final parts = line.trim().split(RegExp(r'\s{2,}|\t'));
      if(parts.length<2) continue;
      final qtyMatch = RegExp(r'(\d+)\s*pc',caseSensitive:false).firstMatch(line);
      final qty = qtyMatch!=null?int.tryParse(qtyMatch.group(1)!)??0:0;
      rows.add(OrderRow(id:'ml_$i',pkgNo:parts[0].trim(),weight:parts.length>1?parts[1].trim():'',item:parts.length>4?parts[4].trim():'',quantity:qty,rawQuantity:qty.toString()));
    }
    return OrderSheet(id:DateTime.now().millisecondsSinceEpoch.toString(),header:SheetHeader(marka:marka),rows:rows,capturedAt:DateTime.now(),source:'mlkit');
  }
  void dispose(){_recognizer.close();}
}
