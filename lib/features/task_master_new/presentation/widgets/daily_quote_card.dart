import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../core/services/quote_service.dart';

/// Kartu kutipan harian yang diperbarui otomatis setiap 1 menit.
class DailyQuoteCard extends StatefulWidget {
  const DailyQuoteCard({super.key});

  @override
  State<DailyQuoteCard> createState() => _DailyQuoteCardState();
}

class _DailyQuoteCardState extends State<DailyQuoteCard> {
  final QuoteService _quoteService = QuoteService();
  final Random _random = Random();

  List<QuoteItem> _quotes = const [];
  QuoteItem? _currentQuote;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _loadAndPickQuote();
    _refreshTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _loadAndPickQuote(),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadAndPickQuote() async {
    final quotes = await _quoteService.getActiveQuotes();
    if (!mounted) return;
    if (quotes.isEmpty) {
      setState(() {
        _quotes = const [];
        _currentQuote = null;
      });
      return;
    }

    QuoteItem nextQuote = quotes[_random.nextInt(quotes.length)];
    if (quotes.length > 1 && nextQuote.text == _currentQuote?.text) {
      final otherQuotes =
          quotes.where((q) => q.text != _currentQuote?.text).toList();
      if (otherQuotes.isNotEmpty) {
        nextQuote = otherQuotes[_random.nextInt(otherQuotes.length)];
      }
    }

    setState(() {
      _quotes = quotes;
      _currentQuote = nextQuote;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_quotes.isEmpty || _currentQuote == null) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.amber.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.format_quote_rounded,
            color: Colors.amber[800],
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: Column(
                key: ValueKey('${_currentQuote!.text}-${_currentQuote!.author}'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _currentQuote!.text,
                    style: TextStyle(
                      fontSize: 13,
                      fontStyle: FontStyle.italic,
                      height: 1.4,
                      color: Colors.grey[800],
                    ),
                  ),
                  if (_currentQuote!.author.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      '— ${_currentQuote!.author.trim()}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.amber[900],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
