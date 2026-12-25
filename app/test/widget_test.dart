import 'package:flutter_test/flutter_test.dart';
import 'package:vedic_family_hub/core/vedic_data.dart';

void main() {
  test('27 nakshatras, 12 months, and 45-day Tamil Nadu schedule', () {
    expect(nakshatras.length, 27);
    expect(nakshatrasTamilCommon.length, 27);
    expect(tamilSolarMonths.length, 12);
    expect(nakshatraLabel(2), 'Karthigai (Krittika)');

    final sched = generateSchedule(
      nowUtc: DateTime.utc(2026, 11, 17, 4),
      days: 45,
    );
    expect(sched.length, 45);
    expect(sched.first.date, '2026-11-17');
    expect(sched.first.tamilMonth, 7); // Karthigai
    for (final d in sched) {
      expect(d.nakshatra, inInclusiveRange(0, 26));
      expect(d.tamilMonth, inInclusiveRange(0, 11));
    }

    final details = computeDailyDetails(
      sched.first,
      calendar: CalendarSystem.tamilSolar,
    );
    expect(details.samvatsara, 'Parabhava');
    expect(details.rahuKalam, contains('–'));
    expect(details.yamagandam, contains('–'));
    expect(details.sankalpamScript(gotram: 'Bharadwaja', city: 'Chennai'),
        contains('Bharadwaja Gotrodbhavasya'));
  });
}
