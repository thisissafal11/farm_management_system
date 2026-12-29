import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
void main()=>runApp(const FarmApp());
const base=String.fromEnvironment('API_URL',defaultValue:'http://10.0.2.2:8080');
const modules=['farms','fields','crops','livestock','health','inventory','tasks','activities','finance'];
const icons=[Icons.home_work,Icons.landscape,Icons.grass,Icons.pets,Icons.medical_services,Icons.inventory_2,Icons.checklist,Icons.event,Icons.payments];
Future<dynamic> request(String method,String path,[Map<String,dynamic>? data]) async {
 final req=http.Request(method,Uri.parse('$base/api/$path'));
 if(data!=null){req.headers['Content-Type']='application/json';req.body=jsonEncode(data);}
 final res=await http.Response.fromStream(await req.send()).timeout(const Duration(seconds:15));
 if(res.statusCode>=300)throw Exception('HTTP ${res.statusCode}');
 return res.body.isEmpty?null:jsonDecode(res.body);
}
class FarmApp extends StatelessWidget {
 const FarmApp({super.key});
 @override Widget build(BuildContext context)=>MaterialApp(title:'FarmMS',theme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xff21652e)),useMaterial3:true),home:const Home());
}
class Home extends StatefulWidget {
 const Home({super.key});
 @override State<Home> createState()=>_HomeState();
}
class _HomeState extends State<Home>{
 int index=0;
 @override Widget build(BuildContext context)=>Scaffold(
 appBar:AppBar(title:Text(['FarmMS','Crops','Livestock','Tasks','More'][index])),
 body: switch(index){0=>Dashboard(open:open),1=>const Records(module:'crops'),2=>const Records(module:'livestock'),3=>const Records(module:'tasks'),_=>ListView(children:[for(int i=0;i<modules.length;i++)ListTile(leading:Icon(icons[i]),title:Text(modules[i]),trailing:const Icon(Icons.chevron_right),onTap:()=>open(modules[i]))])},
 bottomNavigationBar:NavigationBar(selectedIndex:index,onDestinationSelected:(i)=>setState(()=>index=i),destinations:const [NavigationDestination(icon:Icon(Icons.home),label:'Home'),NavigationDestination(icon:Icon(Icons.grass),label:'Crops'),NavigationDestination(icon:Icon(Icons.pets),label:'Livestock'),NavigationDestination(icon:Icon(Icons.checklist),label:'Tasks'),NavigationDestination(icon:Icon(Icons.more_horiz),label:'More')]));
 void open(String m)=>Navigator.push(context,MaterialPageRoute(builder:(_)=>Scaffold(appBar:AppBar(title:Text(m)),body:Records(module:m))));
}
class Dashboard extends StatefulWidget{
 final void Function(String) open;
 const Dashboard({super.key,required this.open});
 @override State<Dashboard> createState()=>_DashboardState();
}
class _DashboardState extends State<Dashboard>{
 late Future<dynamic> future=request('GET','dashboard');
 @override Widget build(BuildContext context)=>FutureBuilder(future:future,builder:(context,s){
 if(s.hasError)return Center(child:TextButton(onPressed:()=>setState(()=>future=request('GET','dashboard')),child:Text('Connection failed. Retry: ${s.error}')));
 if(!s.hasData)return const Center(child:CircularProgressIndicator());
 final data=s.data as Map;
 return RefreshIndicator(onRefresh:()async{setState(()=>future=request('GET','dashboard'));await future;},child:ListView(padding:const EdgeInsets.all(16),children:[Text('Your farm overview',style:Theme.of(context).textTheme.headlineMedium),const SizedBox(height:16),GridView.count(crossAxisCount:2,shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),children:[for(int i=0;i<modules.length;i++)Card(child:InkWell(onTap:()=>widget.open(modules[i]),child:Padding(padding:const EdgeInsets.all(16),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(icons[i]),Text('${data[modules[i]]??0}',style:Theme.of(context).textTheme.headlineMedium),Text(modules[i])]))))])]));
 });
}
class Records extends StatefulWidget{
 final String module;
 const Records({super.key,required this.module});
 @override State<Records> createState()=>_RecordsState();
}
class _RecordsState extends State<Records>{
 late Future<dynamic> future=request('GET',widget.module);
 void refresh()=>setState(()=>future=request('GET',widget.module));
 Future<void> edit([Map? item])async{
 final name=TextEditingController(text:item?['name']??'');
 final status=TextEditingController(text:item?['status']??'');
 final notes=TextEditingController(text:item?['notes']??'');
 final quantity=TextEditingController(text:item?['quantity']?.toString()??'');
 final unit=TextEditingController(text:item?['unit']??'');
 final save=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(item==null?'Add record':'Edit record'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[for(final entry in {'Name':name,'Status':status,'Notes':notes,'Quantity':quantity,'Unit':unit}.entries)TextField(controller:entry.value,decoration:InputDecoration(labelText:entry.key))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Save'))]));
 if(save==true){try{await request(item==null?'POST':'PUT',item==null?widget.module:'${widget.module}/${item['id']}',{'name':name.text,'status':status.text,'notes':notes.text,'quantity':quantity.text.isEmpty?null:num.parse(quantity.text),'unit':unit.text});if(mounted)refresh();}catch(e){error(e);}}
 for(final c in [name,status,notes,quantity,unit]){c.dispose();}
 }
 void error(Object e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
 Future<void> remove(Map item)async{
 final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Delete record?'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Delete'))]));
 if(yes==true){try{await request('DELETE','${widget.module}/${item['id']}');if(mounted)refresh();}catch(e){error(e);}}
 }
 @override Widget build(BuildContext context)=>Column(children:[Padding(padding:const EdgeInsets.all(12),child:Row(children:[Expanded(child:Text(widget.module.toUpperCase(),style:Theme.of(context).textTheme.titleLarge)),FilledButton.icon(onPressed:()=>edit(),icon:const Icon(Icons.add),label:const Text('Add'))])),Expanded(child:FutureBuilder(future:future,builder:(context,s){if(s.hasError)return Center(child:TextButton(onPressed:refresh,child:Text('Retry: ${s.error}')));if(!s.hasData)return const Center(child:CircularProgressIndicator());final items=s.data as List;if(items.isEmpty)return const Center(child:Text('No records yet. Add one to begin.'));return ListView.builder(itemCount:items.length,itemBuilder:(context,i){final item=items[i] as Map;return Card(child:ListTile(title:Text(item['name']),subtitle:Text('${item['status']??''}  ${item['quantity']??''} ${item['unit']??''}'),onTap:()=>edit(item),trailing:IconButton(icon:const Icon(Icons.delete_outline),onPressed:()=>remove(item))));});}))]);
}
