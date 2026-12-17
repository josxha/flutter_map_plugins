import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher_string.dart';

class OsmAttributionWidget extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return SimpleAttributionLayer.singleLink(
      text: 'OpenStreetMap contributors',
      onTap: () => launchUrlString('https://openstreetmap.org/copyright'),
    );
  }
}
