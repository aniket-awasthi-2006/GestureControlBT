import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_bluetooth_serial_plus/flutter_bluetooth_serial_plus.dart';

void main() => runApp(MyApp());

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      MaterialApp(debugShowCheckedModeBanner: false, home: BluetoothKeyboardPage());
}

class BluetoothKeyboardPage extends StatefulWidget {
  @override
  _BluetoothKeyboardPageState createState() => _BluetoothKeyboardPageState();
}

class _BluetoothKeyboardPageState extends State<BluetoothKeyboardPage> {
  List<BluetoothDevice> _pairedDevices = [];
  BluetoothDevice? _selectedDevice;
  BluetoothConnection? _connection;
  final TextEditingController _textController = TextEditingController();
  bool _isConnecting = false;
  bool _isConnected = false;

  @override
  void initState() {
    super.initState();
    _getPairedDevices();
  }

  Future<void> _getPairedDevices() async {
    try {
      final devices = await FlutterBluetoothSerial.instance.getBondedDevices();
      setState(() => _pairedDevices = devices);
    } catch (e) {
      debugPrint("Error fetching paired devices: $e");
    }
  }

  Future<void> _connect() async {
    if (_selectedDevice == null) return;
    setState(() => _isConnecting = true);
    try {
      final conn = await BluetoothConnection.toAddress(_selectedDevice!.address);
      debugPrint('Connected to the device');
      setState(() {
        _connection = conn;
        _isConnected = true;
      });

      conn.input?.listen((Uint8List data) {
        debugPrint('Data from laptop: ${ascii.decode(data)}');
      }).onDone(() {
        debugPrint('Disconnected by remote');
        setState(() => _isConnected = false);
      });
    } catch (e) {
      debugPrint('Cannot connect: $e');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Connection failed: $e')));
    } finally {
      setState(() => _isConnecting = false);
    }
  }

  Future<void> _disconnect() async {
    await _connection?.close();
    setState(() {
      _isConnected = false;
      _connection = null;
    });
  }

  Future<void> _sendText(String text) async {
    if (!_isConnected || _connection == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Not connected')));
      return;
    }
    final bytes = utf8.encode(text);
    _connection!.output.add(Uint8List.fromList(bytes));
    await _connection!.output.allSent;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Phone → Laptop Keyboard (RFCOMM)')),
      body: Padding(
        padding: EdgeInsets.all(12),
        child: Column(
          children: [
            DropdownButton<BluetoothDevice>(
              hint: Text('Select paired device'),
              value: _selectedDevice,
              items: _pairedDevices
                  .map((d) => DropdownMenuItem(
                        child: Text('${d.name ?? "Unknown"}\n${d.address}'),
                        value: d,
                      ))
                  .toList(),
              onChanged: (d) => setState(() => _selectedDevice = d),
            ),
            Row(
              children: [
                ElevatedButton(
                  onPressed: _isConnecting ? null : _connect,
                  child: Text(_isConnected ? 'Connected' : 'Connect'),
                ),
                SizedBox(width: 5),
                ElevatedButton(
                  onPressed: _isConnected ? _disconnect : null,
                  child: Text('Disconnect'),
                ),
                SizedBox(width: 5),
                ElevatedButton(
                  onPressed: _getPairedDevices,
                  child: Text('Refresh'),
                ),
              ],
            ),
            SizedBox(height: 20),
            TextField(
              controller: _textController,
              decoration: InputDecoration(labelText: 'Type here to send to laptop'),
              minLines: 1,
              maxLines: 5,
            ),
            SizedBox(height: 10),
            ElevatedButton(
              onPressed: () {
                final txt = _textController.text;
                if (txt.isNotEmpty) {
                  _sendText(txt);
                }
              },
              child: Text('Send text to laptop'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _connection?.dispose();
    _textController.dispose();
    super.dispose();
  }
}
