import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/screens/messaging_activity_screen.dart';

void main(){
  test('notification groups follow local calendar days',(){
    final now=DateTime(2026,12,14,0,10);
    expect(notificationDay(DateTime(2026,12,14,0,1),now),'Today');
    expect(notificationDay(DateTime(2026,12,13,23,59),now),'Yesterday');
    expect(notificationDay(DateTime(2026,12,12,23,59),now),'Earlier');
    expect(notificationDay(null,now,arabic:true),'سابقاً');
    expect(notificationDay(DateTime(2026,12,13),now,arabic:true),'أمس');
  });
}
