import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FlagCircle extends StatelessWidget {
  final String assetPath;
  const FlagCircle({super.key, required this.assetPath});

  @override
  Widget build(BuildContext context) {
    final supabase = Supabase.instance.client;

    final url = supabase.storage.from("team_pictures").getPublicUrl(assetPath);
    return Container(
      width: 33,
      height: 33,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        //image: DecorationImage(image: AssetImage(assetPath), fit: BoxFit.cover),
        image: DecorationImage(
          image: NetworkImage(url),
          fit: BoxFit.cover,
        ),
        border: Border.all(color: Colors.black, width: 1),
      ),
    );
  }
}
