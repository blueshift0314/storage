import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';

void main() => runApp(const MyApp());

class MyApp extends StatefulWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final flutterReactiveBle = FlutterReactiveBle();
  DiscoveredDevice? selectedDevice;
  late QualifiedCharacteristic writeCharacteristic;
  late QualifiedCharacteristic notifyCharacteristic;
  Stream<List<int>>? notifyStream;

  late StreamSubscription<DiscoveredDevice> subscription;

  @override
  void initState() {
    super.initState();
    flutterReactiveBle.statusStream.listen((status) {
      print("BLE Status: $status");
    });
  }

  void scanAndConnect() {
    subscription = flutterReactiveBle.scanForDevices(withServices: []).listen((
      device,
    ) {
      if (device.name.isNotEmpty && device.name.contains("FSC")) {
        selectedDevice = device;
        subscription.cancel();
        connectToDevice(device.id);
      }
    });
  }

  void connectToDevice(String deviceId) async {
    await flutterReactiveBle.connectToDevice(id: deviceId).first;

    // Deprecated 경고 무시해도 됨
    final services = await flutterReactiveBle.discoverServices(deviceId);

    for (var service in services) {
      for (var char in service.characteristics) {
        if (char.isWritableWithoutResponse || char.isWritableWithResponse) {
          writeCharacteristic = QualifiedCharacteristic(
            serviceId: service.serviceId,
            characteristicId: char.characteristicId,
            deviceId: deviceId,
          );
        }

        if (char.isNotifiable) {
          notifyCharacteristic = QualifiedCharacteristic(
            serviceId: service.serviceId,
            characteristicId: char.characteristicId,
            deviceId: deviceId,
          );

          notifyStream = flutterReactiveBle.subscribeToCharacteristic(
            notifyCharacteristic,
          );
          setState(() {});
        }
      }
    }
  }

  void sendMessage(String message) async {
    await flutterReactiveBle.writeCharacteristicWithResponse(
      writeCharacteristic,
      value: message.codeUnits,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text("BLE UART")),
        body: Column(
          children: [
            ElevatedButton(
              onPressed: scanAndConnect,
              child: const Text("Connect"),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton(
                  onPressed: () => sendMessage("yes"),
                  child: const Text("YES"),
                ),
                ElevatedButton(
                  onPressed: () => sendMessage("no"),
                  child: const Text("NO"),
                ),
              ],
            ),
            notifyStream != null
                ? StreamBuilder<List<int>>(
                    stream: notifyStream,
                    builder: (context, snapshot) {
                      final text = snapshot.data != null
                          ? String.fromCharCodes(snapshot.data!)
                          : '';
                      return Text("Received: $text");
                    },
                  )
                : const Text("Waiting for message..."),
          ],
        ),
      ),
    );
  }
}
