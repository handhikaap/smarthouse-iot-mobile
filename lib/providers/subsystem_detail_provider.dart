import 'package:flutter/foundation.dart';

import '../models/sensor_history.dart';
import '../models/subsystem_status.dart';
import '../services/smart_house_service.dart';

/// Mengelola state halaman Detail Subsistem:
/// filter periode (1–30 hari), pilihan parameter grafik, dan pemuatan data.
class SubsystemDetailProvider extends ChangeNotifier {
  final SmartHouseService _service;
  final SubsystemType subsystemType;

  SubsystemDetailProvider(this._service, {required this.subsystemType}) {
    loadHistory();
  }

  HistoryPeriod _period = HistoryPeriod.day1;
  List<SensorSeries> _seriesList = [];
  int _selectedSeriesIndex = 0;
  bool _isLoading = true;
  String? _error;

  HistoryPeriod get period => _period;
  List<SensorSeries> get seriesList => _seriesList;
  int get selectedSeriesIndex => _selectedSeriesIndex;
  bool get isLoading => _isLoading;
  String? get error => _error;

  SensorSeries? get currentSeries {
    if (_seriesList.isEmpty) return null;
    final safeIndex = _selectedSeriesIndex.clamp(0, _seriesList.length - 1);
    return _seriesList[safeIndex];
  }

  Future<void> loadHistory() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _seriesList = await _service.fetchHistory(subsystemType, _period);
      if (_selectedSeriesIndex >= _seriesList.length) {
        _selectedSeriesIndex = 0;
      }
    } catch (e) {
      _error = 'Gagal memuat riwayat data.';
    }

    _isLoading = false;
    notifyListeners();
  }

  void selectPeriod(HistoryPeriod newPeriod) {
    if (_period == newPeriod) return;
    _period = newPeriod;
    loadHistory();
  }

  void selectSeries(int index) {
    if (index < 0 || index >= _seriesList.length) return;
    if (_selectedSeriesIndex == index) return;
    _selectedSeriesIndex = index;
    notifyListeners();
  }
}
