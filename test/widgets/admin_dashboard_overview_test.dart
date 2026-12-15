import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/screens/admin_dashboard_overview.dart';
void main(){
  test('dashboard series selects requested window without fabricating points',(){
    final rows=List.generate(90,(i)=>{'users':i,'components':i*2});
    expect(adminSeries(rows,'users',7),[83,84,85,86,87,88,89]);
    expect(adminSeries(rows,'components',30).first,120);
    expect(adminSeries(rows,'users',90).length,90);
    expect(adminSeries([],'users',30),isEmpty);
  });
}
