import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/shop_logo_store.dart';

/// Owner and Admin choose the halal logo. It shows in the corner of the QR menu.
class HalalLogoScreen extends StatefulWidget {
  const HalalLogoScreen({super.key, this.store});

  /// Optional, for tests. Defaults to the Supabase-backed store.
  final ShopLogoStore? store;

  @override
  State<HalalLogoScreen> createState() => _HalalLogoScreenState();
}

class _HalalLogoScreenState extends State<HalalLogoScreen> {
  ShopLogoStore get _store => widget.store ?? ShopLogoStore();

  late Future<String?> _url = _store.fetchHalalLogoUrl();
  bool _busy = false;

  Future<void> _choose() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg'],
    );
    if (files.isEmpty) return;
    final file = files.first;
    final bytes =
        file.bytes ??
        (file.path == null ? null : await File(file.path!).readAsBytes());
    if (bytes == null) return;

    setState(() => _busy = true);
    try {
      await _store.uploadHalalLogo(
        bytes: bytes,
        extension: file.extension ?? 'jpg',
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _url = _store.fetchHalalLogoUrl();
      });
      _show('Halal logo saved. The QR menu shows it within a minute.');
    } on StorageException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _show('Could not save the logo: ${e.message}');
    } on PostgrestException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _show('Could not save the logo: ${e.message}');
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      _show('Could not save the logo. Try again.');
    }
  }

  void _show(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Halal logo')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Shown small in the corner of the customer QR menu. Use a PNG or JPEG.',
          ),
          const SizedBox(height: 16),
          FutureBuilder<String?>(
            future: _url,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              final url = snapshot.data;
              if (url == null) {
                return const Center(child: Text('No logo uploaded yet.'));
              }
              return Center(
                child: Image.network(url, height: 120, fit: BoxFit.contain),
              );
            },
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _busy ? null : _choose,
            icon: const Icon(Icons.upload_file),
            label: Text(_busy ? 'Saving…' : 'Choose logo'),
          ),
        ],
      ),
    );
  }
}
