import 'package:flutter_test/flutter_test.dart';
import 'package:smart_house_app/models/subsystem_status.dart';
import 'package:smart_house_app/services/mock_smart_house_service.dart';

void main() {
  testWidgets('notifikasi mock hanya saat kondisi berubah menjadi bahaya', (
    tester,
  ) async {
    final service = MockSmartHouseService();
    final seenIds = <String>{};

    Future<T> settle<T>(Future<T> f) async {
      await tester.pump(const Duration(milliseconds: 600));
      return f;
    }

    for (final n in await settle(service.fetchNotifications())) {
      seenIds.add(n.id);
    }

    var prevSafety = false;
    var prevEnergy = false;
    var prevEnergyOnline = true;
    var gasAlerts = 0;
    for (var i = 0; i < 400; i++) {
      final subsystems = await settle(service.fetchSubsystems());
      SubsystemStatus of(SubsystemType t) =>
          subsystems.firstWhere((s) => s.type == t);
      final safety = of(SubsystemType.safety);
      final energy = of(SubsystemType.energy);

      final fresh = [
        for (final n in await settle(service.fetchNotifications()))
          if (seenIds.add(n.id)) n,
      ];
      for (final n in fresh) {
        if (n.title == 'Kadar gas tinggi') {
          gasAlerts++;
          expect(safety.hasAlert && !prevSafety, isTrue, reason: 'poll $i');
        } else if (n.title == 'Kapasitas Baterai Rendah') {
          expect(energy.hasAlert && !prevEnergy, isTrue, reason: 'poll $i');
        } else if (n.title == 'Subsistem Energi Offline') {
          expect(!energy.isOnline && prevEnergyOnline, isTrue, reason: 'poll $i');
        }
      }
      prevSafety = safety.hasAlert;
      prevEnergy = energy.hasAlert;
      prevEnergyOnline = energy.isOnline;
    }
    // Kebocoran 2%/polling: 400 polling hampir pasti memuat ≥1 kejadian,
    // jadi aturan transisi di atas benar-benar teruji.
    expect(gasAlerts, greaterThan(0));
  });
}
