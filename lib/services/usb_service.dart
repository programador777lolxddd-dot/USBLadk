import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class UsbDrive {
  const UsbDrive({required this.id, required this.name, required this.size});
  final String id;
  final String name;
  final int size;
  String get sizeLabel => size >= 1073741824
      ? '${(size / 1073741824).toStringAsFixed(1)} GB'
      : '${(size / 1048576).toStringAsFixed(0)} MB';
  String get displayName => '$name · $sizeLabel · $id';
}

class UsbService {
  static const MethodChannel _channel = MethodChannel('com.usbladk/usb');

  Future<List<UsbDrive>> drives() async {
    if (Platform.isAndroid) {
      final raw = await _channel.invokeListMethod<dynamic>('listUsb') ?? [];
      return raw.map((v) {
        final m = Map<String, dynamic>.from(v as Map);
        return UsbDrive(
          id: m['id'].toString(),
          name: m['name'].toString(),
          size: (m['size'] as num).toInt(),
        );
      }).toList();
    }
    if (Platform.isLinux) return _linuxDrives();
    if (Platform.isWindows) return _windowsDrives();
    throw const FileSystemException('Plataforma no compatible.');
  }

  Future<List<UsbDrive>> _linuxDrives() async {
    final p = await Process.run('lsblk', [
      '-J', '-b', '-o', 'PATH,TYPE,TRAN,SIZE,MODEL,MOUNTPOINTS',
    ]);
    if (p.exitCode != 0) throw FileSystemException('lsblk: ${p.stderr}');
    final map = jsonDecode(p.stdout as String) as Map<String, dynamic>;
    final list = map['blockdevices'] as List<dynamic>? ?? [];
    return list.whereType<Map<String, dynamic>>().where((m) {
      return m['type'] == 'disk' && m['tran'] == 'usb' &&
          (m['path'] as String? ?? '').startsWith('/dev/');
    }).map((m) => UsbDrive(
      id: m['path'] as String,
      name: (m['model'] as String? ?? 'Memoria USB').trim().isEmpty
          ? 'Memoria USB' : (m['model'] as String).trim(),
      size: (m['size'] as num).toInt(),
    )).toList();
  }

  Future<List<UsbDrive>> _windowsDrives() async {
    const script = r'''
$ErrorActionPreference='Stop'
@(Get-Disk | Where-Object { $_.BusType -eq 'USB' -and -not $_.IsBoot -and -not $_.IsSystem } | ForEach-Object {
  [pscustomobject]@{ id=[string]$_.Number; name=[string]$_.FriendlyName; size=[long]$_.Size }
}) | ConvertTo-Json -Compress
''';
    final p = await Process.run('powershell.exe',
        ['-NoProfile', '-NonInteractive', '-Command', script]);
    if (p.exitCode != 0) throw FileSystemException('PowerShell: ${p.stderr}');
    final raw = (p.stdout as String).trim();
    if (raw.isEmpty) return [];
    final value = jsonDecode(raw);
    final list = value is List ? value : [value];
    return list.whereType<Map<String, dynamic>>().map((m) =>
      UsbDrive(id: m['id'].toString(), name: m['name'].toString(),
        size: (m['size'] as num).toInt())).toList();
  }

  Future<void> flash({
    required String imagePath,
    required UsbDrive target,
    required ValueChanged<double> onProgress,
  }) async {
    final image = File(imagePath);
    if (!await image.exists()) throw const FileSystemException('Imagen no encontrada.');
    final size = await image.length();
    if (size == 0 || size > target.size) {
      throw const FileSystemException('La imagen está vacía o no cabe en el USB.');
    }
    // A fresh scan prevents overwriting the wrong device after reconnection.
    final fresh = await drives();
    if (!fresh.any((d) => d.id == target.id && d.size == target.size)) {
      throw const FileSystemException('El USB cambió o fue desconectado. Actualiza la lista.');
    }
    if (Platform.isAndroid) {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'progress') {
          final v = (call.arguments as num).toDouble();
          onProgress(v.clamp(0.0, 1.0));
        }
      });
      try {
        await _channel.invokeMethod<void>('writeUsb', {
          'image': imagePath, 'deviceId': target.id, 'imageSize': size
        });
      } finally {
        _channel.setMethodCallHandler(null);
      }
      onProgress(1);
    } else if (Platform.isLinux) {
      await _flashLinux(imagePath, target, size, onProgress);
    } else if (Platform.isWindows) {
      await _flashWindows(imagePath, target, size, onProgress);
    } else {
      throw const FileSystemException('Plataforma no compatible.');
    }
  }

  Future<void> _flashLinux(String path, UsbDrive target, int total,
      ValueChanged<double> onProgress) async {
    if (!RegExp(r'^/dev/[a-zA-Z0-9_-]+$').hasMatch(target.id)) {
      throw const FileSystemException('Ruta de USB no válida.');
    }
    final scan = await Process.run('lsblk', [
      '-J', '-o', 'PATH,TYPE,TRAN,MOUNTPOINTS', target.id,
    ]);
    if (scan.exitCode != 0) throw FileSystemException('lsblk: ${scan.stderr}');
    final parsed = jsonDecode(scan.stdout as String) as Map<String, dynamic>;
    final devices = (parsed['blockdevices'] as List<dynamic>?) ?? [];
    if (devices.isEmpty || (devices.first as Map)['tran'] != 'usb') {
      throw const FileSystemException('El destino ya no es un disco USB.');
    }
    final mountTargets = <String>[];
    void visit(dynamic node) {
      final m = Map<String, dynamic>.from(node as Map);
      final mountpoints = (m['mountpoints'] as List<dynamic>?) ?? [];
      for (final mount in mountpoints) {
        if (mount == null || mount.toString().isEmpty) continue;
        if (mount == '/' || mount == '/home' ||
            mount.toString().startsWith('/boot')) {
          throw const FileSystemException('El dispositivo contiene particiones del sistema.');
        }
        final device = m['path']?.toString();
        if (device != null) mountTargets.add(device);
      }
      for (final sub in (m['children'] as List<dynamic>?) ?? []) {
        visit(sub);
      }
    }
    visit(devices.first);
    // Never continue after a failed unmount.
    for (final partition in mountTargets.reversed) {
      final result = await Process.run('udisksctl', ['unmount', '-b', partition]);
      if (result.exitCode != 0) {
        throw FileSystemException('No se pudo desmontar $partition: ${result.stderr}');
      }
    }
    final dd = await File('/usr/bin/dd').exists() ? '/usr/bin/dd' : '/bin/dd';
    final process = await Process.start('pkexec', [
      dd, 'if=$path', 'of=${target.id}', 'bs=4M', 'conv=fsync',
      'status=progress',
    ]);
    final errors = StringBuffer();
    final output = process.stderr.transform(utf8.decoder).listen((fragment) {
      errors.write(fragment);
      final found = RegExp(r'(\d+)\s+bytes').allMatches(fragment);
      if (found.isNotEmpty) {
        final bytes = int.tryParse(found.last.group(1) ?? '');
        if (bytes != null) onProgress((bytes / total).clamp(0.0, 1.0));
      }
    });
    await process.stdout.drain<void>();
    final code = await process.exitCode;
    await output.asFuture<void>().catchError((_) {});
    if (code != 0) {
      throw FileSystemException('La escritura falló (código $code). ${errors.toString()}');
    }
    onProgress(1);
  }

  Future<void> _flashWindows(String path, UsbDrive target, int total,
      ValueChanged<double> onProgress) async {
    final number = int.tryParse(target.id);
    if (number == null || number < 0) {
      throw const FileSystemException('Número de disco inválido.');
    }
    final script = await rootBundle.loadString('assets/windows_flash.ps1');
    final dir = await Directory.systemTemp.createTemp('usbladk_');
    final file = File('${dir.path}${Platform.pathSeparator}flash.ps1');
    await file.writeAsString(script);
    try {
      final p = await Process.start('powershell.exe', [
        '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass',
        '-File', file.path, '-Image', path, '-DiskNumber', '$number',
      ]);
      final errors = StringBuffer();
      final output = p.stdout.transform(utf8.decoder)
          .transform(const LineSplitter()).listen((line) {
        if (line.startsWith('PROGRESS:')) {
          final b = int.tryParse(line.substring(9));
          if (b != null) onProgress((b / total).clamp(0.0, 1.0));
        }
      });
      final err = p.stderr.transform(utf8.decoder).listen(errors.write);
      final code = await p.exitCode;
      await output.cancel();
      await err.cancel();
      if (code != 0) {
        throw FileSystemException('Error al escribir USB. Ejecuta la aplicación como administrador. ${errors.toString()}');
      }
      onProgress(1);
    } finally {
      await dir.delete(recursive: true);
    }
  }
}
