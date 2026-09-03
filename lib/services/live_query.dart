import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_service.dart';

/// Port of `useLiveQuery` from `src/lib/store.ts`: run the query once, then
/// re-run it whenever Postgres emits a change on any of the watched tables,
/// with an optional poll as a safety net for missed realtime frames.
class LiveQuery<T> extends StatefulWidget {
  final List<String> tables;
  final Future<T> Function() query;
  final Duration? poll;

  /// Rebuilt on every state change. `data` is null until the first result.
  final Widget Function(BuildContext context, T? data, bool loading, Object? error) builder;

  /// Re-subscribes and re-runs when this changes (the `deps` array).
  final Object? dependency;

  const LiveQuery({
    super.key,
    required this.tables,
    required this.query,
    required this.builder,
    this.poll,
    this.dependency,
  });

  @override
  State<LiveQuery<T>> createState() => _LiveQueryState<T>();
}

class _LiveQueryState<T> extends State<LiveQuery<T>> {
  T? _data;
  bool _loading = true;
  Object? _error;
  RealtimeChannel? _channel;
  Timer? _timer;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(covariant LiveQuery<T> old) {
    super.didUpdateWidget(old);
    if (old.dependency != widget.dependency) {
      _stop();
      setState(() => _loading = true);
      _start();
    }
  }

  void _start() {
    _run();
    _subscribe();
    if (widget.poll != null) {
      _timer = Timer.periodic(widget.poll!, (_) => _run());
    }
  }

  void _subscribe() {
    final name = 'live_${widget.tables.join('_')}_${DateTime.now().microsecondsSinceEpoch}';
    var channel = Api.client.channel(name);
    for (final table in widget.tables) {
      channel = channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        callback: (_) => _run(),
      );
    }
    _channel = channel..subscribe();
  }

  Future<void> _run() async {
    try {
      final result = await widget.query();
      if (_disposed || !mounted) return;
      setState(() {
        _data = result;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (_disposed || !mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    final ch = _channel;
    _channel = null;
    if (ch != null) Api.client.removeChannel(ch);
  }

  @override
  void dispose() {
    _disposed = true;
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _data, _loading, _error);
}

/// Imperative flavour for screens that already own a `State` — same realtime
/// semantics, exposed as a `ChangeNotifier`.
class LiveStore<T> extends ChangeNotifier {
  final List<String> tables;
  final Future<T> Function() query;
  final Duration? poll;

  T? _data;
  bool _loading = true;
  Object? _error;
  RealtimeChannel? _channel;
  Timer? _timer;
  bool _disposed = false;

  T? get data => _data;
  bool get loading => _loading;
  Object? get error => _error;

  LiveStore({required this.tables, required this.query, this.poll}) {
    refresh();
    _subscribe();
    if (poll != null) _timer = Timer.periodic(poll!, (_) => refresh());
  }

  void _subscribe() {
    final name = 'live_${tables.join('_')}_${DateTime.now().microsecondsSinceEpoch}';
    var channel = Api.client.channel(name);
    for (final table in tables) {
      channel = channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        callback: (_) => refresh(),
      );
    }
    _channel = channel..subscribe();
  }

  Future<void> refresh() async {
    try {
      final r = await query();
      if (_disposed) return;
      _data = r;
      _error = null;
    } catch (e) {
      if (_disposed) return;
      _error = e;
    } finally {
      if (!_disposed) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    final ch = _channel;
    _channel = null;
    if (ch != null) Api.client.removeChannel(ch);
    super.dispose();
  }
}
