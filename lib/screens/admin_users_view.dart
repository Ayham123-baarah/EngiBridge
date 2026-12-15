import 'package:flutter/material.dart';
import '../l10n/engi_localization.dart';
import '../models/profile_identity.dart';
import '../design_system/widgets/profile_identity_header.dart';

typedef AdminUser = Map<String, dynamic>;

List<AdminUser> filterAdminUsers(List<AdminUser> users, {
  String search = '', String role = 'All roles', String status = 'All statuses',
  String verification = 'All verification statuses', String sort = 'Newest first',
}) {
  final query = search.trim().toLowerCase();
  final rows = users.where((u) {
    final verified = u['emailVerifiedAt'] != null;
    final known = u.containsKey('emailVerifiedAt');
    return [u['name'], u['username'], '@${u['username'] ?? ''}', u['email']]
        .whereType<String>().join(' ').toLowerCase().contains(query)
      && (role == 'All roles' || u['role'] == role)
      && (status == 'All statuses' || u['status'] == status)
      && (verification == 'All verification statuses' ||
        (known && (verification == 'Verified' ? verified : !verified)));
  }).toList();
  rows.sort((a,b) {
    if (sort == 'Name A–Z') {
      return '${a['name']}'.toLowerCase().compareTo('${b['name']}'.toLowerCase());
    }
    final first = '${a['createdAt']}';
    final second = '${b['createdAt']}';
    return sort == 'Oldest first' ? first.compareTo(second) : second.compareTo(first);
  });
  return rows;
}

Color _ink(BuildContext context) => Theme.of(context).brightness == Brightness.dark
    ? Theme.of(context).colorScheme.onSurface : const Color(0xFF472417);
Color _teal(BuildContext context) => Theme.of(context).brightness == Brightness.dark
    ? Theme.of(context).colorScheme.secondary : const Color(0xFF087D78);
Color _border(BuildContext context) => Theme.of(context).brightness == Brightness.dark
    ? Theme.of(context).colorScheme.outlineVariant : const Color(0xFFDDC5A8);
TextStyle _serif(BuildContext context, double size) => TextStyle(
    fontFamily: 'EngiSerif', color: _ink(context), fontSize: size, fontWeight: FontWeight.w700);

Widget _surface(BuildContext context, Widget child, {EdgeInsets padding = const EdgeInsets.all(16), VoidCallback? onTap}) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return Card(margin: EdgeInsets.zero, elevation: dark ? 0 : 4,
    shadowColor: const Color(0xFF754520).withValues(alpha:.22),
    color: dark ? Theme.of(context).colorScheme.surface : const Color(0xFFFFF8ED),
    surfaceTintColor: Colors.transparent, clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15),side: BorderSide(color:_border(context))),
    child: Ink(decoration: dark ? null : const BoxDecoration(gradient: LinearGradient(
      begin: Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xFFFFF8ED),Color(0xFFF5E8D6)])),
      child: onTap == null ? Padding(padding:padding,child:child)
        : InkWell(onTap:onTap,child:Padding(padding:padding,child:child))));
}
Widget _tag(BuildContext context,String label,Color color,{IconData? icon}) => Container(
  padding:const EdgeInsets.symmetric(horizontal:9,vertical:5),
  decoration:BoxDecoration(color:color.withValues(alpha:.12),borderRadius:BorderRadius.circular(20)),
  child:Row(mainAxisSize:MainAxisSize.min,children:[
    if(icon!=null)...[Icon(icon,size:13,color:color),const SizedBox(width:4)],
    EngiText(label,style:TextStyle(color:color,fontSize:12,fontWeight:FontWeight.w700)),
  ]));
String _date(BuildContext context,Object? value) {
  final date=DateTime.tryParse('$value')?.toLocal();
  return date==null?'—':MaterialLocalizations.of(context).formatShortDate(date);
}
Widget _roleTag(BuildContext context, AdminUser u) {
  final role = '${u['role']}';
  final color = role=='OWNER'?_ink(context):role=='ADMIN'?const Color(0xFF94652C):_teal(context);
  return _tag(context,role,color,icon:role=='OWNER'?Icons.lock_outline:role=='ADMIN'?Icons.shield_outlined:Icons.person_outline);
}
Widget _statusTag(BuildContext context, AdminUser u) => _tag(context,'${u['status']}',
  u['status']=='ACTIVE'?_teal(context):Theme.of(context).colorScheme.error);
Widget _verificationTag(BuildContext context, AdminUser u) {
  final known=u.containsKey('emailVerifiedAt');
  final verified=u['emailVerifiedAt']!=null;
  return _tag(context,known?(verified?'Verified':'Unverified'):'Unavailable',
    verified?_teal(context):Theme.of(context).colorScheme.onSurfaceVariant,
    icon:verified?Icons.verified_outlined:Icons.mail_outline);
}

List<PopupMenuEntry<String>> _menuItems(BuildContext context,AdminUser user,bool role,bool status) => [
  const PopupMenuItem(value:'details',child:EngiText('View account details')),
  if(user['status']=='ACTIVE') const PopupMenuItem(value:'profile',child:EngiText('View profile')),
  if(role || status) const PopupMenuDivider(),
  if(role && user['role']!='ADMIN') const PopupMenuItem(value:'role-admin',child:EngiText('Make administrator')),
  if(role && user['role']!='USER') const PopupMenuItem(value:'role-user',child:EngiText('Make regular user')),
  if(status) PopupMenuItem(value:'status',child:EngiText(user['status']=='ACTIVE'?'Suspend':'Activate')),
  if(role) ...[
    const PopupMenuDivider(),
    PopupMenuItem(value:'delete',child:EngiText('Delete account',style:TextStyle(color:Theme.of(context).colorScheme.error))),
  ],
];

class AdminUsersView extends StatelessWidget {
  const AdminUsersView({super.key, required this.users,required this.rows,required this.total,required this.page,
    required this.searchController,required this.role,required this.status,required this.verification,required this.sort,
    required this.onSearch,required this.onRole,required this.onStatus,required this.onVerification,required this.onSort,
    required this.onPage,required this.canChangeRole,required this.canChangeStatus,required this.onAction,required this.onReset});
  final List<AdminUser> users,rows;
  final int total,page;
  final TextEditingController searchController;
  final String role,status,verification,sort;
  final ValueChanged<String> onSearch,onRole,onStatus,onVerification,onSort;
  final ValueChanged<int> onPage;
  final bool Function(AdminUser) canChangeRole,canChangeStatus;
  final void Function(AdminUser,String) onAction;
  final VoidCallback onReset;

  Widget _metric(BuildContext context,String title,int count,IconData icon,Color color,VoidCallback tap) =>
    _surface(context,Row(children:[
      Container(width:44,height:44,decoration:BoxDecoration(color:color.withValues(alpha:.12),borderRadius:BorderRadius.circular(12)),
        child:Icon(icon,color:color,size:25)),
      const SizedBox(width:12),
      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        EngiText(title,style:Theme.of(context).textTheme.bodySmall,maxLines:2),
        Text('$count',style:_serif(context,28)),
      ])),
      Icon(Icons.chevron_right,size:17,color:color),
    ]),onTap:tap,padding:const EdgeInsets.all(13));

  Widget _filter(BuildContext context,String value,List<String> values,ValueChanged<String> onChange) =>
    Container(padding:const EdgeInsets.symmetric(horizontal:12),decoration:BoxDecoration(
      border:Border.all(color:_border(context)),borderRadius:BorderRadius.circular(9)),
      child:DropdownButtonHideUnderline(child:DropdownButton<String>(
        value:value,items:[for(final option in values)DropdownMenuItem(value:option,child:EngiText(option,style:const TextStyle(fontSize:13)))],
        onChanged:(value){if(value!=null){onChange(value);}})));

  Widget _userCell(BuildContext context,AdminUser user) => InkWell(
    onTap:()=>onAction(user,'details'),borderRadius:BorderRadius.circular(8),
    child:Row(mainAxisSize:MainAxisSize.min,children:[
      ProfileAvatar(name:'${user['name']}',url:ProfileIdentity.mediaUrl(user['avatarUrl']),radius:21),
      const SizedBox(width:11),
      Flexible(child:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('${user['name']}',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700)),
        if((user['username'] as String? ?? '').isNotEmpty)
          Text('@${user['username']}',maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:_teal(context),fontSize:12)),
        Text('${user['email']}',maxLines:1,overflow:TextOverflow.ellipsis,style:Theme.of(context).textTheme.bodySmall),
      ])),
    ]));

  @override
  Widget build(BuildContext context) {
    final theme=Theme.of(context);
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      LayoutBuilder(builder:(context,area){
        final n=area.maxWidth>=960?4:area.maxWidth>=440?2:1;
        final w=(area.maxWidth-(n-1)*12)/n;
        final metrics=[
          _metric(context,'Total users',users.length,Icons.people_outline,_teal(context),onReset),
          _metric(context,'Active accounts',users.where((u)=>u['status']=='ACTIVE').length,Icons.person_outline,_teal(context),(){onReset();onStatus('ACTIVE');}),
          _metric(context,'Administrators',users.where((u)=>u['role']=='ADMIN').length,Icons.shield_outlined,const Color(0xFF94652C),(){onReset();onRole('ADMIN');}),
          _metric(context,'Suspended accounts',users.where((u)=>u['status']=='SUSPENDED').length,Icons.person_off_outlined,theme.colorScheme.error,(){onReset();onStatus('SUSPENDED');}),
        ];
        return Wrap(spacing:12,runSpacing:12,children:[for(final metric in metrics)SizedBox(width:w,child:metric)]);
      }),
      const SizedBox(height:16),
      _surface(context,Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Row(children:[
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            EngiText('All users',style:_serif(context,23)),
            const EngiText('Manage accounts, roles and permissions.',style:TextStyle(fontSize:12)),
          ])),
          _tag(context,'$total ${context.tr('results')}',_teal(context)),
        ]),
        const SizedBox(height:15),
        LayoutBuilder(builder:(context,area){
          final search=TextField(controller:searchController,onChanged:onSearch,
            decoration:InputDecoration(prefixIcon:const Icon(Icons.search),
              hintText:context.tr('Search name, username or email...'),isDense:true,
              suffixIcon:IconButton(tooltip:context.tr('Clear search'),icon:const Icon(Icons.close),onPressed:(){searchController.clear();onSearch('');})));
          final filters=Wrap(spacing:8,runSpacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[
            _filter(context,role,['All roles','USER','ADMIN','OWNER'],onRole),
            _filter(context,status,['All statuses','ACTIVE','SUSPENDED'],onStatus),
            _filter(context,verification,['All verification statuses','Verified','Unverified'],onVerification),
            _filter(context,sort,['Newest first','Oldest first','Name A–Z'],onSort),
            IconButton(tooltip:context.tr('Reset filters'),onPressed:onReset,icon:const Icon(Icons.filter_alt_off_outlined)),
          ]);
          return area.maxWidth>=1280?Row(children:[Expanded(child:search),const SizedBox(width:12),filters]):
            Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[search,const SizedBox(height:10),filters]);
        }),
        const SizedBox(height:14),
        if(rows.isEmpty) Padding(padding:const EdgeInsets.all(36),child:Column(children:[
          Icon(Icons.person_search_outlined,size:42,color:_teal(context)),const SizedBox(height:8),
          const EngiText('No matching users.'),TextButton(onPressed:onReset,child:const EngiText('Reset filters')),
        ])) else LayoutBuilder(builder:(context,area)=>SingleChildScrollView(scrollDirection:Axis.horizontal,
          child:ConstrainedBox(constraints:BoxConstraints(minWidth:area.maxWidth),
            child:DataTable(horizontalMargin:12,columnSpacing:20,dataRowMinHeight:76,dataRowMaxHeight:76,headingRowHeight:42,
              headingRowColor:WidgetStatePropertyAll(_teal(context).withValues(alpha:.06)),
              dataRowColor:WidgetStateProperty.resolveWith((states)=>states.contains(WidgetState.hovered)?_teal(context).withValues(alpha:.06):null),
              columns:[for(final heading in ['User','Role','Status','Email verification','Joined','Actions'])
                DataColumn(label:EngiText(heading,style:const TextStyle(fontWeight:FontWeight.w700,fontSize:12)))],
              rows:[for(final u in rows)DataRow(cells:[
                DataCell(SizedBox(width:245,child:_userCell(context,u))),
                DataCell(_roleTag(context,u)),DataCell(_statusTag(context,u)),DataCell(_verificationTag(context,u)),
                DataCell(Text(_date(context,u['createdAt']),textDirection:TextDirection.ltr)),
                DataCell(Row(mainAxisSize:MainAxisSize.min,children:[
                  if(!canChangeRole(u)&&!canChangeStatus(u)) Tooltip(message:context.tr('Protected account'),child:const Icon(Icons.lock_outline,size:17)),
                  PopupMenuButton<String>(tooltip:context.tr('Account actions'),onSelected:(action)=>onAction(u,action),
                    itemBuilder:(_)=>_menuItems(context,u,canChangeRole(u),canChangeStatus(u))),
                ])),
              ])],
            )))),
        const SizedBox(height:10),
        Row(children:[
          Expanded(child:Text(total==0?'0 ${context.tr('results')}':
            context.isArabic?'عرض ${page*15+1}–${page*15+rows.length} من $total':'Showing ${page*15+1}–${page*15+rows.length} of $total users',
            style:theme.textTheme.bodySmall)),
          IconButton(tooltip:context.tr('Previous page'),onPressed:page>0?()=>onPage(page-1):null,icon:const Icon(Icons.chevron_left)),
          Text('${page+1}'),
          IconButton(tooltip:context.tr('Next page'),onPressed:(page+1)*15<total?()=>onPage(page+1):null,icon:const Icon(Icons.chevron_right)),
        ]),
      ])),
    ]);
  }
}

class AdminUserDetailsDialog extends StatefulWidget {
  const AdminUserDetailsDialog({super.key,required this.user,required this.load,required this.canChangeRole,
    required this.canChangeStatus,required this.actionName});
  final AdminUser user;
  final Future<AdminUser> Function() load;
  final bool canChangeRole,canChangeStatus;
  final String Function(Object?) actionName;
  @override
  State<AdminUserDetailsDialog> createState()=>_AdminUserDetailsDialogState();
}
class _AdminUserDetailsDialogState extends State<AdminUserDetailsDialog> {
  late Future<AdminUser> _future;
  @override
  void initState(){super.initState();_future=widget.load();}
  Widget _list(String title, Object? data,{bool orders=false,bool activity=false}) {
    final rows=(data as List? ?? const []);
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      EngiText(title,style:_serif(context,17)),const SizedBox(height:6),
      if(rows.isEmpty) const EngiText('No records yet.',style:TextStyle(fontSize:12)),
      for(final raw in rows) if(raw is Map) ListTile(dense:true,contentPadding:EdgeInsets.zero,
        title:activity?EngiText(widget.actionName(raw['action'])):Text('${raw['title']}',maxLines:2,overflow:TextOverflow.ellipsis),
        subtitle:Text(orders?'₪${raw['totalPriceIls']} · ${_date(context,raw['createdAt'])}':_date(context,raw['createdAt'])),
        trailing:activity?null:_tag(context,raw['archivedAt']!=null?'Archived':'${raw['status']}',_teal(context))),
      const SizedBox(height:12),
    ]);
  }
  @override
  Widget build(BuildContext context) {
    final u=widget.user;
    return Dialog(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:740),child:Padding(
      padding:const EdgeInsets.all(20),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Row(children:[
          Expanded(child:EngiText('Account details',style:_serif(context,24))),
          PopupMenuButton<String>(tooltip:context.tr('Account actions'),onSelected:(action)=>Navigator.pop(context,action),
            itemBuilder:(_)=>_menuItems(context,u,widget.canChangeRole,widget.canChangeStatus)
              .where((entry)=>entry is! PopupMenuItem<String> || entry.value!='details').toList()),
          IconButton(tooltip:context.tr('Close'),onPressed:()=>Navigator.pop(context),icon:const Icon(Icons.close)),
        ]),
        const Divider(),
        Row(children:[
          ProfileAvatar(name:'${u['name']}',url:ProfileIdentity.mediaUrl(u['avatarUrl']),radius:32),
          const SizedBox(width:14),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('${u['name']}',style:_serif(context,22)),
            Text('@${u['username'] ?? '—'}',style:TextStyle(color:_teal(context))),
            Text('${u['email']}',style:Theme.of(context).textTheme.bodySmall),
          ])),
        ]),
        const SizedBox(height:12),
        Wrap(spacing:7,runSpacing:7,children:[_roleTag(context,u),_statusTag(context,u),_verificationTag(context,u),
          _tag(context,'${context.tr('Joined')} ${_date(context,u['createdAt'])}',_ink(context))]),
        const SizedBox(height:12),
        Flexible(child:FutureBuilder<AdminUser>(future:_future,builder:(context,snapshot){
          if(snapshot.connectionState!=ConnectionState.done) {
            return const Padding(padding:EdgeInsets.all(24),child:Center(child:CircularProgressIndicator()));
          }
          if(snapshot.hasError||!snapshot.hasData) {
            return Column(mainAxisSize:MainAxisSize.min,children:[
              const EngiText('Unable to load account details.'),
              TextButton(onPressed:()=>setState(()=>_future=widget.load()),child:const EngiText('Retry')),
            ]);
          }
          final d=snapshot.data!;
          final counts=d['_count'] as Map? ?? const {};
          final totals={'Listings':counts['listings'],'Owned projects':counts['hardwareProjects'],
            'Team projects':d['membershipCount'],'Purchases':counts['purchases'],'Sales':counts['sales'],'Community posts':counts['communityPosts']};
          return SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            if('${d['university']??''} ${d['major']??''}'.trim().isNotEmpty)
              Padding(padding:const EdgeInsets.only(bottom:10),child:Text([d['university'],d['major']].whereType<String>().where((x)=>x.isNotEmpty).join(' · '))),
            Wrap(spacing:8,runSpacing:8,children:[
              for(final entry in totals.entries) SizedBox(width:148,child:_surface(context,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                EngiText(entry.key,style:const TextStyle(fontSize:12)),Text('${entry.value??'—'}',style:_serif(context,22)),
              ]),padding:const EdgeInsets.all(10))),
            ]),
            const SizedBox(height:16),
            const EngiText('Latest 10 records per section',style:TextStyle(fontSize:12)),
            const SizedBox(height:10),
            _list('Listings',d['listings']),_list('Owned projects',d['hardwareProjects']),
            _list('Team projects',d['memberProjects']),_list('Purchases',d['purchases'],orders:true),
            _list('Sales',d['sales'],orders:true),_list('Administrative activity',d['activity'],activity:true),
          ]));
        })),
      ]))));
  }
}
