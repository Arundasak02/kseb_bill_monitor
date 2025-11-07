import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'package:home_widget/home_widget.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KSEBWidgetApp());
}

class KSEBWidgetApp extends StatelessWidget {
  const KSEBWidgetApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KSEB Bill Monitor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.teal,
        useMaterial3: true,
        brightness: Brightness.light,
        appBarTheme: const AppBarTheme(
          elevation: 0,
          centerTitle: true,
        ),
        cardTheme: CardThemeData(
          elevation: 8, // Increased elevation for more prominent shadow
          shadowColor: Color.fromARGB(128, 0, 0, 0), // Darker shadow for glass effect
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20), // More rounded corners for modern look
          ),
        ),
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.teal,
        useMaterial3: true,
        brightness: Brightness.dark,
        appBarTheme: const AppBarTheme(
          elevation: 0,
          centerTitle: true,
        ),
        cardTheme: CardThemeData(
          elevation: 8, // Increased elevation for more prominent shadow
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20), // More rounded corners for modern look
          ),
        ),
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Map<String, dynamic>? widgetData;
  Map<String, dynamic>? fullData;
  bool isLoading = true;
  String? errorMessage;
  Timer? refreshTimer;
  DateTime? lastUpdated;

  @override
  void initState() {
    super.initState();
    fetchData();
    // Auto-refresh every 30 seconds
    refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) => fetchData());
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> fetchData() async {
    try {
      setState(() {
        isLoading = true;
        errorMessage = null;
      });

      // Fetch widget data
      final widgetResponse = await http.get(
        Uri.parse('https://kseb-bill-default-rtdb.firebaseio.com/devices/esp8266_device_001/widget.json'),
      ).timeout(const Duration(seconds: 10));

      // Fetch full data
      final fullResponse = await http.get(
        Uri.parse('https://kseb-bill-default-rtdb.firebaseio.com/devices/esp8266_device_001/current.json'),
      ).timeout(const Duration(seconds: 10));

      if (widgetResponse.statusCode == 200) {
        final wData = json.decode(widgetResponse.body);
        final fData = json.decode(fullResponse.body);

        setState(() {
          widgetData = wData;
          fullData = fData;
          isLoading = false;
          lastUpdated = DateTime.now();
        });

        // Update home screen widget
        if (wData != null) {
          await updateWidget(wData);
        }
      } else {
        setState(() {
          errorMessage = 'Failed to load data (HTTP ${widgetResponse.statusCode})';
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Error: $e';
        isLoading = false;
      });
    }
  }

  Future<void> updateWidget(Map<String, dynamic> data) async {
    try {
      await HomeWidget.saveWidgetData<double>('energy_kwh', (data['energy_kwh'] ?? 0).toDouble());
      await HomeWidget.saveWidgetData<double>('bill_rs', (data['bill_rs'] ?? 0).toDouble());
      await HomeWidget.saveWidgetData<int>('voltage', data['voltage'] ?? 230);
      await HomeWidget.saveWidgetData<double>('current', (data['current'] ?? 0).toDouble());
      await HomeWidget.saveWidgetData<int>('power_w', data['power_w'] ?? 0);
      await HomeWidget.saveWidgetData<String>('slab', data['slab'] ?? '0-100');
      await HomeWidget.saveWidgetData<String>('load', data['load'] ?? 'IDLE');
      await HomeWidget.saveWidgetData<String>('last_updated', _formatTime(DateTime.now()));

      debugPrint('Sending bill_rs to widget: ${data['bill_rs']}'); // Debug print

      await HomeWidget.updateWidget(
        androidName: 'KsebWidgetProvider',
        iOSName: 'KSEBWidget',
      );
    } catch (e) {
      debugPrint('Error updating widget: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('KSEB Bill Monitor'),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: fetchData,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? _buildErrorView()
          : widgetData == null
          ? const Center(child: Text('No data available'))
          : RefreshIndicator(
        onRefresh: fetchData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              if (lastUpdated != null)
                Text(
                  'Last updated: ${_formatTime(lastUpdated!)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              const SizedBox(height: 16),
              _buildMainCard(),
              const SizedBox(height: 16),
              _buildPowerCard(),
              const SizedBox(height: 16),
              _buildDetailsCard(),
              const SizedBox(height: 16),
              _buildAddWidgetButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 16),
            Text(
              'Connection Error',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              errorMessage ?? 'Unknown error',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: fetchData,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainCard() {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Expanded(
                  child: _buildMetric(
                    '${widgetData!['energy_kwh'].toStringAsFixed(2)}',
                    'kWh',
                    'Energy',
                    Icons.bolt,
                    Colors.orange,
                  ),
                ),
                Container(width: 1, height: 60, color: Colors.grey[300]),
                Expanded(
                  child: _buildMetric(
                    '₹${widgetData!['bill_rs'].toStringAsFixed(2)}',
                    '',
                    'Bill',
                    Icons.currency_rupee,
                    Colors.green,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPowerCard() {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Expanded(
              child: _buildMetric(
                '${widgetData!['power_w']}',
                'W',
                'Power',
                Icons.flash_on,
                Colors.blue,
              ),
            ),
            Container(width: 1, height: 60, color: Colors.grey[300]),
            Expanded(
              child: _buildMetric(
                widgetData!['load'],
                '',
                'Load Status',
                Icons.trending_up,
                _getLoadColor(widgetData!['load']),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailsCard() {
    if (fullData == null) return const SizedBox();

    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Electrical Details',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 16),
            _buildDetailRow('Voltage', '${fullData!['voltage']} V'),
            _buildDetailRow('Current', '${fullData!['current']} A'),
            _buildDetailRow('Power Factor', '${fullData!['power_factor']}'),
            _buildDetailRow('Apparent Power', '${fullData!['apparent_power_va']} VA'),
            _buildDetailRow('Reactive Power', '${fullData!['reactive_power_var']} VAR'),
            const Divider(height: 24),
            _buildDetailRow('Tariff Slab', widgetData!['slab']),
            _buildDetailRow('Upload Count', '${fullData!['upload_count']}'),
          ],
        ),
      ),
    );
  }

  Widget _buildMetric(
      String value, String unit, String label, IconData icon, Color color) {
    return Column(
      children: [
        Icon(icon, size: 40, color: color),
        const SizedBox(height: 12),
        Text(
          value,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        if (unit.isNotEmpty)
          Text(
            unit,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Colors.grey[600],
            ),
          ),
        const SizedBox(height: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          Text(
            value,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.secondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddWidgetButton() {
    return Card(
      elevation: 2,
      child: InkWell(
        onTap: () {
          // Attempt to add the widget directly to the home screen
          HomeWidget.requestPinWidget(androidName: "KsebWidgetProvider");
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.widgets, color: Theme.of(context).primaryColor),
              const SizedBox(width: 12),
              const Text(
                'Add Widget to Home Screen',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getLoadColor(String load) {
    switch (load) {
      case 'IDLE':
        return Colors.grey;
      case 'LOW':
        return Colors.green;
      case 'MEDIUM':
        return Colors.orange;
      case 'HIGH':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final diff = now.difference(time);

    if (diff.inSeconds < 60) {
      return 'Just now';
    } else if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m ago';
    } else if (diff.inHours < 24) {
      return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    } else {
      return '${time.day.toString().padLeft(2, '0')}/${time.month.toString().padLeft(2, '0')} ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    }
  }
}
