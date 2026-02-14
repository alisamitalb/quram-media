
import 'package:flutter/material.dart';
import 'package:quran_media/Model/Reciter.dart';
import 'package:quran_media/service/AppState.dart';

class ReciterCard extends StatelessWidget {
  final Reciter reciter;
  final ThemeData theme;
  final Function(BuildContext, Moshaf, String,AppState appState) onMoshafTap;

  const ReciterCard({
    Key? key,
    required this.reciter,
    required this.theme,
    required this.onMoshafTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 100,
      height: 100,
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.all(0.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.person, size: 40, color: theme.colorScheme.primary), // أيقونة رمزية
              const SizedBox(height: 5),
              Text(
                reciter.name,
                style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

