import 'package:flutter_test/flutter_test.dart';
import 'package:usbladk/services/usb_service.dart';

void main() {
  test('USB names and sizes are formatted consistently', () {
    const drive = UsbDrive(id: '/dev/sdb', name: 'Memoria', size: 17179869184);
    expect(drive.sizeLabel, '16.0 GB');
    expect(drive.displayName, contains('/dev/sdb'));
  });
}
