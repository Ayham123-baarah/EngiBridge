// ARCHIVED: former Supabase implementation, retained for migration reference.
// Not part of the active Flutter application.

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class ComponentDetailsScreen extends StatefulWidget {
  final int componentId;

  const ComponentDetailsScreen({
    super.key,
    required this.componentId,
  });

  @override
  State<ComponentDetailsScreen> createState() =>
      _ComponentDetailsScreenState();
}

class _ComponentDetailsScreenState
    extends State<ComponentDetailsScreen> {
  late Future<Map<String, dynamic>?> componentFuture;

  @override
  void initState() {
    super.initState();
    componentFuture = fetchComponent();
  }

  Future<Map<String, dynamic>?> fetchComponent() async {
    return await Supabase.instance.client
        .from('components')
        .select()
        .eq('id', widget.componentId)
        .maybeSingle();
  }

  String getValue(Map<String, dynamic> data, String key) {
    final value = data[key];

    if (value == null || value.toString().trim().isEmpty) {
      return 'Not provided';
    }

    return value.toString();
  }

  String formatSpecificationName(String key) {
    return key
        .split('_')
        .map((word) {
          if (word.isEmpty) return word;

          return word[0].toUpperCase() + word.substring(1);
        })
        .join(' ');
  }

  Future<void> openExternalLink(String url) async {
    final uri = Uri.tryParse(url);

    if (uri == null || uri.scheme != 'https') {
      showMessage('Invalid HTTPS URL');
      return;
    }

    try {
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!opened) {
        showMessage('Could not open the link');
      }
    } catch (error) {
      showMessage('Could not open the link');
    }
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Widget infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 165,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }

  Widget buildDetails(Map<String, dynamic> component) {
    final rawSpecifications = component['specifications'];

    final specifications = rawSpecifications is Map
        ? Map<String, dynamic>.from(rawSpecifications)
        : <String, dynamic>{};

    final datasheetUrl =
        component['datasheet_url']?.toString() ?? '';

    final sourceUrl =
        component['source_url']?.toString() ?? '';

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Icon(
          Icons.memory,
          size: 65,
          color: Colors.blue,
        ),

        const SizedBox(height: 15),

        Text(
          getValue(component, 'name'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 25),

        const Text(
          'Component Information',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 12),

        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                infoRow(
                  'Name',
                  getValue(component, 'name'),
                ),
                infoRow(
                  'Manufacturer',
                  getValue(component, 'manufacturer'),
                ),
                infoRow(
                  'Model Number',
                  getValue(component, 'model_number'),
                ),
                infoRow(
                  'Category',
                  getValue(component, 'category'),
                ),
                infoRow(
                  'Description',
                  getValue(component, 'description'),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 25),

        const Text(
          'Technical Specifications',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 12),

        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: specifications.isEmpty
                ? const Text(
                    'No technical specifications available.',
                  )
                : Column(
                    children: specifications.entries.map((entry) {
                      return infoRow(
                        formatSpecificationName(entry.key),
                        entry.value?.toString() ?? 'N/A',
                      );
                    }).toList(),
                  ),
          ),
        ),

        const SizedBox(height: 25),

        const Text(
          'Documentation',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 12),

        if (datasheetUrl.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => openExternalLink(datasheetUrl),
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Open Datasheet'),
            ),
          ),

        if (sourceUrl.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => openExternalLink(sourceUrl),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Official Source'),
            ),
          ),

        if (datasheetUrl.isEmpty && sourceUrl.isEmpty)
          const Text('No documentation links available.'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: componentFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Failed to load component: ${snapshot.error}',
            ),
          );
        }

        final component = snapshot.data;

        if (component == null) {
          return const Center(
            child: Text('Component not found'),
          );
        }

        return buildDetails(component);
      },
    );
  }
}
