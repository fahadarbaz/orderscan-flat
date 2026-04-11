import '../models/order_models.dart';
class VerificationService {
  VerificationResult verify(OrderSheet ocr,OrderSheet voice){
    final d=<Discrepancy>[];
    d.addAll(_hdr(ocr.header,voice.header));
    d.addAll(_rows(ocr.rows,voice.rows));
    final score=_score(ocr.rows.length+voice.rows.length,d);
    return VerificationResult(ocrSheet:ocr,voiceSheet:voice,discrepancies:d,verifiedAt:DateTime.now(),matchScore:score);
  }
  List<Discrepancy> _hdr(SheetHeader o,SheetHeader v){
    final d=<Discrepancy>[];
    void c(String f,String ov,String vv){if(_n(ov).isNotEmpty&&_n(vv).isNotEmpty&&_n(ov)!=_n(vv))d.add(Discrepancy(pkgNo:'HEADER',type:DiscrepancyType.headerMismatch,field:f,ocrValue:ov,voiceValue:vv,description:'$f differs',severity:0.9));}
    c('Marka',o.marka,v.marka);c('Reference',o.reference,v.reference);
    return d;
  }
  List<Discrepancy> _rows(List<OrderRow> or2,List<OrderRow> vr){
    final d=<Discrepancy>[];
    final vm={for(var r in vr)_n(r.pkgNo):r};
    final om={for(var r in or2)_n(r.pkgNo):r};
    for(final r in or2){final v=vm[_n(r.pkgNo)];if(v==null)d.add(Discrepancy(pkgNo:r.pkgNo,type:DiscrepancyType.missingInVoice,field:'PKG',ocrValue:r.pkgNo,voiceValue:'',description:'PKG ${r.pkgNo} not in voice',severity:1.0));else d.addAll(_cmp(r,v));}
    for(final r in vr){if(!om.containsKey(_n(r.pkgNo)))d.add(Discrepancy(pkgNo:r.pkgNo,type:DiscrepancyType.missingInOcr,field:'PKG',ocrValue:'',voiceValue:r.pkgNo,description:'PKG ${r.pkgNo} not in OCR',severity:0.9));}
    return d;
  }
  List<Discrepancy> _cmp(OrderRow o,OrderRow v){
    final d=<Discrepancy>[];
    if(o.quantity!=v.quantity&&o.quantity>0&&v.quantity>0)d.add(Discrepancy(pkgNo:o.pkgNo,type:DiscrepancyType.quantityMismatch,field:'Qty',ocrValue:o.quantity.toString(),voiceValue:v.quantity.toString(),description:'PKG ${o.pkgNo}: Qty ${o.quantity} vs ${v.quantity}',severity:1.0));
    final s=_sim(_n(o.item),_n(v.item));
    if(o.item.isNotEmpty&&v.item.isNotEmpty&&s<0.75)d.add(Discrepancy(pkgNo:o.pkgNo,type:DiscrepancyType.itemMismatch,field:'Item',ocrValue:o.item,voiceValue:v.item,description:'PKG ${o.pkgNo}: Item mismatch',severity:0.8));
    return d;
  }
  double _sim(String a,String b){if(a==b)return 1.0;if(a.isEmpty||b.isEmpty)return 0.0;final d=_lev(a,b);final m=a.length>b.length?a.length:b.length;return 1.0-(d/m);}
  int _lev(String s,String t){final m=s.length,n=t.length;final dp=List.generate(m+1,(i)=>List.filled(n+1,0));for(var i=0;i<=m;i++)dp[i][0]=i;for(var j=0;j<=n;j++)dp[0][j]=j;for(var i=1;i<=m;i++)for(var j=1;j<=n;j++){if(s[i-1]==t[j-1])dp[i][j]=dp[i-1][j-1];else dp[i][j]=1+[dp[i-1][j],dp[i][j-1],dp[i-1][j-1]].reduce((a,b)=>a<b?a:b);}return dp[m][n];}
  String _n(String s)=>s.toLowerCase().trim();
  double _score(int total,List<Discrepancy> d){if(total==0)return 100.0;final p=d.fold(0.0,(s,x)=>s+x.severity);return((total-p)/total*100).clamp(0.0,100.0);}
}
