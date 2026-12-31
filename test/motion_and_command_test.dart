import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_house_app/core/theme/app_theme.dart';
import 'package:smart_house_app/models/device_control.dart';
import 'package:smart_house_app/models/subsystem_status.dart';
import 'package:smart_house_app/providers/control_provider.dart';
import 'package:smart_house_app/providers/dashboard_provider.dart';
import 'package:smart_house_app/screens/dashboard/dashboard_screen.dart';
import 'package:smart_house_app/services/mock_smart_house_service.dart';
import 'package:smart_house_app/widgets/device_control_card.dart';
import 'package:smart_house_app/widgets/status_chip.dart';

const _lamp = ControllableDevice(
  id: ControlDeviceId.houseLamp,
  name: 'Lampu LED Rumah',
  subsystemTitle: 'Jemuran & Lampu',
  isAutoMode: false,
  automationRule: 'aturan',
  isActive: true,
  activeLabel: 'ON',
  inactiveLabel: 'OFF',
  actionOnLabel: 'Nyalakan',
  actionOffLabel: 'Matikan',
);

/// Service yang jawaban perintahnya dikendalikan tes lewat [Completer].
class _ScriptedService extends MockSmartHouseService {
  List<ControllableDevice> devices = [_lamp];
  final commands = <Completer<ControllableDevice>>[];
  void Function()? lastOnAccepted;
  bool logsFail = false;

  final subsystemCalls = <Completer<List<SubsystemStatus>>>[];

  @override
  Future<List<ControllableDevice>> fetchControllableDevices() async => devices;

  @override
  Future<List<ControlLog>> fetchControlLogs() async {
    if (logsFail) throw Exception('jaringan');
    return const [];
  }

  @override
  Future<ControllableDevice> sendDeviceCommand({
    required ControlDeviceId deviceId,
    bool? targetActive,
    bool? targetAutoMode,
    void Function()? onAccepted,
  }) {
    lastOnAccepted = onAccepted;
    final c = Completer<ControllableDevice>();
    commands.add(c);
    return c.future;
  }

  @override
  Future<List<SubsystemStatus>> fetchSubsystems() {
    final c = Completer<List<SubsystemStatus>>();
    subsystemCalls.add(c);
    return c.future;
  }
}

SubsystemStatus _status(String title, {bool online = true}) => SubsystemStatus(
  type: SubsystemType.energy,
  title: title,
  isOnline: online,
  hasAlert: false,
  metrics: const [Metric(label: 'Baterai', value: '82', unit: '%')],
);

void main() {
  test('subsistem offline tidak menampilkan nilai lama', () {
    expect(_status('A').metrics.single.value, '82');
    final offline = _status('A', online: false).metrics.single;
    expect((offline.label, offline.value, offline.unit), ('Baterai', '-', ''));
  });

  group('CommandFailure.fromBridgeError', () {
    test('memetakan pesan bridge ke jenis kegagalan', () {
      expect(
        CommandFailure.fromBridgeError('Perangkat tidak merespons').kind,
        CommandFailureKind.timeout,
      );
      expect(
        CommandFailure.fromBridgeError(
          'Perintah kedaluwarsa sebelum terkirim ke perangkat',
        ).kind,
        CommandFailureKind.timeout,
      );
      expect(
        CommandFailure.fromBridgeError('Bridge tidak terhubung ke broker MQTT')
            .kind,
        CommandFailureKind.unreachable,
      );
      expect(
        CommandFailure.fromBridgeError('Gagal publish MQTT: x').kind,
        CommandFailureKind.unreachable,
      );
      final rejected = CommandFailure.fromBridgeError('Servo macet');
      expect(rejected.kind, CommandFailureKind.rejected);
      expect(rejected.message, 'Servo macet');
      expect(
        CommandFailure.fromBridgeError(null).kind,
        CommandFailureKind.rejected,
      );
    });
  });

  group('ControlProvider', () {
    test('tahap perintah: kirim -> menunggu perangkat -> selesai', () async {
      final service = _ScriptedService();
      final vm = ControlProvider(service);
      await pumpEventQueue();

      final result = vm.executeCommand(device: _lamp, targetActive: false);
      expect(vm.phaseOf(_lamp.id), CommandPhase.sending);
      // Status perangkat belum berubah hanya karena tombol ditekan.
      expect(vm.devices.single.isActive, isTrue);

      service.lastOnAccepted!();
      expect(vm.phaseOf(_lamp.id), CommandPhase.awaitingDevice);

      // Tombol ditekan lagi saat menunggu: ditolak, tidak mengirim ulang.
      final dup = await vm.executeCommand(device: _lamp, targetActive: false);
      expect(dup?.kind, CommandFailureKind.busy);
      expect(service.commands, hasLength(1));

      service.commands.single.complete(_lamp.copyWith(isActive: false));
      expect(await result, isNull);
      expect(vm.phaseOf(_lamp.id), isNull);
      expect(vm.devices.single.isActive, isFalse);
      vm.dispose();
    });

    test(
      'ditolak: alasan diteruskan dan status perangkat diambil ulang',
      () async {
        final service = _ScriptedService();
        final vm = ControlProvider(service);
        await pumpEventQueue();

        final result = vm.executeCommand(device: _lamp, targetActive: false);
        // ESP32 menolak, tetapi melaporkan dirinya kini dalam mode otomatis.
        service.devices = [_lamp.copyWith(isAutoMode: true)];
        service.commands.single.completeError(
          CommandFailure.fromBridgeError('Servo macet'),
        );

        final failure = await result;
        expect(failure?.kind, CommandFailureKind.rejected);
        expect(failure?.message, 'Servo macet');
        expect(vm.isDeviceBusy(_lamp.id), isFalse);
        expect(vm.devices.single.isAutoMode, isTrue);
        expect(vm.devices.single.isActive, isTrue);
        expect(vm.logs.first.status, CommandExecutionStatus.failed);
        vm.dispose();
      },
    );

    test(
      'galat tak dikenal dianggap belum terkonfirmasi, bukan gagal',
      () async {
        final service = _ScriptedService();
        final vm = ControlProvider(service);
        await pumpEventQueue();

        final result = vm.executeCommand(device: _lamp, targetActive: false);
        service.commands.single.completeError(Exception('socket'));
        expect((await result)?.kind, CommandFailureKind.unconfirmed);
        vm.dispose();
      },
    );

    test(
      'riwayat gagal dimuat tidak membatalkan perintah yang berhasil',
      () async {
        final service = _ScriptedService();
        final vm = ControlProvider(service);
        await pumpEventQueue();
        service.logsFail = true;

        final result = vm.executeCommand(device: _lamp, targetActive: false);
        service.commands.single.complete(_lamp.copyWith(isActive: false));
        expect(await result, isNull);
        expect(vm.logs.first.status, CommandExecutionStatus.success);
        vm.dispose();
      },
    );
  });

  testWidgets('Dashboard: jawaban lama yang tiba belakangan dibuang', (
    tester,
  ) async {
    final service = _ScriptedService();
    final vm = DashboardProvider(service);
    final first = service.subsystemCalls.single;

    unawaited(vm.refresh());
    final second = service.subsystemCalls.last;
    second.complete([_status('Baru')]);
    await tester.pump();
    first.complete([_status('Lama')]);
    await tester.pump();

    expect(vm.subsystems.single.title, 'Baru');
    vm.dispose();
  });

  testWidgets('Dashboard: pembaruan gagal menampilkan banner data lama', (
    tester,
  ) async {
    final service = _ScriptedService();
    final vm = DashboardProvider(service);
    service.subsystemCalls.single.complete([_status('Energi')]);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: vm,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const DashboardScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Tidak tersambung'), findsNothing);
    // Kotak metrik dan kartu subsistem.
    expect(find.text('82 %', findRichText: true), findsNWidgets(2));

    unawaited(vm.refresh());
    service.subsystemCalls.last.completeError(Exception('offline'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Tidak tersambung'), findsOneWidget);
    // Data lama tetap tampil, tidak dikosongkan.
    // Kotak metrik dan kartu subsistem.
    expect(find.text('82 %', findRichText: true), findsNWidgets(2));

    await tester.pumpWidget(const SizedBox());
    vm.dispose();
  });

  group('Gerak dikurangi', () {
    Widget lamp({required bool reduce}) => MaterialApp(
      theme: AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduce),
        child: const Center(child: IndicatorLamp(tone: LampTone.alert)),
      ),
    );

    testWidgets('lampu bahaya bernapas bila animasi aktif', (tester) async {
      await tester.pumpWidget(lamp(reduce: false));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('lampu bahaya diam bila animasi dimatikan', (tester) async {
      await tester.pumpWidget(lamp(reduce: true));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('semua durasi token nol', (tester) async {
      late HouseMotion motion;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) {
              motion = context.motion;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(motion.micro, Duration.zero);
      expect(motion.value, Duration.zero);
      expect(motion.component, Duration.zero);
      expect(motion.layout, Duration.zero);
      expect(motion.ambient, isFalse);
    });
  });

  testWidgets('Kartu perangkat: tahap tampil, status tetap yang dikonfirmasi', (
    tester,
  ) async {
    var taps = 0;
    Widget card(CommandPhase? phase) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: DeviceControlCard(
          device: _lamp,
          phase: phase,
          onToggleAutoMode: (_) {},
          onTriggerAction: (_) => taps++,
        ),
      ),
    );

    await tester.pumpWidget(card(null));
    await tester.tap(find.text('Matikan'));
    expect(taps, 1);

    await tester.pumpWidget(card(CommandPhase.awaitingDevice));
    await tester.pump(const Duration(milliseconds: 50));
    // Tombol yang sedang memudar keluar tidak bisa ditekan lagi.
    await tester.tap(find.text('Matikan'), warnIfMissed: false);
    expect(taps, 1);

    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Menunggu perangkat'), findsOneWidget);
    expect(find.text('Matikan'), findsNothing);
    expect(find.text('ON'), findsOneWidget);
  });
}
