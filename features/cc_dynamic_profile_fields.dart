import 'dart:convert';
import 'package:flutter/material.dart';
import '../theme/runtime_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Metadata-driven extension fields. Core identity, media and billing fields
/// remain explicitly coded in their existing forms. Only approved active
/// registry entries are rendered here; SQL validates storage on save.
class CcDynamicProfileFields extends StatefulWidget {
  const CcDynamicProfileFields({
    super.key,
    required this.initial,
    required this.onChanged,
    this.disabled = false,
  });

  final Map<String, dynamic> initial;
  final ValueChanged<Map<String, dynamic>> onChanged;
  final bool disabled;

  @override
  State<CcDynamicProfileFields> createState() => _CcDynamicProfileFieldsState();
}

class _CcDynamicProfileFieldsState extends State<CcDynamicProfileFields> {
  static const _purple = Color(0xFF8B20F5);
  static const _panel = Color(0xFF15121E);
  static const _border = Color(0xFF372548);
  final List<Map<String, dynamic>> _fields = [];
  final Map<String, List<Map<String, dynamic>>> _choices = {};
  final Map<String, TextEditingController> _controllers = {};
  late Map<String, dynamic> _values;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _values = Map<String, dynamic>.from(widget.initial);
    _load();
  }

  @override
  void didUpdateWidget(covariant CcDynamicProfileFields oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The form opens after database load; a parent reload must not discard
    // unsaved user edits. Only adopt new initial data when the form starts empty.
    if (_values.isEmpty && widget.initial.isNotEmpty) {
      _values = Map<String, dynamic>.from(widget.initial);
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final db = Supabase.instance.client;
      final rows = await db.from('cc_profile_field_definitions')
          .select('field_key,field_label,field_type,section_key,option_group_key,required,display_order,max_length')
          .eq('status', 'published').order('display_order');
      final fields = List<Map<String, dynamic>>.from(rows);
      final groups = fields
          .map((f) => (f['option_group_key'] ?? '').toString())
          .where((v) => v.isNotEmpty).toSet();
      final options = <String, List<Map<String, dynamic>>>{};
      for (final group in groups) {
        final rows = await db.from('actor_profile_master_options')
            .select('option_label,option_key,sort_order')
            .eq('group_key',group).eq('is_active',true).order('sort_order');
        options[group] = List<Map<String, dynamic>>.from(rows);
      }
      if (!mounted) return;
      setState(() {
        _fields..clear()..addAll(fields);
        _choices..clear()..addAll(options);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Additional fields are temporarily unavailable.';
        _loading = false;
      });
      debugPrint('CC dynamic profile field load: $error');
    }
  }

  void _set(String key, dynamic value) {
    _values[key] = value;
    widget.onChanged(Map<String, dynamic>.from(_values));
    if (mounted) setState(() {});
  }

  InputDecoration _decoration(String label) => InputDecoration(
    labelText: label,
    labelStyle: RuntimeTheme.uiTypography(context,'label','fieldLabel',const TextStyle(color:Colors.white70)),
    filled: true,
    fillColor: RuntimeTheme.uiPaint(context,_panel,'fieldBackground'),
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 17,vertical: 17),
    enabledBorder: OutlineInputBorder(borderSide: BorderSide(color:RuntimeTheme.uiPaint(context,_border,'fieldBorder')),borderRadius:BorderRadius.circular(17)),
    focusedBorder: OutlineInputBorder(borderSide: BorderSide(color:RuntimeTheme.uiPaint(context,_purple,'fieldFocus'),width:1.6),borderRadius:BorderRadius.circular(17)),
  );

  List<String> _selectedList(dynamic value) {
    if (value is List) return value.map((e)=>e.toString()).toList();
    if (value is String && value.startsWith('[')) {
      try { final decoded=jsonDecode(value); if(decoded is List) return decoded.map((e)=>e.toString()).toList(); } catch (_) {}
    }
    return <String>[];
  }

  Future<void> _chooseMultiple(Map<String,dynamic> field) async {
    final key = field['field_key'].toString();
    final group = field['option_group_key'].toString();
    final items = _choices[group] ?? const <Map<String,dynamic>>[];
    final picked = _selectedList(_values[key]).toSet();
    final selection = await showDialog<Set<String>>(
      context:context,
      builder:(context)=>StatefulBuilder(builder:(context,update)=>AlertDialog(
        backgroundColor:RuntimeTheme.paint(context,_panel,'surface'),
        insetPadding:const EdgeInsets.symmetric(horizontal:20,vertical:20),
        title:Text(field['field_label'].toString(),style:RuntimeTheme.typography(context,'popupTitle',TextStyle(color:RuntimeTheme.paint(context,Colors.white,'text')))),
        content:SizedBox(width:double.maxFinite,child:ConstrainedBox(
          constraints:BoxConstraints(maxHeight:MediaQuery.sizeOf(context).height*0.55),
          child:ListView(shrinkWrap:true,children:items.map((item){
            final label=item['option_label'].toString();
            return CheckboxListTile(
              title:Text(label,style:RuntimeTheme.dropdownText(context,const TextStyle(color:Colors.white))),
              activeColor:RuntimeTheme.paint(context,_purple,'primary'),controlAffinity:ListTileControlAffinity.leading,
              value:picked.contains(label),
              onChanged:(checked)=>update((){if(checked==true){picked.add(label);}else{picked.remove(label);}}),
            );
          }).toList()),
        )),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel')),
          TextButton(onPressed:()=>Navigator.pop(context,<String>{}),child:const Text('Clear')),
          FilledButton(onPressed:()=>Navigator.pop(context,picked),child:const Text('Done')),
        ],
      )),
    );
    if (selection!=null && mounted) _set(key,selection.toList());
  }

  Widget _field(Map<String,dynamic> def) {
    final key=def['field_key'].toString();
    final type=def['field_type'].toString();
    final label=def['field_label'].toString()+(def['required']==true?' *':'');
    final group=(def['option_group_key']??'').toString();
    if (type=='boolean') {
      return SwitchListTile.adaptive(
        title:Text(label,style:const TextStyle(color:Colors.white)),
        activeTrackColor:_purple,
        value:_values[key]==true,
        onChanged:widget.disabled?null:(v)=>_set(key,v),
      );
    }
    if (type=='single_select') {
      final options=(_choices[group]??[]).map((o)=>o['option_label'].toString()).toSet();
      final current=(_values[key]??'').toString();
      return DropdownButtonFormField<String>(
        isExpanded:true,
        dropdownColor:RuntimeTheme.dropdownSurface(context,_panel),
        iconEnabledColor:RuntimeTheme.dropdownArrow(context),
        style:RuntimeTheme.dropdownText(context,const TextStyle(color:Colors.white)),
        decoration:_decoration(label),
        value:options.contains(current)?current:null,
        items:[const DropdownMenuItem<String>(value:'',child:Text('Not specified')),
          ...options.map((o)=>DropdownMenuItem<String>(value:o,child:Text(o,overflow:TextOverflow.ellipsis)))],
        onChanged:widget.disabled?null:(v)=>_set(key,v??''),
      );
    }
    if (type=='multi_select') {
      final list=_selectedList(_values[key]);
      return InkWell(
        borderRadius:BorderRadius.circular(17),
        onTap:widget.disabled?null:()=>_chooseMultiple(def),
        child:InputDecorator(
          decoration:_decoration(label),
          child:Row(children:[
            Expanded(child:Text(list.isEmpty?'Select options':list.join(', '),
                maxLines:2,overflow:TextOverflow.ellipsis,
                style:TextStyle(color:list.isEmpty?Colors.white54:Colors.white))),
            const Icon(Icons.arrow_drop_down,color:Colors.white70),
          ]),
        ),
      );
    }
    final controller=_controllers.putIfAbsent(key,()=>TextEditingController(text:(_values[key]??'').toString()));
    return TextFormField(
      controller:controller,
      enabled:!widget.disabled,
      maxLength:(def['max_length'] as num?)?.toInt()??500,
      keyboardType:type=='number'?const TextInputType.numberWithOptions(decimal:true):
          (type=='date'?TextInputType.datetime:TextInputType.text),
      style:RuntimeTheme.uiTypography(context,'input','fieldText',const TextStyle(color:Colors.white)),
      decoration:_decoration(type=='date'?'$label (YYYY-MM-DD)':label),
      validator:(value){
        if(def['required']==true && (value??'').trim().isEmpty) return '$label is required';
        if(type=='number' && (value??'').trim().isNotEmpty && num.tryParse(value!.trim())==null) return 'Enter a valid number';
        return null;
      },
      onChanged:(raw){
        if(type=='number') {
          _set(key,raw.trim().isEmpty?null:num.tryParse(raw.trim()));
        } else { _set(key,raw); }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Padding(padding:EdgeInsets.all(10),child:LinearProgressIndicator());
    if (_error!=null) return Padding(padding:const EdgeInsets.all(10),child:Text(_error!,style:const TextStyle(color:Colors.amber)));
    if (_fields.isEmpty) return const SizedBox.shrink();
    return Container(
      margin:const EdgeInsets.only(top:12,bottom:12),
      padding:const EdgeInsets.all(18),
      decoration:BoxDecoration(color:_panel,border:Border.all(color:_border),borderRadius:BorderRadius.circular(20)),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Row(children:[Icon(Icons.tune,color:_purple),SizedBox(width:8),
          Expanded(child:Text('Additional Profile Details',style:TextStyle(color:_purple,fontSize:18,fontWeight:FontWeight.bold))) ]),
        const SizedBox(height:10),
        ..._fields.map((f)=>Padding(padding:const EdgeInsets.only(bottom:12),child:_field(f))),
      ]),
    );
  }
}
