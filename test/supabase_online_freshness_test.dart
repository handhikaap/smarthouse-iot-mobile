import 'package:flutter_test/flutter_test.dart';
import 'package:smart_house_app/services/supabase_smart_house_service.dart';

void main() {
  test('isFreshOnline menandai offline bila last_seen_at kedaluwarsa', () {
    final now = DateTime.utc(2027, 1, 1, 12, 0, 0);

    expect(
      SupabaseSmartHouseService.isFreshOnline(
        dbOnline: true,
        lastSeenAt: now.subtract(const Duration(seconds: 30)),
        now: now,
      ),
      isTrue,
    );

    expect(
      SupabaseSmartHouseService.isFreshOnline(
        dbOnline: true,
        lastSeenAt: now.subtract(const Duration(minutes: 5)),
        now: now,
      ),
      isFalse,
    );

    expect(
      SupabaseSmartHouseService.isFreshOnline(
        dbOnline: false,
        lastSeenAt: now.subtract(const Duration(seconds: 5)),
        now: now,
      ),
      isFalse,
    );

    expect(
      SupabaseSmartHouseService.isFreshOnline(
        dbOnline: true,
        lastSeenAt: null,
        now: now,
      ),
      isFalse,
    );
  });
}
