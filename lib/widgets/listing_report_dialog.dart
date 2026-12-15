import 'package:flutter/material.dart';
import '../l10n/engi_localization.dart';
import '../services/auth_session.dart';
import '../services/marketplace_repository.dart';

Future<void> showListingReport(BuildContext context,MarketplaceRepository repository,String id) async {
  final viewer=authSession.user;
  final sent=await showDialog<bool>(context:context,barrierDismissible:false,
    builder:(_)=>_ListingReport(repository:repository,id:id));
  if (!context.mounted || !identical(viewer,authSession.user) || sent!=true) return;
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content:Text(
    context.isArabic?'تم إرسال البلاغ للمراجعة.':'Report submitted for review.')));
}

class _ListingReport extends StatefulWidget {
  const _ListingReport({required this.repository,required this.id});
  final MarketplaceRepository repository;
  final String id;
  @override
  State<_ListingReport> createState()=>_ListingReportState();
}
class _ListingReportState extends State<_ListingReport> {
  final _viewer=authSession.user;
  final _detail=TextEditingController();
  String _reason='FRAUD';
  bool _busy=false,_failed=false;
  String tr(String en,String ar)=>context.isArabic?ar:en;
  @override
  void dispose(){_detail.dispose();super.dispose();}
  Future<void> _send() async {
    if (_busy || !identical(_viewer,authSession.user)) return;
    setState((){_busy=true;_failed=false;});
    try {
      await widget.repository.reportListing(widget.id,_reason,_detail.text.trim());
      if (mounted && identical(_viewer,authSession.user)) { Navigator.pop(context,true); }
    } catch (_) {
      if (mounted) { setState((){_busy=false;_failed=true;}); }
    }
  }
  @override
  Widget build(BuildContext context)=>PopScope(canPop:!_busy,child:AlertDialog(
    title:Text(tr('Report listing','الإبلاغ عن الإعلان')),
    content:SizedBox(width:400,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      DropdownButtonFormField<String>(initialValue:_reason,isExpanded:true,
        decoration:InputDecoration(labelText:tr('Reason','السبب')),
        items:[
          for(final (value,en,ar) in [
            ('FRAUD','Fraud or misleading listing','احتيال أو إعلان مضلل'),
            ('SPAM','Spam','محتوى مزعج'),
            ('HARASSMENT','Harassment','مضايقة'),
            ('INTELLECTUAL_PROPERTY','Intellectual property','ملكية فكرية'),
            ('OTHER','Other','سبب آخر'),
          ]) DropdownMenuItem(value:value,child:Text(tr(en,ar))),
        ],onChanged:_busy?null:(v)=>setState(()=>_reason=v??'FRAUD')),
      const SizedBox(height:12),
      TextField(controller:_detail,enabled:!_busy,maxLength:500,maxLines:3,
        decoration:InputDecoration(labelText:tr('Details (optional)','تفاصيل (اختياري)'))),
      if(_failed) Text(tr('Could not submit the report. Please retry.','تعذر إرسال البلاغ. حاول مجدداً.')),
    ]))),
    actions:[
      TextButton(onPressed:_busy?null:()=>Navigator.pop(context),child:const EngiText('Cancel')),
      FilledButton(onPressed:_busy?null:_send,child:Text(tr('Submit report','إرسال البلاغ'))),
    ],
  ));
}
