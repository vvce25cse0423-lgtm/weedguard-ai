import 'package:flutter/material.dart';
import 'package:weedguard/core/l10n/app_localizations.dart';
import 'package:weedguard/features/spray_window/data/spray_window_service.dart';
import 'package:weedguard/shared/models/field_model.dart';
import 'package:weedguard/shared/models/scan_model.dart';

class SprayWindowDialog extends StatefulWidget {
  final double windSpeed;
  final double temperature;
  final int humidity;
  final int rainChance;
  final String? locationName;
  final double? lat;
  final double? lon;
  final List<FieldModel> fields;
  final List<ScanModel> recentScans;

  const SprayWindowDialog({
    super.key,
    this.windSpeed = 6.8,
    this.temperature = 26.5,
    this.humidity = 62,
    this.rainChance = 12,
    this.locationName,
    this.lat,
    this.lon,
    this.fields = const [],
    this.recentScans = const [],
  });

  static Future<void> show(
    BuildContext context, {
    double windSpeed = 6.8,
    double temperature = 26.5,
    int humidity = 62,
    int rainChance = 12,
    String? locationName,
    double? lat,
    double? lon,
    List<FieldModel> fields = const [],
    List<ScanModel> recentScans = const [],
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SprayWindowDialog(
        windSpeed: windSpeed,
        temperature: temperature,
        humidity: humidity,
        rainChance: rainChance,
        locationName: locationName,
        lat: lat,
        lon: lon,
        fields: fields,
        recentScans: recentScans,
      ),
    );
  }

  @override
  State<SprayWindowDialog> createState() => _SprayWindowDialogState();
}

class _SprayWindowDialogState extends State<SprayWindowDialog> {
  FieldModel? _selectedField;
  bool _alertEnabled = false;
  bool _saving = false;
  String? _forecastBestWindow;

  @override
  void initState() {
    super.initState();
    if (widget.fields.isNotEmpty) {
      _selectedField = widget.fields.first;
    }
    _initMonitorState();
  }

  Future<void> _initMonitorState() async {
    final enabled = await SprayAlertMonitor.isEnabled();
    if (mounted) setState(() => _alertEnabled = enabled);
    await _refreshForecast();
  }

  Future<void> _refreshForecast() async {
    final effLat = _selectedField?.latitude ?? widget.lat;
    final effLon = _selectedField?.longitude ?? widget.lon;
    if (effLat == null || effLon == null) return;
    final slot = await SprayWindowService.findNextBestForecastSlot(
      lat: effLat,
      lon: effLon,
      cropType: _activeCropType,
    );
    if (mounted && slot != null) {
      setState(() => _forecastBestWindow = slot.windowLabel);
    }
  }

  String get _activeCropType {
    if (_selectedField != null && _selectedField!.cropType.isNotEmpty) {
      return _selectedField!.cropType;
    }
    for (final s in widget.recentScans) {
      if ((s.cropName ?? '').isNotEmpty) return s.cropName!;
    }
    return 'Field Crop';
  }

  List<String> get _activeWeeds {
    final Set<String> weeds = {};
    for (final s in widget.recentScans) {
      if (_selectedField == null || s.fieldId == _selectedField!.id) {
        weeds.addAll(s.weedNames);
      }
    }
    if (weeds.isEmpty && widget.recentScans.isNotEmpty) {
      weeds.addAll(widget.recentScans.first.weedNames);
    }
    return weeds.take(4).toList();
  }

  String get _activeLocationName {
    final fieldLoc = _selectedField?.locationLabel;
    if (fieldLoc != null && fieldLoc.trim().isNotEmpty) return fieldLoc.trim();
    if (widget.locationName != null && widget.locationName!.trim().isNotEmpty) {
      return widget.locationName!.trim();
    }
    return 'Your Field Location';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = l10n.locale.languageCode;
    final weeds = _activeWeeds;
    final crop = _activeCropType;
    final location = _activeLocationName;

    final analysis = SprayWindowService.calculateSuitability(
      windSpeed: widget.windSpeed,
      temperature: widget.temperature,
      humidity: widget.humidity,
      rainChance: widget.rainChance,
      cropType: crop,
      weeds: weeds,
      locationName: location,
      forecastBestWindow: _forecastBestWindow,
    );

    Color themeColor;
    IconData statusIcon;
    String statusTitle;
    String description;

    switch (analysis.suitability) {
      case SpraySuitability.optimal:
        themeColor = const Color(0xFF2E7D32);
        statusIcon = Icons.check_circle_outline;
        statusTitle = l10n.sprayOptimalTitle;
        description = l10n.sprayOptimalDesc;
        break;
      case SpraySuitability.caution:
        themeColor = Colors.orange.shade800;
        statusIcon = Icons.warning_amber_rounded;
        statusTitle = l10n.sprayCautionTitle;
        description = l10n.sprayCautionDesc;
        break;
      case SpraySuitability.dangerous:
        themeColor = Colors.red.shade700;
        statusIcon = Icons.cancel_outlined;
        statusTitle = l10n.sprayDangerousTitle;
        description = l10n.sprayDangerousDesc;
        break;
    }

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
          20, 16, 20, 24 + MediaQuery.of(context).padding.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: themeColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.wb_twilight_rounded, color: themeColor, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.sprayDialogTitle,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '$location • $crop',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
                if (_alertEnabled)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFF81C784)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.notifications_active, size: 12, color: Color(0xFF1B5E20)),
                        SizedBox(width: 4),
                        Text(
                          'Active',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1B5E20),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),

            // Optional field selector if user has multiple fields
            if (widget.fields.length > 1) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<FieldModel>(
                value: _selectedField,
                isDense: true,
                decoration: InputDecoration(
                  labelText: lang == 'kn'
                      ? 'ಹೊಲ ಆರಿಸಿ'
                      : (lang == 'hi' ? 'खेत चुनें' : 'Target Field'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                items: widget.fields
                    .map((f) => DropdownMenuItem(
                          value: f,
                          child: Text('${f.name} (${f.cropType})',
                              overflow: TextOverflow.ellipsis),
                        ))
                    .toList(),
                onChanged: (f) {
                  if (f == null) return;
                  setState(() {
                    _selectedField = f;
                    _forecastBestWindow = null;
                  });
                  _refreshForecast();
                },
              ),
            ],

            const SizedBox(height: 14),

            // Suitability Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: themeColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: themeColor.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Icon(statusIcon, color: themeColor, size: 36),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          statusTitle,
                          style: TextStyle(
                            color: themeColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          description,
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade800),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: themeColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${analysis.sprayScore}%',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Telemetry Grid
            Row(
              children: [
                _buildMetricTile(
                    l10n.windSpeed,
                    '${analysis.windSpeedKmh.toStringAsFixed(1)} km/h',
                    Icons.air,
                    analysis.windSpeedKmh < 12 ? Colors.green.shade700 : Colors.red.shade700),
                const SizedBox(width: 8),
                _buildMetricTile(
                    l10n.temperature,
                    '${analysis.temperatureC.round()}°C',
                    Icons.thermostat,
                    analysis.temperatureC < 30 ? Colors.green.shade700 : Colors.orange.shade700),
                const SizedBox(width: 8),
                _buildMetricTile(
                    l10n.rainRisk,
                    '${analysis.rainProbability}%',
                    Icons.umbrella,
                    analysis.rainProbability < 20 ? Colors.green.shade700 : Colors.red.shade700),
                const SizedBox(width: 8),
                _buildMetricTile(l10n.humidity, '${analysis.humidityPercent}%',
                    Icons.water_drop, Colors.blue.shade700),
              ],
            ),
            const SizedBox(height: 14),

            // Best Window + Crop & Weed Intelligence
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F8E9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFC5E1A5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.access_time_filled, color: Color(0xFF33691E), size: 19),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          analysis.recommendedTimeWindow,
                          style: const TextStyle(
                            color: Color(0xFF33691E),
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (analysis.cropAdvice != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      '🌱 $crop: ${analysis.cropAdvice}',
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF2E4E1E), height: 1.3),
                    ),
                  ],
                  if (analysis.weedAdvice != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      '🌿 ${weeds.join(", ")}: ${analysis.weedAdvice}',
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF2E4E1E), height: 1.3),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Schedule Notification Action
            Row(
              children: [
                if (_alertEnabled) ...[
                  OutlinedButton(
                    onPressed: _saving
                        ? null
                        : () async {
                            await SprayAlertMonitor.disableAlert();
                            if (context.mounted) {
                              setState(() => _alertEnabled = false);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(lang == 'kn'
                                      ? 'ಸಿಂಪರಣಾ ಎಚ್ಚರಿಕೆ ನಿಲ್ಲಿಸಲಾಗಿದೆ'
                                      : (lang == 'hi'
                                          ? 'छिड़काव अलर्ट बंद कर दिया गया'
                                          : 'Spray alert turned off')),
                                ),
                              );
                            }
                          },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                      side: BorderSide(color: Colors.red.shade300),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Icon(Icons.notifications_off_outlined, size: 20),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _saving
                        ? null
                        : () async {
                            setState(() => _saving = true);
                            await SprayAlertMonitor.enableAndNotify(
                              windSpeedKmh: widget.windSpeed,
                              temperatureC: widget.temperature,
                              humidityPercent: widget.humidity,
                              rainChance: widget.rainChance,
                              cropType: crop,
                              weeds: weeds,
                              locationName: location,
                              lat: _selectedField?.latitude ?? widget.lat,
                              lon: _selectedField?.longitude ?? widget.lon,
                              languageCode: lang,
                            );
                            if (context.mounted) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '${l10n.sprayReminderScheduled} ($crop • $location)',
                                  ),
                                  backgroundColor: const Color(0xFF1B5E20),
                                ),
                              );
                            }
                          },
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.notifications_active),
                    label: Text(_alertEnabled
                        ? (lang == 'kn'
                            ? 'ಎಚ್ಚರಿಕೆ ನವೀಕರಿಸಿ'
                            : (lang == 'hi' ? 'अलर्ट अपडेट करें' : 'Update Spray Alert'))
                        : l10n.setSprayAlert),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1B5E20),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricTile(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: color),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(fontSize: 9.5, color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
