import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

void main() {
  runApp(const Scanner3DApp());
}

class Scanner3DApp extends StatelessWidget {
  const Scanner3DApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: '3D Metal & Void Scanner',
      theme: ThemeData.dark(),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<ScanResult> _scanResults = [];
  bool _isScanning = false;
  BluetoothDevice? _connectedDevice;
  String _receivedData = "في انتظار الاتصال بالجهاز...";

  final List<double> _scanGridData = [];

  @override
  void initState() {
    super.initState();
    _startScan();
  }

  void _startScan() async {
    setState(() => _isScanning = true);
    
    FlutterBluePlus.scanResults.listen((results) {
      setState(() {
        _scanResults = results;
      });
    });

    await FlutterBluePlus.startScan(timeout: const Duration(seconds: 4));
    setState(() => _isScanning = false);
  }

  void _connectToDevice(BluetoothDevice device) async {
    await FlutterBluePlus.stopScan();

    try {
      await device.connect();
      setState(() {
        _connectedDevice = device;
        _receivedData = "تم الاتصال بنجاح! جاري استقبال البيانات...";
      });

      List<BluetoothService> services = await device.discoverServices();
      for (var service in services) {
        for (var characteristic in service.characteristics) {
          if (characteristic.properties.notify) {
            await characteristic.setNotifyValue(true);
            characteristic.value.listen((value) {
              String dataStr = String.fromCharCodes(value);
              setState(() {
                _receivedData = dataStr;
                double? val = double.tryParse(dataStr.replaceAll(RegExp(r'[^0-9.]'), ''));
                if (val != null) {
                  _scanGridData.add(val);
                }
              });
            });
          }
        }
      }
    } catch (e) {
      setState(() {
        _receivedData = "فشل الاتصال: $e";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('جهاز كشف المعادن والفراغات 3D'),
        backgroundColor: Colors.blueGrey[900],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              color: Colors.blueGrey[800],
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  children: [
                    Text(
                      _connectedDevice == null 
                          ? "غير متصل بجهاز" 
                          : "متصل بـ: ${_connectedDevice!.platformName}",
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "آخر قراءة من الحساس: $_receivedData", 
                      style: const TextStyle(color: Colors.amber),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            
            ElevatedButton.icon(
              onPressed: _isScanning ? null : _startScan,
              icon: const Icon(Icons.search),
              label: Text(_isScanning ? "جاري البحث عن الجهاز..." : "بحث عن الأجهزة القريبة"),
            ),
            const SizedBox(height: 10),

            Expanded(
              flex: 1,
              child: ListView.builder(
                itemCount: _scanResults.length,
                itemBuilder: (context, index) {
                  final data = _scanResults[index];
                  if (data.device.platformName.isEmpty) return const SizedBox();
                  return Card(
                    child: ListTile(
                      title: Text(data.device.platformName),
                      subtitle: Text(data.device.remoteId.toString()),
                      trailing: ElevatedButton(
                        onPressed: () => _connectToDevice(data.device),
                        child: const Text("اتصال"),
                      ),
                    ),
                  );
                },
              ),
            ),

            const Divider(),

            const Text(
              "شاشة العرض المرئي (مسح التربة):", 
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Expanded(
              flex: 2,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black,
                  border: Border.all(color: Colors.blueAccent),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: _scanGridData.isEmpty
                      ? const Text(
                          "ابدأ المسح لتحريك الخريطة...", 
                          style: TextStyle(color: Colors.grey),
                        )
                      : GridView.builder(
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 5,
                            crossAxisSpacing: 4,
                            mainAxisSpacing: 4,
                          ),
                          itemCount: _scanGridData.length,
                          itemBuilder: (context, index) {
                            double val = _scanGridData[index];
                            
                            Color cellColor = Colors.green;
                            if (val > 500) {
                              cellColor = Colors.red; // معدن
                            } else if (val < 200) {
                              cellColor = Colors.blue; // فراغ
                            }

                            return Container(
                              decoration: BoxDecoration(
                                color: cellColor,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Center(
                                child: Text(
                                  val.toInt().toString(),
                                  style: const TextStyle(fontSize: 10, color: Colors.white),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
