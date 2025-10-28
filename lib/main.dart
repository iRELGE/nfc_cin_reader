import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_nfc_kit/flutter_nfc_kit.dart';
import 'package:ndef/ndef.dart'
    as ndef; // optional: for constructing/writing NDEF

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NFC Scanner Demo',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const NfcScannerPage(),
    );
  }
}

class NfcScannerPage extends StatefulWidget {
  const NfcScannerPage({super.key});
  @override
  State<NfcScannerPage> createState() => _NfcScannerPageState();
}

class _NfcScannerPageState extends State<NfcScannerPage> {
  String _log = 'Press Scan and place a tag/card near the device.';
  bool _scanning = false;

  void _appendLog(String s) {
    setState(() => _log = '${DateTime.now().toIso8601String()} — $s\n\n$_log');
  }

  Future<void> _startScan() async {
    if (_scanning) return;
    setState(() => _scanning = true);
    _appendLog('Starting NFC poll...');

    try {
      // check availability
      var av = await FlutterNfcKit.nfcAvailability;
      _appendLog('NFC availability: $av');

      if (av != NFCAvailability.available) {
        _appendLog('NFC is not available on this device.');
        return;
      }

      // Start polling (timeout works on Android). The returned NFCTag contains metadata.
      var tag = await FlutterNfcKit.poll(
        timeout: const Duration(seconds: 20),
        iosAlertMessage: "Hold your device near the tag",
        iosMultipleTagMessage: "Multiple tags found, try again",
      );

      _appendLog('Tag detected: ${jsonEncode(tag.toJson())}');

      // Tag id (if provided) — often useful
      try {
        _appendLog('Tag id: ${tag.id ?? "<no id>"}');
      } catch (e) {
        _appendLog('Could not read tag.id: $e');
      }

      // If tag has NDEF, read decoded records
      if (tag.ndefAvailable == true) {
        _appendLog('NDEF available, reading decoded records...');
        try {
          var records = await FlutterNfcKit.readNDEFRecords(cached: false);
          if (records.isEmpty) {
            _appendLog('No decoded NDEF records found.');
          } else {
            for (var r in records) {
              _appendLog('NDEF decoded: ${r.toString()}');
            }
          }
        } catch (e) {
          _appendLog('Error reading decoded NDEF records: $e');
        }

        _appendLog('Reading raw NDEF records (hex payloads)...');
        try {
          var raw = await FlutterNfcKit.readNDEFRawRecords(cached: false);
          for (var r in raw) {
            _appendLog('NDEF raw: ${jsonEncode(r)}');
          }
        } catch (e) {
          _appendLog('Error reading raw NDEF: $e');
        }
      } else {
        _appendLog('NDEF not available for this tag.');
      }

      // Platform-specific: if ISO-7816 (smartcard) try a simple transceive example (APDU).
      // NOTE: real smartcards (payment cards) often require authentication and will not reveal
      // sensitive info. This example sends a generic APDU and may or may not return useful data.
      if (tag.type == NFCTagType.iso7816) {                           
        _appendLog(
          'ISO-7816 tag detected. Attempting sample transceive (APDU) ...',
        );
        try {
          // Example: GET DATA / Vendor-specific or simple status APDU — THIS IS JUST AN EXAMPLE
          // Replace with correct APDU for your target if you know what you are doing.
          var resp = await FlutterNfcKit.transceive(
            "00A4040000",
            timeout: const Duration(seconds: 5),
          );
          _appendLog('Transceive response (hex string): $resp');
        } catch (e) {
          _appendLog('Transceive failed or not supported: $e');
        }
      }

      // MIFARE / ISO15693 / sector reads have other APIs (authenticateSector, readBlock, etc.)
      if (tag.type == NFCTagType.mifare_classic) {
        _appendLog(
          'MIFARE Classic tag: you can authenticateSector/readBlock with plugin APIs.',
        );
      }
    } catch (e, st) {
      _appendLog('Error during NFC operation: $e\n$st');
    } finally {
      // Always call finish() to end the session (iOS shows a final message)
      try {
        await FlutterNfcKit.finish();
        _appendLog('NFC session finished.');
      } catch (e) {
        _appendLog('Error finishing NFC session: $e');
      }
      setState(() => _scanning = false);
    }
  }

  @override
  void dispose() {
    // Make sure session ended if page destroyed
    FlutterNfcKit.finish().catchError((_) {});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('NFC Scanner')),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          children: [
            ElevatedButton.icon(
              icon: const Icon(Icons.nfc),
              label: Text(_scanning ? 'Scanning…' : 'Scan'),
              onPressed: _scanning ? null : _startScan,
            ),
            const SizedBox(height: 12),
            Expanded(child: SingleChildScrollView(child: SelectableText(_log))),
          ],
        ),
      ),
    );
  }
}
