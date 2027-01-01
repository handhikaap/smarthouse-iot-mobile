import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_house_app/core/theme/app_images.dart';
import 'package:smart_house_app/core/theme/app_theme.dart';
import 'package:smart_house_app/models/device_control.dart';
import 'package:smart_house_app/models/sensor_history.dart';
import 'package:smart_house_app/models/subsystem_status.dart';
import 'package:smart_house_app/providers/control_provider.dart';
import 'package:smart_house_app/providers/dashboard_provider.dart';
import 'package:smart_house_app/screens/control/control_screen.dart';
import 'package:smart_house_app/screens/dashboard/dashboard_screen.dart';
import 'package:smart_house_app/services/mock_smart_house_service.dart';
import 'package:smart_house_app/widgets/device_tile.dart';
import 'package:smart_house_app/widgets/photo_header.dart';
import 'package:smart_house_app/widgets/reading_gauge.dart';
import 'package:smart_house_app/widgets/subsystem_card.dart';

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

/// Status subsistem ditentukan tes, langsung tanpa jeda.
class _FixedService extends MockSmartHouseService {
  List<SubsystemStatus> subsystems = [];
  int commands = 0;

  @override
  Future<List<SubsystemStatus>> fetchSubsystems() async => subsystems;

  @override
  Future<ControllableDevice> sendDeviceCommand({
    required ControlDeviceId deviceId,
    bool? targetActive,
    bool? targetAutoMode,
    void Function()? onAccepted,
  }) {
    commands++;
    return super.sendDeviceCommand(
      deviceId: deviceId,
      targetActive: targetActive,
      targetAutoMode: targetAutoMode,
      onAccepted: onAccepted,
    );
  }
}

SubsystemStatus _energy(String battery, {bool online = true}) =>
    SubsystemStatus(
      type: SubsystemType.energy,
      title: 'Energi',
      isOnline: online,
      hasAlert: false,
      metrics: [
        Metric(label: 'Baterai', value: battery, unit: '%'),
        const Metric(label: 'Panel surya', value: 'Mengisi'),
      ],
    );

void main() {
  test('gaugeFraction: dalam skala, di luar skala, dan tanpa rentang', () {
    expect(gaugeFraction(25, 0, 100), 0.25);
    expect(gaugeFraction(120, 0, 100), 1);
    expect(gaugeFraction(-5, 0, 100), 0);
    expect(gaugeFraction(3, 3, 3), 0.5);
  });

  testWidgets('Gauge: persen memakai skala 0-100, tanpa data tidak tampil', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    Widget gauge(List<HistoryPoint> points) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: ReadingGauge(
          series: SensorSeries(
            parameterName: 'Kapasitas Baterai',
            unit: '%',
            points: points,
          ),
        ),
      ),
    );

    await tester.pumpWidget(gauge(const []));
    expect(find.textContaining('Baterai'), findsNothing);

    await tester.pumpWidget(
      gauge([HistoryPoint(timestamp: DateTime(2026, 12, 18, 9, 5), value: 82)]),
    );
    expect(
      find.bySemanticsLabel(
        'Kapasitas Baterai 82 %, diukur 18/12 09:05, skala 0 sampai 100 %',
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('Tren metrik: maks. 30 angka, kosong saat offline', (
    tester,
  ) async {
    final service = _FixedService()..subsystems = [_energy('0')];
    final vm = DashboardProvider(service);
    await tester.pump();
    for (var i = 1; i <= 35; i++) {
      service.subsystems = [_energy('$i')];
      await vm.refresh();
    }
    final trend = vm.trendOf(SubsystemType.energy, 'Baterai');
    expect((trend.length, trend.first, trend.last), (30, 6, 35));
    // Nilai teks bukan angka: tidak ada tren.
    expect(vm.trendOf(SubsystemType.energy, 'Panel surya'), isEmpty);

    service.subsystems = [_energy('35', online: false)];
    await vm.refresh();
    expect(vm.trendOf(SubsystemType.energy, 'Baterai'), isEmpty);
    vm.dispose();
  });

  testWidgets('Tombol daya mati selama perintah berjalan', (tester) async {
    final sent = <bool>[];
    Widget tile(CommandPhase? phase) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SizedBox(
          width: 180,
          child: DeviceTile(
            device: _lamp,
            phase: phase,
            onOpen: () {},
            onTriggerAction: sent.add,
          ),
        ),
      ),
    );

    await tester.pumpWidget(tile(null));
    await tester.tap(find.byTooltip('Matikan · Lampu LED Rumah'));
    expect(sent, [false]);

    await tester.pumpWidget(tile(CommandPhase.awaitingDevice));
    await tester.tap(find.byTooltip('Matikan · Lampu LED Rumah'));
    expect(sent, [false]);
    expect(find.text('Menunggu perangkat'), findsOneWidget);
    // Status tetap yang dikonfirmasi perangkat.
    expect(find.text('ON'), findsOneWidget);
  });

  testWidgets('Tombol daya palang tetap meminta konfirmasi', (tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final service = _FixedService();
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ControlProvider(service),
        child: MaterialApp(theme: AppTheme.light, home: const ControlScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.byTooltip('Buka Palang · Palang Parkir'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Konfirmasi perintah'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(service.commands, 0);

    // Filter hanya menyisakan perangkat subsistem yang dipilih.
    final filter = find.widgetWithText(ChoiceChip, 'Keamanan');
    await tester.ensureVisible(filter);
    await tester.pump();
    await tester.tap(filter);
    await tester.pump();
    expect(find.text('Alarm Darurat'), findsOneWidget);
    expect(find.text('Palang Parkir'), findsNothing);
  });

  testWidgets('Header foto: penuh di HP, lebarnya dibatasi di jendela lebar', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    for (final (window, photo) in [(390.0, 390.0), (1477.0, 720.0)]) {
      tester.view.physicalSize = Size(window, 800);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: PhotoHeader(
              image: AppImages.home,
              child: SizedBox(width: double.infinity, height: 300),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(Image)).width, photo);
    }
  });

  testWidgets('Kartu kondisi: panah hanya untuk satu masalah, tanpa bilah '
      'kosong', (tester) async {
    SubsystemStatus parking(bool online) => SubsystemStatus(
      type: SubsystemType.parking,
      title: 'Parkiran',
      isOnline: online,
      hasAlert: false,
      metrics: const [],
    );
    final service = _FixedService();
    final vm = DashboardProvider(service);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: vm,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const DashboardScreen(),
        ),
      ),
    );
    // (energi online, parkiran online) -> (ada panah, ada bilah)
    for (final (energy, park, arrow, bar) in [
      (true, true, false, true),
      (true, false, true, true),
      (false, false, false, false),
    ]) {
      service.subsystems = [_energy('80', online: energy), parking(park)];
      await vm.refresh();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final card = find.ancestor(
        of: find.text('Kondisi rumah'),
        matching: find.byType(Card),
      );
      Finder inCard(Finder f) => find.descendant(of: card, matching: f);
      expect(
        inCard(find.byIcon(Icons.chevron_right_rounded)),
        arrow ? findsOneWidget : findsNothing,
      );
      expect(
        tester.widget<InkWell>(inCard(find.byType(InkWell))).onTap,
        arrow ? isNotNull : isNull,
      );
      expect(
        inCard(find.byType(LevelBar)),
        bar ? findsOneWidget : findsNothing,
      );
    }
    vm.dispose();
  });
}
