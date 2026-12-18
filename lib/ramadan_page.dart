import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:adhan/adhan.dart';
import 'package:hijri_date/hijri.dart';

const _rg = Color(0xFF493326);
const _ry = Color(0xFFE8C77B);

class RamadanPage extends StatefulWidget {
  const RamadanPage({super.key});
  @override State<RamadanPage> createState() => _RamadanPageState();
}

class _RamadanPageState extends State<RamadanPage> {
  static const goals = ['الصلوات في أوقاتها','ورد القرآن','أذكار الصباح والمساء','الدعاء والاستغفار','صدقة ولو بسيطة','صلة الرحم وحسن الخلق'];
  static const duas = [
    ('دعاء الإفطار','ذهب الظمأ وابتلت العروق وثبت الأجر إن شاء الله.'),
    ('دعاء ليلة القدر','اللهم إنك عفو تحب العفو فاعف عني.'),
    ('دعاء جامع','ربنا آتنا في الدنيا حسنة وفي الآخرة حسنة وقنا عذاب النار.'),
    ('دعاء الاستعانة','اللهم أعني على ذكرك وشكرك وحسن عبادتك.'),
  ];
  bool loading = true;
  Coordinates coordinates = Coordinates(28.1099,30.7503);
  String city = 'المنيا', methodKey = 'egyptian';
  int offset = 0, juz = 0;
  Set<String> done = {};
  DateTime start = DateTime.now(), selected = DateTime.now();
  List<DateTime> days = [];

  @override void initState(){super.initState();load();}
  String key(DateTime d)=>'${d.year}-${d.month}-${d.day}';
  CalculationParameters params(){
    final method=switch(methodKey){
      'umm_al_qura'=>CalculationMethod.umm_al_qura,
      'muslim_world_league'=>CalculationMethod.muslim_world_league,
      'karachi'=>CalculationMethod.karachi,
      'north_america'=>CalculationMethod.north_america,
      'kuwait'=>CalculationMethod.kuwait,
      'qatar'=>CalculationMethod.qatar,
      'singapore'=>CalculationMethod.singapore,
      'turkey'=>CalculationMethod.turkey,
      _=>CalculationMethod.egyptian,
    };
    return method.getParameters()..madhab=Madhab.shafi;
  }
  Future<void> load()async{
    final p=await SharedPreferences.getInstance();
    final lat=p.getDouble('prayer_latitude'),lon=p.getDouble('prayer_longitude');
    city=p.getString('prayer_city')??'المنيا';
    if(lat!=null&&lon!=null)coordinates=Coordinates(lat,lon);
    methodKey=p.getString('calculation_method')??'egyptian';
    offset=p.getInt('hijri_offset')??0;
    juz=(p.getInt('ramadan_juz_count')??0).clamp(0,30);
    findDates();
    done=(p.getStringList('ramadan_goals_${key(selected)}')??[]).toSet();
    if(mounted)setState(()=>loading=false);
  }
  void findDates(){
    HijriDate.setLocal('ar');
    final now=DateTime.now(); DateTime? first;
    if(HijriDate.fromDate(now.add(Duration(days:offset))).hMonth==9){
      for(var n=0;n<=30;n++){final d=DateTime(now.year,now.month,now.day-n);if(HijriDate.fromDate(d.add(Duration(days:offset))).hMonth!=9)break;first=d;}
    }else{
      for(var n=0;n<=370;n++){final d=DateTime(now.year,now.month,now.day+n);if(HijriDate.fromDate(d.add(Duration(days:offset))).hMonth==9){first=d;break;}}
    }
    first??=DateTime(now.year+1,2,8);
    start=DateTime(first.year,first.month,first.day);
    days=List.generate(30,(i)=>start.add(Duration(days:i)));
    final today=DateTime(now.year,now.month,now.day);
    selected=days.firstWhere((d)=>key(d)==key(today),orElse:()=>days.first);
  }
  PrayerTimes times(DateTime d)=>PrayerTimes(coordinates,DateComponents(d.year,d.month,d.day),params());
  String fmt(DateTime? d){if(d==null)return '--:--';final h=d.hour%12==0?12:d.hour%12;return '$h:${d.minute.toString().padLeft(2,'0')} ${d.hour<12?'ص':'م'}';}
  Future<void> toggleGoal(String value,bool checked)async{
    final p=await SharedPreferences.getInstance();
    if(checked){done.add(value);}else{done.remove(value);}
    await p.setStringList('ramadan_goals_${key(selected)}',done.toList());
    if(mounted)setState((){});
  }
  Future<void> setJuz(int value)async{
    juz=value.clamp(0,30);final p=await SharedPreferences.getInstance();
    await p.setInt('ramadan_juz_count',juz);if(mounted)setState((){});
  }
  Widget card(String title,IconData icon,Widget child)=>Card(margin:const EdgeInsets.only(bottom:12),child:Padding(
    padding:const EdgeInsets.all(15),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(children:[Icon(icon,color:_rg),const SizedBox(width:8),Expanded(child:Text(title,style:const TextStyle(fontSize:17,fontWeight:FontWeight.bold,color:_rg)))]),
      const SizedBox(height:10),child,
    ])));
  Widget timeRow(String name,DateTime? value,{bool strong=false})=>Padding(padding:const EdgeInsets.symmetric(vertical:6),
    child:Row(children:[Expanded(child:Text(name,style:TextStyle(fontWeight:strong?FontWeight.bold:FontWeight.normal))),
      Text(fmt(value),style:TextStyle(fontWeight:FontWeight.bold,color:strong?_rg:null))]));

  @override Widget build(BuildContext context){
    if(loading)return const Center(child:CircularProgressIndicator());
    final t=times(selected),h=HijriDate.fromDate(selected.add(Duration(days:offset)));
    final imsak=t.fajr?.subtract(const Duration(minutes:10));
    final now=DateTime.now(),left=start.difference(DateTime(now.year,now.month,now.day)).inDays;
    return ListView(padding:const EdgeInsets.all(14),children:[
      Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(borderRadius:BorderRadius.circular(20),gradient:const LinearGradient(colors:[_rg,Color(0xFF2C211B)])),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Row(children:[Icon(Icons.nightlight_round,color:_ry,size:30),SizedBox(width:10),Text('رمضان كريم',style:TextStyle(color:Colors.white,fontSize:24,fontWeight:FontWeight.bold))]),
          const SizedBox(height:8),
          Text(left>0?'باقي $left يومًا تقريبًا على رمضان':left==0?'نسأل الله أن يبلغنا رمضان':'تقبّل الله صيامكم وقيامكم',style:const TextStyle(color:Colors.white)),
          const SizedBox(height:5),Text('الإمساكية حسب مواقيت $city',style:const TextStyle(color:Colors.white70,fontSize:12)),
          const SizedBox(height:5),const Text('بداية الشهر تقديرية وفق التقويم الهجري، وتتأكد برؤية الهلال وإعلان الجهة المختصة.',style:TextStyle(color:Colors.white70,fontSize:11)),
        ])),
      const SizedBox(height:12),
      card('إمساكية رمضان',Icons.schedule,Column(children:[
        Row(children:[const Text('اليوم المختار'),const Spacer(),DropdownButton<DateTime>(value:selected,isDense:true,
          items:days.asMap().entries.map((e)=>DropdownMenuItem(value:e.value,child:Text('اليوم ${e.key+1} - ${e.value.day}/${e.value.month}'))).toList(),
          onChanged:(v)async{if(v==null)return;final p=await SharedPreferences.getInstance();final d=(p.getStringList('ramadan_goals_${key(v)}')??[]).toSet();if(mounted)setState((){selected=v;done=d;});})]),
        Text('${h.hDay} ${h.getLongMonthName()} ${h.hYear} هـ',style:const TextStyle(color:Colors.black54,fontSize:12)),const Divider(),
        timeRow('الإمساك (تقديري قبل الفجر بـ10 دقائق)',imsak,strong:true),
        timeRow('الفجر',t.fajr),timeRow('الشروق',t.sunrise),timeRow('الظهر',t.dhuhr),timeRow('العصر',t.asr),
        timeRow('الإفطار / المغرب',t.maghrib,strong:true),timeRow('العشاء',t.isha),
      ])),
      card('متابعة عبادات اليوم',Icons.check_circle_outline,Column(children:[
        Align(alignment:Alignment.centerRight,child:Text('أنجزت ${done.length} من ${goals.length}',style:const TextStyle(fontSize:12,color:Colors.black54))),
        for(final g in goals)CheckboxListTile(dense:true,contentPadding:EdgeInsets.zero,value:done.contains(g),title:Text(g,style:const TextStyle(fontSize:14)),onChanged:(v)=>toggleGoal(g,v??false)),
      ])),
      card('خطة ختم القرآن',Icons.menu_book,Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Text('الأجزاء المنجزة: $juz من 30'),const SizedBox(height:8),
        LinearProgressIndicator(value:juz/30,minHeight:8,color:_rg,backgroundColor:_ry.withValues(alpha:.35)),
        Slider(value:juz.toDouble(),min:0,max:30,divisions:30,label:'$juz جزء',onChanged:(v)=>setJuz(v.round())),
        const Text('خطة مقترحة: جزء يوميًا لختمة في رمضان، ويمكن تعديل العدد حسب وقتك.',style:TextStyle(fontSize:12,color:Colors.black54)),
      ])),
      card('أدعية',Icons.volunteer_activism,Column(children:[
        for(final dua in duas)ListTile(contentPadding:EdgeInsets.zero,title:Text(dua.$1,style:const TextStyle(fontWeight:FontWeight.bold)),subtitle:Text(dua.$2,style:const TextStyle(fontSize:14,height:1.6))),
      ])),
      card('فقه الصيام باختصار',Icons.menu_book_outlined,const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('• الصيام: الإمساك عن المفطرات من طلوع الفجر الصادق إلى غروب الشمس بنية العبادة.'),SizedBox(height:7),
        Text('• من آدابه: السحور، وتعجيل الفطر بعد تحقق الغروب، وحفظ اللسان والجوارح.'),SizedBox(height:7),
        Text('• من أشهر المفطرات: الأكل والشرب عمدًا، والجماع نهارًا. وتفاصيل الأعذار والأحكام تختلف باختلاف الحالة والمذهب.'),SizedBox(height:7),
        Text('• للمريض والمسافر والحائض والنفساء أحكام رخص وقضاء؛ يُرجع في الحالات الخاصة إلى عالم موثوق أو جهة إفتاء.'),SizedBox(height:7),
        Text('• زكاة الفطر تكون عن النفس ومن تلزم نفقته وفق الضوابط الشرعية، ويُسأل عن مقدارها السنوي دار الإفتاء في بلدك.'),
      ])),
      card('سنن وأعمال نافعة',Icons.stars,const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('• المحافظة على الفرائض وصلاة التراويح والقيام.'),SizedBox(height:6),
        Text('• السحور وتأخيره إلى ما قبل الفجر، وتعجيل الإفطار بعد غروب الشمس.'),SizedBox(height:6),
        Text('• الإكثار من القرآن والذكر والصدقة وإطعام الطعام وصلة الرحم.'),SizedBox(height:6),
        Text('• الاجتهاد في العشر الأواخر وتحري ليلة القدر، والاعتكاف لمن تيسر له.'),SizedBox(height:6),
        Text('• الاستعداد للعيد بإخراج زكاة الفطر في وقتها، والتكبير وصلاة العيد.'),
      ])),
      card('العشر الأواخر وليلة القدر',Icons.nights_stay,const Text('اجتهد في العبادة في الليالي العشر الأخيرة، وأحيِ ما استطعت من الليل، وأكثر من الدعاء: «اللهم إنك عفو تحب العفو فاعف عني». ولا يمكن الجزم بليلة بعينها قبلها.')),
    ]);
  }
}
