import 'dart:async';
import 'dart:convert';
import 'dart:io' show File, ProcessInfo;
import 'dart:ui' as ui;

import 'package:anta/core/mac_layout.dart';
import 'package:anta/core/qa/qa_bootstrap.dart';
import 'package:anta/core/qa/qa_mode.dart';
import 'package:anta/core/qa/qa_overrides.dart';
import 'package:anta/bloc/app_settings/app_settings_bloc.dart';
import 'package:anta/core/di/injection.dart';
import 'package:anta/database/database.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:alarm/alarm.dart';
import 'package:anta/services/alert_gateway.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:anta/services/auth_service.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/category_service.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/mac_window.dart';
import 'package:anta/services/pairing_gateway.dart';
import 'package:anta/services/pairing_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/services/sync/sync_engine.dart';
import 'package:anta/services/sync/sync_gateway.dart';
import 'package:anta/services/sync_availability.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider/path_provider.dart';

import '../tool/qa/src/agent_protocol.dart';

class QaAgentException implements Exception {
  QaAgentException(this.message, {this.kind = AgentErrorKinds.device});

  final String message;
  final String kind;

  @override
  String toString() => message;
}

class QaAgent {
  QaAgent();

  final TestTextInput _textInput = TestTextInput();
  final List<String> _errors = <String>[];
  final List<ui.FrameTiming> _timings = <ui.FrameTiming>[];
  final DateTime _startedAt = DateTime.now();
  SemanticsHandle? _semantics;
  LiveWidgetController? _controllerCache;
  bool _hooksInstalled = false;
  bool _recordingFrames = false;
  DateTime? _recordingSince;

  static const int _errorLimit = 100;
  static const Duration _settleCap = Duration(milliseconds: agentSettleCapMs);
  static const Duration _frameCap = Duration(milliseconds: 400);

  /// How long a settle keeps going past [_settleCap] while [screenMoving];
  /// a menu's reverse transition and a pager's page turn are 300 ms, a
  /// page route's longer.
  static const Duration _movingSettleCap = Duration(milliseconds: 800);

  /// `showOnScreen` jumps, but a scrollable that animates its offset runs
  /// about 300 ms and a fling it interrupts settles later still.
  static const Duration _revealSettleCap = Duration(milliseconds: 1500);

  static const Map<String, LogicalKeyboardKey> _logicalKeys = {
    'enter': LogicalKeyboardKey.enter,
    'tab': LogicalKeyboardKey.tab,
    'escape': LogicalKeyboardKey.escape,
    'backspace': LogicalKeyboardKey.backspace,
    'arrowUp': LogicalKeyboardKey.arrowUp,
    'arrowDown': LogicalKeyboardKey.arrowDown,
    'arrowLeft': LogicalKeyboardKey.arrowLeft,
    'arrowRight': LogicalKeyboardKey.arrowRight,
    'pageUp': LogicalKeyboardKey.pageUp,
    'pageDown': LogicalKeyboardKey.pageDown,
    'space': LogicalKeyboardKey.space,
  };

  void install() {
    _textInput.register();
    SchedulerBinding.instance.addTimingsCallback(_onFrameTimings);
    WidgetsBinding.instance.addPostFrameCallback((_) => _installErrorHooks());
  }

  void _onFrameTimings(List<ui.FrameTiming> timings) {
    if (!_recordingFrames) return;
    _timings.addAll(timings);
    if (_timings.length > 20000) {
      _timings.removeRange(0, _timings.length - 20000);
    }
  }

  LiveWidgetController get _controller =>
      _controllerCache ??= LiveWidgetController(WidgetsBinding.instance);

  Future<String> handle(String? message) async {
    final Map<String, dynamic> request;
    try {
      final decoded = message == null || message.isEmpty
          ? const <String, dynamic>{}
          : jsonDecode(message);
      if (decoded is! Map<String, dynamic>) {
        return _fail('a request must be a JSON object', AgentErrorKinds.usage);
      }
      request = decoded;
    } on FormatException catch (e) {
      return _fail('bad request JSON: ${e.message}', AgentErrorKinds.usage);
    }
    final op = request[AgentKeys.op] as String? ?? '';
    try {
      final result = await _dispatch(op, request);
      return jsonEncode(<String, Object?>{AgentKeys.ok: true, ...result});
    } on QaAgentException catch (e) {
      return _fail(e.message, e.kind);
    } catch (e, stack) {
      return _fail('$op failed: $e', AgentErrorKinds.device, stack: '$stack');
    }
  }

  String _fail(String message, String kind, {String? stack}) => jsonEncode({
    AgentKeys.ok: false,
    AgentKeys.error: message,
    AgentKeys.errorKind: kind,
    AgentKeys.stack: ?stack,
  });

  Future<Map<String, Object?>> _dispatch(
    String op,
    Map<String, dynamic> request,
  ) async {
    switch (op) {
      case AgentOps.info:
        return _info();
      case AgentOps.dump:
        return _dump();
      case AgentOps.tap:
        return _tap(_point(request));
      case AgentOps.longPress:
        return _longPress(_point(request), _int(request, AgentKeys.ms, 800));
      case AgentOps.swipe:
        return _swipe(
          _point(request),
          _point(request, xKey: AgentKeys.x2, yKey: AgentKeys.y2),
          _int(request, AgentKeys.ms, 300),
        );
      case AgentOps.type:
        return _type(
          _string(request, AgentKeys.text),
          replace: request[AgentKeys.replace] == true,
        );
      case AgentOps.key:
        return _key(_string(request, AgentKeys.name));
      case AgentOps.action:
        return _action(_string(request, AgentKeys.name));
      case AgentOps.screenshot:
        return _screenshot();
      case AgentOps.errors:
        return _errorsOp(clear: request[AgentKeys.clear] == true);
      case AgentOps.settle:
        await _settle(
          max: Duration(milliseconds: _int(request, AgentKeys.ms, 500)),
        );
        return const {};
      case AgentOps.drag:
        return _drag(
          _point(request),
          _point(request, xKey: AgentKeys.x2, yKey: AgentKeys.y2),
          holdMs: _int(request, AgentKeys.holdMs, 600),
          moveMs: _int(request, AgentKeys.ms, 400),
        );
      case AgentOps.perf:
        return _perf(_string(request, AgentKeys.action));
      case AgentOps.set:
        return _set(request);
      case AgentOps.share:
        return _share(
          kind: _string(request, AgentKeys.kind),
          name: _string(request, AgentKeys.name),
          on: request[AgentKeys.on] != false,
        );
      case AgentOps.moveEvent:
        return _moveEvent(
          title: _string(request, AgentKeys.name),
          minutes: _int(request, AgentKeys.minutes, 0),
        );
      case AgentOps.drain:
        return _drain();
      case AgentOps.window:
        return _window(request);
      case AgentOps.click:
        return _click(
          _point(request),
          secondary: request[AgentKeys.secondary] == true,
          count: _int(request, AgentKeys.count, 1),
          modifiers: _modifiers(request),
        );
      case AgentOps.hover:
        return _hover(_point(request));
      case AgentOps.wheel:
        return _wheel(
          _point(request),
          Offset(
            _int(request, AgentKeys.dx, 0).toDouble(),
            _int(request, AgentKeys.dy, 0).toDouble(),
          ),
        );
      case AgentOps.markers:
        return _markers(
          reset: request[AgentKeys.reset] == true,
          seed: request.containsKey(AgentKeys.seed)
              ? _string(request, AgentKeys.seed)
              : null,
        );
      case AgentOps.reveal:
        return _reveal(_int(request, AgentNodeKeys.semanticsId, -1));
      case AgentOps.platformAlerts:
        return _platformAlerts(
          cancel: request[AgentKeys.clear] == true,
          native: request[AgentKeys.native] == true,
        );
    }
    throw QaAgentException('unknown op "$op"', kind: AgentErrorKinds.usage);
  }

  Offset _point(
    Map<String, dynamic> request, {
    String xKey = AgentKeys.x,
    String yKey = AgentKeys.y,
  }) {
    final x = request[xKey];
    final y = request[yKey];
    if (x is! num || y is! num) {
      throw QaAgentException(
        'a point needs numeric $xKey and $yKey',
        kind: AgentErrorKinds.usage,
      );
    }
    final dpr = _flutterView.devicePixelRatio;
    return Offset(x / dpr, y / dpr);
  }

  int _int(Map<String, dynamic> request, String key, int fallback) {
    final value = request[key];
    return value is num ? value.toInt() : fallback;
  }

  String _string(Map<String, dynamic> request, String key) {
    final value = request[key];
    if (value is! String) {
      throw QaAgentException(
        '$key must be a string',
        kind: AgentErrorKinds.usage,
      );
    }
    return value;
  }

  ui.FlutterView get _flutterView {
    final views = RendererBinding.instance.renderViews;
    if (views.isNotEmpty) return views.first.flutterView;
    final implicit = WidgetsBinding.instance.platformDispatcher.implicitView;
    if (implicit == null) throw QaAgentException('the app has no view yet');
    return implicit;
  }

  RenderView get _renderView {
    final views = RendererBinding.instance.renderViews;
    if (views.isEmpty) throw QaAgentException('the app has no view yet');
    return views.first;
  }

  Future<Map<String, Object?>> _info() async {
    final view = _flutterView;
    final size = view.physicalSize;
    final dpr = view.devicePixelRatio;
    String? documents;
    try {
      documents = (await getApplicationDocumentsDirectory()).path;
    } catch (_) {
      documents = null;
    }
    return {
      AgentKeys.agentVersion: agentProtocolVersion,
      AgentKeys.platform: defaultTargetPlatform.name,
      AgentKeys.dpr: dpr,
      AgentKeys.width: size.width.round(),
      AgentKeys.height: size.height.round(),
      AgentKeys.logicalWidth: size.width / dpr,
      AgentKeys.logicalHeight: size.height / dpr,
      AgentKeys.lifecycle: WidgetsBinding.instance.lifecycleState?.name,
      AgentKeys.semantics: SemanticsBinding.instance.semanticsEnabled,
      AgentKeys.textClient: _textInput.hasAnyClients,
      AgentKeys.documentsPath: documents,
      AgentKeys.qaMode: QaMode.enabled,
      AgentKeys.database: QaMode.databaseName,
      AgentKeys.qaLog: List<String>.of(QaBootstrap.log),
      AgentKeys.qaOutcomes: QaBootstrap.entries.map((e) => e.toJson()).toList(),
      AgentKeys.uptimeMs: DateTime.now().difference(_startedAt).inMilliseconds,
      AgentKeys.rss: ProcessInfo.currentRss,
      AgentKeys.recording: _recordingFrames,
      AgentKeys.firstFrame: WidgetsBinding.instance.firstFrameRasterized,
      AgentKeys.cloud: SyncAvailability.isSupported,
      AgentKeys.macLayout: MacLayout.active,
      AgentKeys.textScale: QaOverrides.textScale.value,
    };
  }

  /// Leaves the markers `QaBootstrap` reads at the next launch, in the
  /// directory it reads them from, unless [markersRefusal].
  Future<Map<String, Object?>> _markers({
    required bool reset,
    required String? seed,
  }) async {
    final refusal = markersRefusal(
      qaBuild: QaMode.enabled,
      databaseName: QaMode.databaseName,
    );
    if (refusal != null) {
      throw QaAgentException(refusal, kind: AgentErrorKinds.usage);
    }
    final documents = (await getApplicationDocumentsDirectory()).path;
    return leaveMarkerFiles(documents, reset: reset, seed: seed);
  }

  static bool get _onMac => defaultTargetPlatform == TargetPlatform.macOS;

  void _requireMac(String what) {
    if (_onMac) return;
    throw QaAgentException(
      'only the Mac app has $what',
      kind: AgentErrorKinds.usage,
    );
  }

  /// The native window's probe ([AgentOps.window]), over the app's own channel:
  /// its handler lives in the runner and is compiled into debug builds alone.
  Future<Map<String, Object?>> _window(Map<String, dynamic> request) async {
    _requireMac('a window to probe');
    const channel = MethodChannel(MacWindow.channelName);
    final point =
        request.containsKey(AgentKeys.x) || request.containsKey(AgentKeys.y)
        ? _point(request)
        : null;
    final at = {
      if (point != null) ...{'x': point.dx, 'y': point.dy},
    };
    final action = request[AgentKeys.action];
    List<Object?>? menu;
    switch (action) {
      case null:
        break;
      case AgentWindowActions.click when point != null:
        await _probe(channel, 'probeClick', {
          ...at,
          'count': _int(request, AgentKeys.count, 1),
          'modifiers': _modifiers(request),
        });
      case AgentWindowActions.key:
        final modifiers = request.containsKey(AgentKeys.modifiers)
            ? _modifiers(request)
            : [
                'metaLeft',
                if (request[AgentKeys.control] == true) 'controlLeft',
              ];
        final key = agentWindowKey(
          _string(request, AgentKeys.name),
          refuse: (message) =>
              throw QaAgentException(message, kind: AgentErrorKinds.usage),
        );
        await _onNativeTextInput(
          () => _probe(channel, 'probeKey', {
            'key': key,
            'modifiers': modifiers,
            'seconds': _int(request, AgentKeys.holdMs, 0) / 1000,
          }),
        );
        await _settle();
      case AgentWindowActions.size:
        // The probe refuses one that is missing.
        await _probe(channel, 'probeSize', {
          for (final side in [AgentKeys.width, AgentKeys.height])
            if (request[side] case final num points) side: points.toDouble(),
        });
        await _untilLaidOut(channel);
      case AgentWindowActions.close:
        await channel.invokeMethod<void>('probeClose');
        await _untilHidden(channel);
      case AgentWindowActions.show:
        await MacWindow.instance.show();
        await _untilDrawing();
      case AgentWindowActions.cancelPanel:
        await channel.invokeMethod<int>('probeCancelPanel');
      case AgentWindowActions.menu:
        menu = await channel.invokeListMethod<Object?>('probeMenu');
      case AgentWindowActions.choose:
        await _probe(channel, 'probeChoose', {
          'menu': _string(request, AgentKeys.menu),
          'item': _string(request, AgentKeys.name),
        });
        await _settle();
      default:
        throw QaAgentException(
          'action must be one of ${AgentWindowActions.all.join(', ')}, a click '
          'with ${AgentKeys.x} and ${AgentKeys.y}',
          kind: AgentErrorKinds.usage,
        );
    }
    return {
      ...?await channel.invokeMapMethod<String, Object?>('probe', at),
      AgentKeys.menu: ?menu,
    };
  }

  /// One of the probe's actions. What it refuses keeps its own words and the
  /// kind it gave them, which is the error's code.
  Future<void> _probe(
    MethodChannel channel,
    String action,
    Map<String, Object?> arguments,
  ) async {
    try {
      await channel.invokeMethod<void>(action, arguments);
    } on PlatformException catch (e) {
      throw QaAgentException('window: ${e.message}', kind: e.code);
    }
  }

  /// Waits for a close to hide the window; one that a sheet of the system's
  /// blocks never does, and must not read as done.
  Future<void> _untilHidden(MethodChannel channel) async {
    const patience = Duration(milliseconds: agentWindowHideMs);
    final deadline = DateTime.now().add(patience);
    while (true) {
      final window = await channel.invokeMapMethod<String, Object?>('probe');
      if (window?['visible'] == false) return;
      if (!DateTime.now().isBefore(deadline)) {
        throw QaAgentException(
          'the window is still there ${patience.inSeconds} s after its close',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }

  static const Duration _windowPatience = Duration(seconds: 3);

  /// Waits for Flutter to have the size AppKit gave the window: the new
  /// metrics reach it a moment later, and the next dump would still be of the
  /// old layout. One that never comes is left to the next step to show.
  Future<void> _untilLaidOut(MethodChannel channel) async {
    final window = await channel.invokeMapMethod<String, Object?>('probe');
    final content = (window?['content'] as List).cast<double>();
    final deadline = DateTime.now().add(_windowPatience);
    bool arrived() {
      final view = _flutterView;
      final size = view.physicalSize / view.devicePixelRatio;
      return (size.width - content[0]).abs() < 1 &&
          (size.height - content[1]).abs() < 1;
    }

    while (!arrived() && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    await _settle();
  }

  /// Waits for a window just shown to draw again: until the system has said it
  /// is no longer covered no frame comes, and a dump would be the old one.
  Future<void> _untilDrawing() async {
    final deadline = DateTime.now().add(_windowPatience);
    while (!SchedulerBinding.instance.framesEnabled &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    await _settle();
  }

  /// Gives the focused field to the platform's own text input while [press]
  /// runs, then takes it back.
  ///
  /// The agent types through [TestTextInput], which stands in front of the
  /// platform's: AppKit does not know that a field has focus, and would hand
  /// an Escape or a Return on without the detour through text input that a
  /// person's takes (its `cancelOperation:` among it).
  Future<void> _onNativeTextInput(Future<void> Function() press) async {
    if (!_textInput.hasAnyClients) return press();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final channel = SystemChannels.textInput;
    Future<void> tell(String method, [Object? arguments]) async {
      await messenger.delegate.send(
        channel.name,
        channel.codec.encodeMethodCall(MethodCall(method, arguments)),
      );
    }

    final client =
        (_textInput.log
                    .lastWhere((call) => call.method == 'TextInput.setClient')
                    .arguments
                as List)
            .first;
    await tell('TextInput.setClient', [client, _textInput.setClientArgs]);
    final state = _textInput.editingState;
    if (state != null) await tell('TextInput.setEditingState', state);
    await tell('TextInput.show');
    // What the app says to the text input meanwhile, both sides must hear: a
    // field that closes on the key has let go of both.
    messenger.allMessagesHandler = (name, handler, message) {
      if (handler == null) return messenger.delegate.send(name, message);
      if (name == channel.name) messenger.delegate.send(name, message);
      return handler(message);
    };
    try {
      await press();
    } finally {
      messenger.allMessagesHandler = null;
      if (_textInput.hasAnyClients) {
        await tell('TextInput.hide');
        await tell('TextInput.clearClient');
        _adoptFieldValue();
      }
    }
  }

  /// Reads the focused field's own value back: a key the platform typed went
  /// past [_textInput], whose stale state the next `type` would build on. An
  /// editor that is no `EditableText` publishes its value by itself.
  void _adoptFieldValue() {
    final context = FocusManager.instance.primaryFocus?.context;
    final field = context?.findAncestorStateOfType<EditableTextState>();
    if (field == null) return;
    _textInput.editingState = field.textEditingValue.toJSON();
  }

  /// Run-time overrides for the accessibility matrix. Each key is optional
  /// and applied only when present: `textScale` (a number, or null for the
  /// platform's), `locale` (`de`, or `system`/null for the device's), and
  /// `themeMode` (`light` / `dark` / `system`). Locale and theme go through
  /// the app's own settings bloc, so they persist like a tap in Settings
  /// would; the text scale is QA-only and lives in [QaOverrides]. `account`
  /// (`<sub>:<email>`, or null for the build's) is who the next emulator
  /// sign-in is ([QaIdentity]).
  Future<Map<String, Object?>> _set(Map<String, dynamic> request) async {
    if (request.containsKey(AgentKeys.account)) {
      final raw = request[AgentKeys.account];
      if (raw != null && (raw is! String || raw.indexOf(':') <= 0)) {
        throw QaAgentException(
          'account must be <sub>:<email> or null',
          kind: AgentErrorKinds.usage,
        );
      }
      QaIdentity.override = raw as String?;
    }
    if (request.containsKey(AgentKeys.textScale)) {
      final raw = request[AgentKeys.textScale];
      if (raw != null && raw is! num) {
        throw QaAgentException(
          'textScale must be a number or null',
          kind: AgentErrorKinds.usage,
        );
      }
      QaOverrides.textScale.value = (raw as num?)?.toDouble();
    }
    final wantsLocale = request.containsKey(AgentKeys.locale);
    final wantsTheme = request.containsKey(AgentKeys.themeMode);
    AppSettingsBloc? bloc;
    if (wantsLocale || wantsTheme) {
      final context = AppNavigator.navigatorKey.currentContext;
      if (context == null) {
        throw QaAgentException(
          'the app has no navigator yet (still starting?)',
        );
      }
      bloc = context.read<AppSettingsBloc>();
    }
    if (wantsLocale) {
      final raw = request[AgentKeys.locale];
      final code = raw is String && raw.isNotEmpty && raw != 'system'
          ? raw
          : null;
      bloc!.add(ChangeLocale(code));
    }
    if (wantsTheme) {
      final raw = '${request[AgentKeys.themeMode] ?? 'system'}';
      final mode = ThemeMode.values.where((m) => m.name == raw).firstOrNull;
      if (mode == null) {
        throw QaAgentException(
          'themeMode must be light, dark or system',
          kind: AgentErrorKinds.usage,
        );
      }
      bloc!.add(ChangeThemeMode(mode));
    }
    await _settle();
    final state = bloc?.state;
    return {
      AgentKeys.textScale: QaOverrides.textScale.value,
      AgentKeys.locale: state?.localeCode ?? 'system',
      AgentKeys.themeMode: state?.themeMode.name,
      AgentKeys.account: QaIdentity.account,
    };
  }

  /// What the platform holds for the app, through the alert tier's own
  /// list ([AlertGateway.pendingEntries]), payload by payload; with
  /// [cancel], each entry is cancelled after it is read. The agent runs
  /// only in a QA driver build on a QA guest, so every entry here is a QA
  /// run's — unlike the reset's quiet, which shares an install with the
  /// owner's databases and keeps to its own.
  ///
  /// With [native], the plugins are emptied at their own level after it:
  /// the alarm fork's stop-all, whose native side stops everything its
  /// native store holds, and the notifications plugin's cancel-all — what
  /// clears an entry a QA reset orphaned (2026-11-14: a reminder and an
  /// alarm re-armed at every launch on the share pass's partner, which the
  /// alert tier's own list no longer named).
  Future<Map<String, Object?>> _platformAlerts({
    required bool cancel,
    required bool native,
  }) async {
    final gateway = getIt<AlertGateway>();
    final entries = await gateway.pendingEntries();
    final listed = [
      for (final entry in entries)
        {
          'osId': entry.osId,
          'database': entry.payload.database,
          'eventId': entry.payload.eventId,
          'alertId': entry.payload.alertId,
          'title': entry.payload.title,
          'mode': entry.payload.mode.name,
          'fireAtMs': entry.payload.fireAtMs,
        },
    ];
    if (cancel) {
      for (final entry in entries) {
        await gateway.cancel(entry.osId);
      }
    }
    if (native) {
      await Alarm.stopAll();
      await FlutterLocalNotificationsPlugin().cancelAll();
    }
    return {
      'entries': listed,
      'cancelled': cancel ? entries.length : 0,
      'native': native,
    };
  }

  /// Moves the start of this account's event titled [title] by [minutes]
  /// within its day, through `CalendarEventService.upsert` — the write the
  /// event editor's Save makes, stamped and queued like it. A device pass
  /// uses it for the one edit that matters to the other account's alerts:
  /// the event's time. The event is one of the person's own, timed, the
  /// only one of its title, and stays inside its day.
  Future<Map<String, Object?>> _moveEvent({
    required String title,
    required int minutes,
  }) async {
    Never refuse(String message) =>
        throw QaAgentException(message, kind: AgentErrorKinds.target);
    final service = await CalendarEventService.getInstance();
    final matches = [
      for (final event in service.events)
        if (event.title == title && !event.fromPartner) event,
    ];
    if (matches.length != 1) {
      refuse('${matches.length} events of this account are titled "$title"');
    }
    final event = matches.single;
    final time = event.time;
    if (time == null) refuse('"$title" is an all-day event');
    final start = time.startMinute + minutes;
    if (start < EventTime.minStartMinute || start >= EventTime.minutesPerDay) {
      refuse('"$title" would leave its day (start minute $start)');
    }
    await service.upsert(
      event.copyWith(
        time: EventTime(
          startMinute: start,
          durationMinutes: time.durationMinutes,
        ),
      ),
    );
    return {AgentKeys.rowId: event.id, AgentKeys.minutes: start};
  }

  /// The engine's drain-only run, asked for now — `SyncEngine.pushNow`,
  /// which a share switch calls and every cadence lets through — and its
  /// report. The run's own outcome (a skip, a failure) is answered, never
  /// thrown: the verb judges it, so a flow reads what happened.
  ///
  /// The engine exists only where `injection.dart` starts it — the
  /// cloud-define build, with a gateway and an available sign-in — so any
  /// other build answers a usage error that says which build it needs.
  Future<Map<String, Object?>> _drain() async {
    if (!getIt.isRegistered<SyncGateway>() ||
        !getIt<AuthService>().isAvailable) {
      throw QaAgentException(
        'drain needs the cloud-define QA build (--define ANTA_QA_CLOUD=true '
        'and the emulator suite): this build has no sync engine',
        kind: AgentErrorKinds.usage,
      );
    }
    final report = await (await SyncEngine.getInstance()).pushNow();
    return {
      AgentKeys.pushedRows: report.pushedRows,
      AgentKeys.pulledRows: report.pulledRows,
      AgentKeys.pushAttempts: report.pushAttempts,
      AgentKeys.failure: report.failure?.name,
      AgentKeys.skipped: report.skipped?.name,
    };
  }

  /// Shares the event titled [name], or the folder or the calendar category
  /// named so, with this account's partner — or makes it private again when
  /// [on] is false — through the call a share switch will make
  /// (`CalendarEventService.setShared`, `FolderStorageService
  /// .setFolderShared`, `CategoryService.setShared`): no surface has that
  /// switch yet
  /// (`docs/cloud-sharing-foundations.md` §9, F4), and a device pass has to
  /// prove what stands under it.
  ///
  /// The row is one of the person's own, live, and the only one of its
  /// name; sharing needs the account to be in a pair. Anything else is a
  /// target failure that says which, so a flow never goes on over a share
  /// that was not set.
  Future<Map<String, Object?>> _share({
    required String kind,
    required String name,
    required bool on,
  }) async {
    Never refuse(String message) =>
        throw QaAgentException(message, kind: AgentErrorKinds.target);
    if (!AgentShareKinds.all.contains(kind)) {
      throw QaAgentException(
        'share takes ${AgentShareKinds.all.join(' or ')} (got "$kind")',
        kind: AgentErrorKinds.usage,
      );
    }
    String? pairId;
    if (on) {
      final pairing = await PairingService.getInstance(
        getIt<AuthService>(),
        getIt<PairingGateway>(),
      );
      pairId = pairing.status.pairId;
      if (pairId == null) {
        refuse('this account is in no pair: pair the two guests first');
      }
    }
    final db = await AppDatabase.getInstance();
    final shared = await db.sharedRowDao.owner();
    final String id;
    final bool written;
    if (kind == AgentShareKinds.event) {
      final matches = [
        for (final event in await db.calendarEventDao.getAll())
          if (event.title == name &&
              !event.isDeleted &&
              (shared == null || event.ownerId != shared))
            event.id,
      ];
      if (matches.length != 1) {
        refuse('${matches.length} events of this account are titled "$name"');
      }
      id = matches.single;
      written = await (await CalendarEventService.getInstance()).setShared(
        id,
        pairId,
      );
    } else if (kind == AgentShareKinds.category) {
      final context = AppNavigator.navigatorKey.currentContext;
      if (context == null || !context.mounted) {
        throw QaAgentException(
          'the app has no navigator yet (still starting?)',
        );
      }
      final l10n = AppLocalizations.of(context)!;
      final categories = await CategoryService.getInstance();
      // The service's own list never holds a partner's category, and the
      // label is the one the calendar shows: a built-in's follows the locale.
      final matches = [
        for (final category in categories.categories)
          if (CalendarCategories.labelOf(category, l10n) == name) category.id,
      ];
      if (matches.length != 1) {
        refuse(
          '${matches.length} categories of this account are named "$name"',
        );
      }
      id = matches.single;
      written = await categories.setShared(id, pairId);
    } else {
      final matches = [
        for (final folder in await db.folderDao.getAllFolders())
          if (folder.name == name &&
              (shared == null || folder.ownerId != shared))
            folder.id,
      ];
      if (matches.length != 1) {
        refuse('${matches.length} folders of this account are named "$name"');
      }
      id = matches.single;
      written = await getIt<FolderStorageService>().setFolderShared(id, pairId);
    }
    if (!written) {
      // Not an error to make private what already is, or to share again
      // what is shared: the flow asked for a state, and it holds.
      debugPrint('[qa] share: "$name" already ${on ? 'shared' : 'private'}');
    }
    return {AgentKeys.rowId: id, AgentKeys.pair: pairId};
  }

  Future<void> _awaitView() async {
    final deadline = DateTime.now().add(const Duration(seconds: 8));
    while (RendererBinding.instance.renderViews.isEmpty ||
        !WidgetsBinding.instance.firstFrameRasterized) {
      if (!DateTime.now().isBefore(deadline)) {
        throw QaAgentException(
          'the app has not drawn its first frame yet (still starting?)',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }

  Future<Map<String, Object?>> _dump() async {
    await _awaitView();
    _semantics ??= SemanticsBinding.instance.ensureSemantics();
    await _pumpOnce();
    final view = _renderView;
    var root = view.owner?.semanticsOwner?.rootSemanticsNode;
    if (root == null) {
      await _settle();
      root = view.owner?.semanticsOwner?.rootSemanticsNode;
    }
    if (root == null) {
      throw QaAgentException(
        'no semantics tree yet (semantics enabled: '
        '${SemanticsBinding.instance.semanticsEnabled})',
      );
    }
    final flutterView = view.flutterView;
    final size = flutterView.physicalSize;
    final screen = Rect.fromLTWH(0, 0, size.width, size.height);
    final nodes = <Map<String, Object?>>[];
    var counter = 0;

    void visit(
      SemanticsNode node,
      Matrix4 parentTransform,
      int parentIndex,
      int depth,
    ) {
      final transform = parentTransform.clone();
      final own = node.transform;
      if (own != null) transform.multiply(own);
      var myIndex = parentIndex;
      var childDepth = depth;
      if (!node.isInvisible) {
        final data = node.getSemanticsData();
        final global = parentIndex == -1
            ? screen
            : MatrixUtils.transformRect(transform, node.rect);
        final clipped = global.intersect(screen);
        final offscreen =
            clipped.isEmpty || clipped.width <= 0 || clipped.height <= 0;
        final shown = offscreen ? global : clipped;
        myIndex = counter++;
        childDepth = depth + 1;
        nodes.add({
          AgentNodeKeys.index: myIndex,
          AgentNodeKeys.semanticsId: node.id,
          AgentNodeKeys.parent: parentIndex,
          AgentNodeKeys.depth: depth,
          AgentNodeKeys.label: data.label,
          AgentNodeKeys.value: data.value,
          AgentNodeKeys.hint: data.hint,
          AgentNodeKeys.tooltip: data.tooltip,
          AgentNodeKeys.identifier: data.identifier,
          AgentNodeKeys.rect: [
            shown.left.round(),
            shown.top.round(),
            shown.right.round(),
            shown.bottom.round(),
          ],
          AgentNodeKeys.flags: _flagsOf(data, offscreen: offscreen),
        });
      }
      if (node.mergeAllDescendantsIntoThisNode) return;
      for (final child in node.debugListChildrenInOrder(
        DebugSemanticsDumpOrder.traversalOrder,
      )) {
        if (child.isMergedIntoParent) continue;
        visit(child, transform, myIndex, childDepth);
      }
    }

    visit(root, Matrix4.identity(), -1, 0);
    return {
      AgentKeys.dpr: flutterView.devicePixelRatio,
      AgentKeys.width: size.width.round(),
      AgentKeys.height: size.height.round(),
      AgentKeys.nodes: nodes,
    };
  }

  static List<String> _flagsOf(SemanticsData data, {required bool offscreen}) {
    final f = data.flagsCollection;
    final scrolls =
        f.hasImplicitScrolling ||
        data.hasAction(SemanticsAction.scrollUp) ||
        data.hasAction(SemanticsAction.scrollDown) ||
        data.hasAction(SemanticsAction.scrollLeft) ||
        data.hasAction(SemanticsAction.scrollRight);
    return [
      if (data.hasAction(SemanticsAction.tap)) AgentFlags.click,
      if (data.hasAction(SemanticsAction.longPress)) AgentFlags.long,
      if (scrolls) AgentFlags.scroll,
      if (f.isFocused == ui.Tristate.isTrue) AgentFlags.focused,
      if (f.isEnabled == ui.Tristate.isFalse) AgentFlags.disabled,
      if (f.isChecked != ui.CheckedState.none ||
          f.isToggled != ui.Tristate.none)
        AgentFlags.checkable,
      if (f.isChecked == ui.CheckedState.isTrue ||
          f.isToggled == ui.Tristate.isTrue)
        AgentFlags.checked,
      if (f.isToggled != ui.Tristate.none) AgentFlags.toggle,
      if (f.isSelected == ui.Tristate.isTrue) AgentFlags.selected,
      // Kept apart: a hidden row is on the page, a node outside the
      // screen may be a route still sliding in, and the tool's presence
      // rule counts only the first.
      if (f.isHidden) AgentFlags.hidden,
      if (offscreen) AgentFlags.offscreen,
      if (f.isButton) AgentFlags.button,
      if (f.isTextField) AgentFlags.textField,
      if (f.isHeader) AgentFlags.header,
      if (f.isImage) AgentFlags.image,
      if (f.isLink) AgentFlags.link,
      if (f.isSlider) AgentFlags.slider,
      if (f.isReadOnly) AgentFlags.readOnly,
      if (f.isMultiline) AgentFlags.multiline,
      if (f.isObscured) AgentFlags.obscured,
      if (f.scopesRoute) AgentFlags.route,
    ];
  }

  /// Asks the node to show itself the way TalkBack does: every scrollable
  /// above it scrolls just far enough, which also reaches a row inside a
  /// sheet's own scroll view that a screen-sized swipe would overshoot.
  Future<Map<String, Object?>> _reveal(int id) async {
    await _awaitView();
    final owner = _renderView.owner?.semanticsOwner;
    final root = owner?.rootSemanticsNode;
    if (owner == null || root == null || !_hasSemanticsNode(root, id)) {
      throw QaAgentException(
        'no semantics node n=$id (the screen changed since the dump?)',
        kind: AgentErrorKinds.target,
      );
    }
    owner.performAction(id, SemanticsAction.showOnScreen);
    await _settle(max: _revealSettleCap);
    return const {};
  }

  static bool _hasSemanticsNode(SemanticsNode node, int id) {
    if (node.id == id) return true;
    var found = false;
    node.visitChildren((child) {
      found = _hasSemanticsNode(child, id);
      return !found;
    });
    return found;
  }

  Future<Map<String, Object?>> _tap(Offset at) async {
    if (_onMac) await _mouseTo(at);
    await _controller.tapAt(at, kind: _pressKind);
    await _settle();
    return const {};
  }

  /// What presses on this platform: with a finger's kind the Mac app would
  /// scroll where a mouse drags, and never see a pointer arrive.
  static PointerDeviceKind get _pressKind =>
      _onMac ? PointerDeviceKind.mouse : PointerDeviceKind.touch;

  /// The mouse, which stays where the last op left it, as a real one does.
  TestPointer? _mouse;

  Future<TestPointer> _mouseTo(Offset at) async {
    var mouse = _mouse;
    if (mouse == null) {
      mouse = _mouse = TestPointer(0, PointerDeviceKind.mouse);
      await _controller.sendEventToBinding(mouse.addPointer(location: at));
    }
    await _controller.sendEventToBinding(mouse.hover(at));
    return mouse;
  }

  Future<Map<String, Object?>> _hover(Offset at) async {
    _requireMac('a pointer to hover with');
    await _mouseTo(at);
    await _settle();
    return const {};
  }

  Future<Map<String, Object?>> _wheel(Offset at, Offset by) async {
    _requireMac('a wheel');
    final mouse = await _mouseTo(at);
    await _controller.sendEventToBinding(mouse.scroll(by));
    await _settle();
    return const {};
  }

  /// Between the clicks of a double click: past the framework's shortest
  /// (40 ms, or it takes the second for a bounce) and well under its longest.
  static const Duration _betweenClicks = Duration(milliseconds: 80);

  Future<Map<String, Object?>> _click(
    Offset at, {
    required bool secondary,
    required int count,
    required List<String> modifiers,
  }) async {
    _requireMac('a mouse to click with');
    await _mouseTo(at);
    final held = [for (final modifier in modifiers) _modifierKeys[modifier]!];
    await _holding(held, () async {
      for (var i = 0; i < count.clamp(1, 3); i++) {
        if (i > 0) await Future<void>.delayed(_betweenClicks);
        await _controller.tapAt(
          at,
          kind: PointerDeviceKind.mouse,
          buttons: secondary ? kSecondaryButton : kPrimaryButton,
        );
      }
    });
    await _settle();
    return const {};
  }

  /// Runs [act] with [keys] held. However it ends, a press of one of them
  /// included, none is left down: it would modify every later click and key
  /// of the process.
  Future<T> _holding<T>(
    List<LogicalKeyboardKey> keys,
    Future<T> Function() act,
  ) async {
    try {
      for (final key in keys) {
        await simulateKeyDownEvent(key);
      }
      return await act();
    } finally {
      for (final key in keys.reversed) {
        if (HardwareKeyboard.instance.isLogicalKeyPressed(key)) {
          await simulateKeyUpEvent(key);
        }
      }
    }
  }

  /// The request's modifiers by the names of [_modifierKeys].
  List<String> _modifiers(Map<String, dynamic> request) => [
    for (final raw in request[AgentKeys.modifiers] as List? ?? const [])
      agentModifierKeys['$raw'.toLowerCase()] ??
          (throw QaAgentException(
            '"$raw" is not a modifier; use '
            '${agentModifierKeys.keys.join(', ')}',
            kind: AgentErrorKinds.usage,
          )),
  ];

  Future<Map<String, Object?>> _longPress(Offset at, int ms) async {
    final gesture = await _controller.startGesture(at);
    await Future<void>.delayed(Duration(milliseconds: ms.clamp(100, 10000)));
    await gesture.up();
    await _settle();
    return const {};
  }

  Future<Map<String, Object?>> _drag(
    Offset from,
    Offset to, {
    required int holdMs,
    required int moveMs,
  }) async {
    if (_onMac) await _mouseTo(from);
    final gesture = await _controller.startGesture(from, kind: _pressKind);
    final hold = Duration(milliseconds: holdMs.clamp(0, 10000));
    await Future<void>.delayed(hold);
    final travel = Duration(milliseconds: moveMs.clamp(50, 10000));
    final steps = (travel.inMilliseconds / 16).ceil().clamp(2, 600);
    for (var i = 1; i <= steps; i++) {
      final at = Offset.lerp(from, to, i / steps)!;
      await gesture.moveTo(at, timeStamp: hold + travel * i ~/ steps);
      await Future<void>.delayed(travel ~/ steps);
    }
    await gesture.up(timeStamp: hold + travel);
    if (_onMac) await _mouseTo(to);
    await _settle();
    return const {};
  }

  Map<String, Object?> _perf(String action) {
    switch (action) {
      case AgentPerfActions.start:
        _semantics?.dispose();
        _semantics = null;
        _timings.clear();
        _recordingFrames = true;
        _recordingSince = DateTime.now();
        return {AgentKeys.recording: true};
      case AgentPerfActions.stop:
        _recordingFrames = false;
        return _perfReport();
      case AgentPerfActions.read:
        return _perfReport();
    }
    throw QaAgentException(
      'perf action must be start, stop or read',
      kind: AgentErrorKinds.usage,
    );
  }

  Map<String, Object?> _perfReport() {
    final since = _recordingSince;
    Map<String, Object?> stats(Iterable<Duration> values) {
      final sorted = values.map((d) => d.inMicroseconds / 1000).toList()
        ..sort();
      if (sorted.isEmpty) return const {'p50': 0, 'p90': 0, 'max': 0};
      double at(double q) => sorted[((sorted.length - 1) * q).round()];
      return {
        'p50': double.parse(at(0.5).toStringAsFixed(2)),
        'p90': double.parse(at(0.9).toStringAsFixed(2)),
        'max': double.parse(sorted.last.toStringAsFixed(2)),
      };
    }

    const budget = Duration(microseconds: 16667);
    return {
      AgentKeys.recording: _recordingFrames,
      AgentKeys.frames: _timings.length,
      AgentKeys.elapsedMs: since == null
          ? 0
          : DateTime.now().difference(since).inMilliseconds,
      AgentKeys.build: stats(_timings.map((t) => t.buildDuration)),
      AgentKeys.raster: stats(_timings.map((t) => t.rasterDuration)),
      AgentKeys.total: stats(_timings.map((t) => t.totalSpan)),
      AgentKeys.jank: _timings
          .where((t) => t.buildDuration > budget || t.rasterDuration > budget)
          .length,
    };
  }

  Future<Map<String, Object?>> _swipe(Offset from, Offset to, int ms) async {
    final duration = Duration(milliseconds: ms.clamp(50, 10000));
    await _controller.timedDragFrom(from, to - from, duration);
    await _settle();
    return const {};
  }

  Future<Map<String, Object?>> _type(
    String text, {
    required bool replace,
  }) async {
    _requireTextClient();
    if (text.isEmpty && !replace) {
      throw QaAgentException('nothing to type', kind: AgentErrorKinds.usage);
    }
    if (_deltaClient) return _typeDeltas(text, replace: replace);
    final current = _currentValue();
    final TextEditingValue next;
    if (replace) {
      next = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    } else {
      final selection = _selectionOf(current);
      next = current
          .replaced(selection, text)
          .copyWith(
            selection: TextSelection.collapsed(
              offset: selection.start + text.length,
            ),
            composing: TextRange.empty,
          );
    }
    _commit(next);
    await _settle();
    return {
      AgentKeys.text: next.text,
      AgentKeys.selection: next.selection.extentOffset,
    };
  }

  /// Types into a client that runs the delta model — the note editor and
  /// both event description surfaces (re_editor), whose
  /// `updateEditingValue` is an empty override: a whole-value update
  /// reported the text as typed and changed nothing.
  ///
  /// Such an editor keeps only its **caret line** in the text channel, so
  /// the text goes in the way a keyboard sends it: one insertion per run
  /// and a lone `\n` insertion per line break, which is the one shape the
  /// editor reads as Enter. After a break the editor publishes the new
  /// line's value, and the next run is built on that.
  Future<Map<String, Object?>> _typeDeltas(
    String text, {
    required bool replace,
  }) async {
    if (replace) {
      throw QaAgentException(
        'the focused editor keeps only its caret line in the text channel, '
        'so --replace and clear cannot swap its document; select all '
        '(key meta+a) and type over it instead',
        kind: AgentErrorKinds.usage,
      );
    }
    final runs = text
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n');
    for (var i = 0; i < runs.length; i++) {
      if (i > 0) {
        final line = _currentValue();
        await _commitDelta(line, _selectionOf(line), '\n', echo: false);
        await _settle();
      }
      if (runs[i].isEmpty) continue;
      final line = _currentValue();
      await _commitDelta(line, _selectionOf(line), runs[i]);
    }
    await _settle();
    final typed = _currentValue();
    return {
      AgentKeys.text: typed.text,
      AgentKeys.selection: _selectionOf(typed).extentOffset,
    };
  }

  /// Replaces [range] of [current] with [text] as one `TextEditingDelta`.
  ///
  /// [echo] records the result as the channel's editing state, which is
  /// what the next edit is built on. It is written **before** the delta is
  /// delivered, so a state the editor publishes in response (the new line
  /// after an Enter, where [echo] is off altogether) is never overwritten
  /// by this side's stale guess.
  Future<void> _commitDelta(
    TextEditingValue current,
    TextRange range,
    String text, {
    bool echo = true,
  }) async {
    final caret = range.start + text.length;
    if (echo) {
      _textInput.editingState = current
          .replaced(range, text)
          .copyWith(
            selection: TextSelection.collapsed(offset: caret),
            composing: TextRange.empty,
          )
          .toJSON();
    }
    // Client id -1 is the framework's debug-build wildcard, the same one
    // `TestTextInput.updateEditingValue` falls back to.
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          SystemChannels.textInput.name,
          SystemChannels.textInput.codec.encodeMethodCall(
            MethodCall('TextInputClient.updateEditingStateWithDeltas', [
              -1,
              {
                'deltas': [
                  {
                    'oldText': current.text,
                    'deltaText': text,
                    'deltaStart': range.start,
                    'deltaEnd': range.end,
                    'selectionBase': caret,
                    'selectionExtent': caret,
                    'composingBase': -1,
                    'composingExtent': -1,
                  },
                ],
              },
            ]),
          ),
          (_) {},
        );
  }

  /// Whether the focused client asked for `TextEditingDelta`s.
  bool get _deltaClient =>
      _textInput.setClientArgs?['enableDeltaModel'] == true;

  Future<Map<String, Object?>> _backspace() async {
    final current = _currentValue();
    final selection = _selectionOf(current);
    if (!selection.isCollapsed) {
      if (_deltaClient) {
        await _commitDelta(current, selection, '');
        await _settle();
        final left = _currentValue();
        return {
          AgentKeys.text: left.text,
          AgentKeys.selection: _selectionOf(left).extentOffset,
        };
      }
      final next = current
          .replaced(selection, '')
          .copyWith(
            selection: TextSelection.collapsed(offset: selection.start),
            composing: TextRange.empty,
          );
      _commit(next);
      await _settle();
      return {AgentKeys.text: next.text, AgentKeys.selection: selection.start};
    }
    if (selection.start <= 0) {
      return {AgentKeys.text: current.text, AgentKeys.selection: 0};
    }
    var start = selection.start - 1;
    final text = current.text;
    if (start > 0 &&
        _isLowSurrogate(text.codeUnitAt(start)) &&
        _isHighSurrogate(text.codeUnitAt(start - 1))) {
      start--;
    }
    if (_deltaClient) {
      await _commitDelta(
        current,
        TextRange(start: start, end: selection.start),
        '',
      );
      await _settle();
      final left = _currentValue();
      return {
        AgentKeys.text: left.text,
        AgentKeys.selection: _selectionOf(left).extentOffset,
      };
    }
    final next = current
        .replaced(TextRange(start: start, end: selection.start), '')
        .copyWith(
          selection: TextSelection.collapsed(offset: start),
          composing: TextRange.empty,
        );
    _commit(next);
    await _settle();
    return {AgentKeys.text: next.text, AgentKeys.selection: start};
  }

  static bool _isHighSurrogate(int unit) => unit >= 0xD800 && unit <= 0xDBFF;

  static bool _isLowSurrogate(int unit) => unit >= 0xDC00 && unit <= 0xDFFF;

  void _requireTextClient() {
    if (!_textInput.hasAnyClients) {
      throw QaAgentException(
        'no text field is focused — tap a field first',
        kind: AgentErrorKinds.target,
      );
    }
  }

  TextEditingValue _currentValue() {
    final state = _textInput.editingState;
    if (state == null) return TextEditingValue.empty;
    return TextEditingValue.fromJSON(state);
  }

  static TextSelection _selectionOf(TextEditingValue value) {
    final selection = value.selection;
    if (selection.isValid &&
        selection.start <= value.text.length &&
        selection.end <= value.text.length) {
      return selection;
    }
    return TextSelection.collapsed(offset: value.text.length);
  }

  void _commit(TextEditingValue next) {
    _textInput.updateEditingValue(next);
    _textInput.editingState = next.toJSON();
  }

  Future<Map<String, Object?>> _action(String rawName) async {
    _requireTextClient();
    final name = rawName.trim();
    final action = TextInputAction.values
        .where((a) => a.name.toLowerCase() == name.toLowerCase())
        .toList();
    if (action.isEmpty) {
      throw QaAgentException(
        'unknown text input action "$rawName"; one of '
        '${agentTextActions.join(', ')}',
        kind: AgentErrorKinds.usage,
      );
    }
    await _textInput.receiveAction(action.single);
    await _settle();
    return {AgentKeys.name: action.single.name};
  }

  TextInputAction _configuredAction() {
    final args = _textInput.setClientArgs;
    final configured = args?['inputAction'] as String?;
    if (configured != null) {
      for (final action in TextInputAction.values) {
        if (action.toString() == configured) return action;
      }
    }
    final type = args?['inputType'];
    if (type is Map && type['name'] == 'TextInputType.multiline') {
      return TextInputAction.newline;
    }
    return TextInputAction.done;
  }

  Future<Map<String, Object?>> _key(String rawName) async {
    final name = rawName.trim().toLowerCase();
    if (name == 'back') {
      final popped = await _back();
      return {AgentKeys.name: 'back', AgentKeys.popped: popped};
    }
    if (agentTextActions.contains(name)) return _action(name);
    if (androidOnlyKeys.contains(name)) {
      throw QaAgentException(
        '"$rawName" is an Android system key; the agent has no equivalent on '
        '${defaultTargetPlatform.name}',
        kind: AgentErrorKinds.usage,
      );
    }
    if (name.contains('+')) return _chord(name);
    final logical = agentKeyAliases[name];
    if (logical == null) {
      throw QaAgentException(
        'unknown key "$rawName"; one of back, '
        '${agentKeyAliases.keys.join(', ')}, ${agentTextActions.join(', ')}, '
        'or a chord such as meta+z, ctrl+shift+z, shift+tab',
        kind: AgentErrorKinds.usage,
      );
    }
    if (_textInput.hasAnyClients) {
      if (logical == 'enter' &&
          (_deltaClient || enterBreaksLine(_textInput.setClientArgs))) {
        return _type('\n', replace: false);
      }
      if (logical == 'enter') {
        final action = _configuredAction();
        await _textInput.receiveAction(action);
        await _settle();
        return {AgentKeys.name: 'enter', 'action': action.name};
      }
      if (logical == 'backspace') return _backspace();
      if (logical == 'space') return _type(' ', replace: false);
    }
    final key = _logicalKeys[logical]!;
    final handled = await simulateKeyDownEvent(key);
    await simulateKeyUpEvent(key);
    await _settle();
    return {AgentKeys.name: logical, 'handled': handled};
  }

  /// The Mac's Go ▸ Back where that is enabled, so that a flow goes the road a
  /// person does. Else what only a phone's back has: it closes a popup, and
  /// ends what the page in front holds open, a selection say. That page is
  /// asked in its column, for the navigator has only the home there, which
  /// never pops.
  Future<bool> _back() async {
    final menus = AppCommands.instance.bindingOf(AppCommandId.goBack);
    if (menus != null && menus.read().isEnabled) {
      menus.invoke();
      await _settle();
      return true;
    }
    final navigators = find.byType(Navigator);
    if (navigators.evaluate().isEmpty) return false;
    final root = _controller.state<NavigatorState>(navigators.first);
    final handled = AppNavigator.shell?.isInFront ?? false
        ? await AppNavigator.maybePop(find.byType(ShellSeat).evaluate().last)
        : await root.maybePop();
    await _settle();
    return handled;
  }

  Future<Map<String, Object?>> _chord(String spec) async {
    final parts = spec
        .split('+')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length < 2) {
      throw QaAgentException(
        'a chord needs modifier+key, got "$spec"',
        kind: AgentErrorKinds.usage,
      );
    }
    final modifiers = <LogicalKeyboardKey>[];
    for (final part in parts.sublist(0, parts.length - 1)) {
      final modifier = agentModifierKeys[part];
      if (modifier == null) {
        throw QaAgentException(
          '"$part" is not a modifier; use ${agentModifierKeys.keys.join(', ')}',
          kind: AgentErrorKinds.usage,
        );
      }
      modifiers.add(_modifierKeys[modifier]!);
    }
    final key = _lookupKey(parts.last);
    final handled = await _holding(modifiers, () async {
      final handled = await simulateKeyDownEvent(key);
      await simulateKeyUpEvent(key);
      return handled;
    });
    await _settle();
    return {AgentKeys.name: spec, 'handled': handled};
  }

  static const Map<String, LogicalKeyboardKey> _modifierKeys = {
    'controlLeft': LogicalKeyboardKey.controlLeft,
    'shiftLeft': LogicalKeyboardKey.shiftLeft,
    'altLeft': LogicalKeyboardKey.altLeft,
    'metaLeft': LogicalKeyboardKey.metaLeft,
  };

  LogicalKeyboardKey _lookupKey(String name) {
    final alias = agentKeyAliases[name.toLowerCase()];
    if (alias != null && _logicalKeys.containsKey(alias)) {
      return _logicalKeys[alias]!;
    }
    for (final key in LogicalKeyboardKey.knownLogicalKeys) {
      if (key.keyLabel.toLowerCase() == name.toLowerCase() &&
          key.keyLabel.isNotEmpty) {
        return key;
      }
    }
    throw QaAgentException(
      'unknown key "$name" in chord',
      kind: AgentErrorKinds.usage,
    );
  }

  Future<Map<String, Object?>> _screenshot() async {
    await _awaitView();
    await _pumpOnce();
    final view = _renderView;
    final flutterView = view.flutterView;
    final size = flutterView.physicalSize;
    // The inspector walks every render object for its bounds, and the Mac's
    // shell keeps some that were never laid out. What the last frame drew
    // needs no walk; its root layer already scales to physical pixels.
    final image = _onMac
        ? await (view.debugLayer! as OffsetLayer).toImage(Offset.zero & size)
        : await _InspectorShots().capture(
            view,
            width: size.width,
            height: size.height,
            pixelRatio: flutterView.devicePixelRatio,
          );
    if (image == null) {
      throw QaAgentException('the inspector produced no image');
    }
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw QaAgentException('PNG encoding failed');
      return {
        AgentKeys.png: base64Encode(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        ),
        AgentKeys.width: image.width,
        AgentKeys.height: image.height,
      };
    } finally {
      image.dispose();
    }
  }

  Map<String, Object?> _errorsOp({required bool clear}) {
    final snapshot = List<String>.of(_errors);
    if (clear) _errors.clear();
    return {AgentKeys.list: snapshot};
  }

  void _installErrorHooks() {
    if (_hooksInstalled) return;
    _hooksInstalled = true;
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      final context = details.context;
      _record(
        '${details.exceptionAsString()}'
        '${context == null ? '' : ' (${context.toDescription()})'}',
      );
      previous?.call(details);
    };
    final previousPlatform = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (error, stack) {
      _record('$error');
      return previousPlatform?.call(error, stack) ?? false;
    };
  }

  void _record(String message) {
    _errors.add(
      '${DateTime.now().toIso8601String().substring(11, 23)} $message',
    );
    if (_errors.length > _errorLimit) _errors.removeAt(0);
  }

  Future<void> _pumpOnce() async {
    final binding = WidgetsBinding.instance;
    if (!binding.hasScheduledFrame) return;
    try {
      await binding.endOfFrame.timeout(_frameCap);
    } on TimeoutException {
      return;
    }
  }

  Future<void> _settle({Duration max = _settleCap}) async {
    final binding = WidgetsBinding.instance;
    final deadline = DateTime.now().add(max);
    do {
      try {
        await binding.endOfFrame.timeout(_frameCap);
      } on TimeoutException {
        return;
      }
    } while (binding.hasScheduledFrame && DateTime.now().isBefore(deadline));
    if (!binding.hasScheduledFrame) return;
    final movingDeadline = DateTime.now().add(_movingSettleCap);
    while (screenMoving() && DateTime.now().isBefore(movingDeadline)) {
      try {
        await binding.endOfFrame.timeout(_frameCap);
      } on TimeoutException {
        return;
      }
    }
  }
}

/// Why this build takes no markers, or null when it does. One that is not a
/// QA build never reads them, and the next QA launch would apply them late;
/// one pointed at the owner's database would import the seed into it, though
/// its reset is refused.
String? markersRefusal({required bool qaBuild, required String databaseName}) {
  if (!qaBuild) {
    return 'this build is not a QA build: it would never read a marker';
  }
  if (QaBootstrap.isOwnerDatabase(databaseName)) {
    return 'ANTA_QA_DB is "$databaseName", which is the owner database: '
        'nothing resets or seeds it';
  }
  return null;
}

/// Writes the markers into [documents] and answers as [AgentOps.markers]
/// does.
///
/// The seed first, under a name no launch reads until it is whole, and the
/// reset last: whatever fails on the way, no launch wipes the database and
/// then has no seed, or half of one, to import.
Future<Map<String, Object?>> leaveMarkerFiles(
  String documents, {
  required bool reset,
  required String? seed,
}) async {
  File marker(String name) => File('$documents/$name');
  final resetFile = marker(QaMode.resetMarker);
  final seedFile = marker(QaMode.seedMarker);
  final stale = reset && seed == null && seedFile.existsSync();
  if (seed != null) {
    final part = marker('${QaMode.seedMarker}.part');
    await part.writeAsString(seed, flush: true);
    await part.rename(seedFile.path);
  }
  if (stale) await seedFile.delete();
  if (reset) await resetFile.writeAsBytes(const [], flush: true);
  return {
    AgentKeys.pending: [
      if (resetFile.existsSync()) QaMode.resetMarker,
      if (seedFile.existsSync()) QaMode.seedMarker,
    ],
    AgentKeys.discarded: stale,
  };
}

/// Whether Enter writes a line break into the text client that was set with
/// [clientArgs]: a multiline field whose action is the newline one.
///
/// There the keyboard commits the break itself, and the framework answers
/// the newline action of a multiline field with nothing ("the newline is
/// already inserted"): an Enter sent as the action alone left a plain
/// multiline `TextField` as it was (the list editor's Text view, vocabulary
/// 03_text_view, 2026-12-06).
bool enterBreaksLine(Map<String, dynamic>? clientArgs) {
  if (clientArgs == null) return false;
  final type = clientArgs['inputType'];
  if (type is! Map || type['name'] != 'TextInputType.multiline') return false;
  final action = clientArgs['inputAction'];
  return action == null || action == TextInputAction.newline.toString();
}

/// Whether the screen is still on its way to what the next step targets,
/// where a short settle alone would leave it unfound (calendar
/// 23_overview_list, 2026-10-23): a popped route keeps its barrier until
/// its reverse transition ends, and the barrier blocks the semantics of the
/// route under it (at a 250 ms settle a tap right after a menu closed found
/// only "Dismiss menu"); a scrollable animating to an offset has not yet
/// built what it brings in (at 150 ms a tap right after the date picker's
/// Today found no day of the month it was paging to).
bool screenMoving() => routeClosing() || scrollAnimating();

/// [ModalRoute] puts its barrier under an `IgnorePointer` that ignores
/// exactly while the route is neither going forward nor completed.
bool routeClosing() => find
    .ancestor(
      of: find.byType(ModalBarrier),
      matching: find.byWidgetPredicate((w) => w is IgnorePointer && w.ignoring),
    )
    .evaluate()
    .isNotEmpty;

/// A pager turned by `animateToPage` or a list scrolled by `animateTo`;
/// a finger-driven fling counts too, which is what a swipe waits out.
bool scrollAnimating() => find.byType(Scrollable).evaluate().any((element) {
  final state = (element as StatefulElement).state as ScrollableState;
  return state.position.isScrollingNotifier.value;
});

class _InspectorShots with WidgetInspectorService {
  Future<ui.Image?> capture(
    RenderObject target, {
    required double width,
    required double height,
    required double pixelRatio,
  }) => screenshot(
    target,
    width: width,
    height: height,
    maxPixelRatio: pixelRatio,
  );
}
