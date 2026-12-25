import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../error_log.dart';
import '../theme.dart';

class LogsScreen extends StatelessWidget {
  const LogsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final items = ErrorLog.entries;
    return Scaffold(
      backgroundColor: T.ink,
      appBar: AppBar(
        backgroundColor: T.ink,
        elevation: 0,
        title: const Text('آخر الأخطاء'),
        actions: [
          IconButton(
            icon: const Icon(Icons.copy),
            tooltip: 'انسخ',
            onPressed: items.isEmpty
                ? null
                : () {
                    Clipboard.setData(ClipboardData(text: ErrorLog.asText()));
                    ScaffoldMessenger.of(context)
                        .showSnackBar(const SnackBar(content: Text('اتنسخ')));
                  },
          ),
        ],
      ),
      body: items.isEmpty
          ? Center(
              child: Text('مفيش أخطاء مسجّلة',
                  style: TextStyle(color: Pal.of(context).text, fontSize: 15)))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) => Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Pal.of(context).surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: Pal.of(context).error.withValues(alpha: 0.4)),
                ),
                child: SelectableText(
                  items[i],
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                      fontSize: 13, height: 1.35, color: Pal.of(context).text),
                ),
              ),
            ),
    );
  }
}
