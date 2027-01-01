import '../../models/device_control.dart';
import '../../models/subsystem_status.dart';

/// Foto lokal (sumber & lisensi: assets/images/CREDITS.md).
abstract final class AppImages {
  static const home = 'assets/images/home.webp';
  static const energy = 'assets/images/energy.webp';
}

extension SubsystemPhoto on SubsystemType {
  String get photo => switch (this) {
    SubsystemType.parking => 'assets/images/parking.webp',
    SubsystemType.laundryLight => 'assets/images/clothesline.webp',
    SubsystemType.safety => 'assets/images/safety.webp',
    SubsystemType.energy => AppImages.energy,
  };
}

extension DevicePhoto on ControlDeviceId {
  String get photo => switch (this) {
    ControlDeviceId.parkingGate => 'assets/images/gate.webp',
    ControlDeviceId.clothesline => 'assets/images/clothesline.webp',
    ControlDeviceId.houseLamp => 'assets/images/lamp.webp',
    ControlDeviceId.safetyAlarm => 'assets/images/alarm.webp',
  };
}
