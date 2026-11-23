import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'services/usb_service.dart';

void main() => runApp(const USBLadkApp());

class USBLadkApp extends StatelessWidget {
  const USBLadkApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'USBLadk',
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF0A1020),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF19B9FF),
          brightness: Brightness.dark,
          surface: const Color(0xFF131D30),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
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
  final UsbService _usb = UsbService();
  List<UsbDrive> _drives = [];
  UsbDrive? _selected;
  String? _image;
  int? _imageSize;
  bool _busy = false;
  bool _scanning = false;
  double _progress = 0;
  String _message = 'Selecciona una imagen ISO o IMG y conecta una memoria USB.';

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (_busy) return;
    setState(() => _scanning = true);
    try {
      final list = await _usb.drives();
      if (!mounted) return;
      setState(() {
        _drives = list;
        if (_selected == null ||
            !list.any((d) => d.id == _selected!.id && d.size == _selected!.size)) {
          _selected = null;
        } else {
          _selected = list.firstWhere((d) => d.id == _selected!.id);
        }
        _message = list.isEmpty
          ? 'No hay unidades USB compatibles. Conecta una memoria y actualiza.'
          : 'Encontradas ${list.length} unidades USB.';
      });
    } catch (e) {
      if (mounted) setState(() => _message = 'No se pudieron leer las unidades: $e');
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _pick() async {
    if (_busy) return;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['iso', 'img'],
        withData: false,
      );
      if (result == null) return;
      final path = result.files.single.path;
      if (path == null) throw Exception('No se puede abrir este archivo.');
      final file = File(path);
      final size = await file.length();
      if (!mounted) return;
      setState(() {
        _image = path;
        _imageSize = size;
        _progress = 0;
        _message = 'Imagen lista. Selecciona la unidad de destino.';
      });
    } catch (e) {
      if (mounted) setState(() => _message = 'No se pudo abrir la imagen: $e');
    }
  }

  Future<bool> _confirm() async {
    final controller = TextEditingController();
    var accepted = false;
    try {
      return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => StatefulBuilder(builder: (ctx, update) {
          return AlertDialog(
            title: const Text('Última confirmación'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Todos los datos del USB seleccionado se sobrescribirán. No se modifica el sistema operativo de esta computadora.'),
                const SizedBox(height: 12),
                Text(_selected!.displayName, style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                const Text('Escribe BORRAR para confirmar:'),
                const SizedBox(height: 6),
                TextField(
                  controller: controller,
                  autofocus: true,
                  autocorrect: false,
                  onChanged: (v) => update(() => accepted = v == 'BORRAR'),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
              FilledButton(
                onPressed: accepted ? () => Navigator.pop(ctx, true) : null,
                child: const Text('Sobrescribir USB'),
              ),
            ],
          );
        }),
      ) ?? false;
    } finally {
      controller.dispose();
    }
  }

  Future<void> _flash() async {
    final drive = _selected;
    final image = _image;
    if (drive == null || image == null || _imageSize == null || _busy) return;
    if (_imageSize! <= 0 || _imageSize! > drive.size) {
      setState(() => _message = 'La imagen no cabe en la memoria seleccionada.');
      return;
    }
    if (!await _confirm()) return;
    if (!mounted) return;
    setState(() { _busy = true; _progress = 0; _message = 'Escribiendo imagen... no desconectes el USB.'; });
    try {
      await _usb.flash(
        imagePath: image, target: drive,
        onProgress: (v) {
          if (mounted) setState(() => _progress = v);
        },
      );
      if (mounted) {
        setState(() => _message = 'Grabación terminada. Expulsa el USB con seguridad.');
      }
    } catch (e) {
      if (mounted) setState(() => _message = 'Error: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _section(String title, Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: const Color(0xFF131D30),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Colors.white12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        child,
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final filename = _image?.split(Platform.pathSeparator).last;
    final available = _image != null && _selected != null && !_busy &&
        (_imageSize ?? 0) > 0 && _imageSize! <= _selected!.size;
    return Scaffold(
      appBar: AppBar(title: const Text('USBLadk'), centerTitle: false),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 12),
              Center(child: Container(
                height: 88, width: 88,
                decoration: BoxDecoration(
                  color: const Color(0xFF172A44),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Icon(Icons.usb_rounded, size: 58, color: Color(0xFF14B8FF)),
              )),
              const SizedBox(height: 18),
              const Center(child: Text('Prepara tu próximo arranque',
                style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold))),
              const SizedBox(height: 8),
              const Center(child: Text('Graba ISO o IMG en una memoria USB',
                style: TextStyle(color: Colors.white60))),
              const SizedBox(height: 28),
              _section('01  Imagen de origen', Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(filename ?? 'No se ha seleccionado ninguna imagen.',
                    maxLines: 2, overflow: TextOverflow.ellipsis),
                  if (_imageSize != null) ...[
                    const SizedBox(height: 6),
                    Text('${(_imageSize! / 1048576).toStringAsFixed(1)} MB',
                      style: const TextStyle(color: Colors.white60)),
                  ],
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _pick,
                    icon: const Icon(Icons.folder_open),
                    label: const Text('Elegir ISO / IMG'),
                  ),
                ],
              )),
              const SizedBox(height: 14),
              _section('02  Unidad USB de destino', Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    key: ValueKey(_selected?.id),
                    initialValue: _selected?.id,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Memoria USB'),
                    items: _drives.map((d) => DropdownMenuItem(
                      value: d.id, child: Text(d.displayName, overflow: TextOverflow.ellipsis),
                    )).toList(),
                    onChanged: _busy ? null : (id) {
                      setState(() {
                        _selected = id == null ? null
                          : _drives.firstWhere((d) => d.id == id);
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _busy || _scanning ? null : _refresh,
                    icon: const Icon(Icons.refresh),
                    label: Text(_scanning ? 'Buscando...' : 'Buscar dispositivos USB'),
                  ),
                ],
              )),
              const SizedBox(height: 14),
              _section('03  Grabar imagen', Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Atención: este proceso BORRA los datos del USB de destino.',
                    style: TextStyle(color: Color(0xFFFFC68A))),
                  const SizedBox(height: 16),
                  LinearProgressIndicator(value: _progress, minHeight: 7),
                  const SizedBox(height: 8),
                  Text('${(_progress * 100).toStringAsFixed(0)}%'),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: available ? _flash : null,
                    icon: const Icon(Icons.flash_on_rounded),
                    label: Text(_busy ? 'Grabando...' : 'Crear USB booteable'),
                  ),
                ],
              )),
              const SizedBox(height: 14),
              Text(_message, textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 22),
              const Center(child: Text('USBLadk 0.1.0 · Xevrion Dev · Apache 2.0',
                style: TextStyle(color: Colors.white38, fontSize: 12))),
            ],
          ),
        ),
      ),
    );
  }
}
